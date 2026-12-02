      set -euo pipefail

      out_dir="$1"
      tmp_file="$(mktemp "$out_dir/zfs-datasets.json.XXXXXX")"
      expected_pools_json=@poolNames@

      format_size() {
        local raw unit value

        raw="$(numfmt --to=si --suffix=B --format="%.1f" "$1")"
        unit="${raw##*[0-9.]}"
        value="${raw%"$unit"}"
        value="${value%.0}"
        printf '%s %s\n' "$value" "$unit"
      }

      percent_used() {
        awk -v used="$1" -v total="$2" 'BEGIN {
          if (total <= 0) {
            print "0"
          } else {
            printf "%.0f", (used / total) * 100
          }
        }'
      }

      mounted_zfs_targets="$(findmnt -rn -t zfs -o SOURCE,TARGET 2>/dev/null || true)"

      resolve_dataset_mountpoint() {
        local dataset="$1"
        local configured_mountpoint="$2"
        local dataset_leaf preferred=""
        local source target

        case "$configured_mountpoint" in
          /*)
            printf '%s\n' "$configured_mountpoint"
            return 0
            ;;
          none|-|"")
            return 1
            ;;
        esac

        dataset_leaf="${dataset##*/}"

        while read -r source target; do
          [ -n "$source" ] || continue
          [ "$source" = "$dataset" ] || continue

          case "$target" in
            /*)
              ;;
            *)
              continue
              ;;
          esac

          if [ "${target##*/}" = "$dataset_leaf" ]; then
            printf '%s\n' "$target"
            return 0
          fi

          if [ -z "$preferred" ]; then
            preferred="$target"
          fi
        done <<< "$mounted_zfs_targets"

        [ -n "$preferred" ] || return 1
        printf '%s\n' "$preferred"
      }

      mountpoint_hidden() {
        case "$1" in
@hiddenMountpointCases@          *)
            return 1
            ;;
        esac
      }

      dataset_label() {
        local dataset="$1"

        case "$dataset" in
          */*)
            printf '%s\n' "${dataset#*/}"
            ;;
          *)
            printf '%s\n' "$dataset"
            ;;
        esac
      }

      pool_sizes_json="$({
        while IFS=$'\t' read -r name size; do
          [ -n "$name" ] || continue

          @jq@/bin/jq -cn \
            --arg name "$name" \
            --argjson size "$size" \
            '{ key: $name, value: $size }'
        done < <(zpool list -Hp -o name,size 2>/dev/null || true)
      } | @jq@/bin/jq -s 'from_entries')"

      datasets_direct_json="$({
        while IFS=$'\t' read -r name configured_mountpoint mounted; do
          [ "$mounted" = "yes" ] || continue

          mountpoint="$(resolve_dataset_mountpoint "$name" "$configured_mountpoint" || true)"

          case "$mountpoint" in
            /*)
              ;;
            *)
              continue
              ;;
          esac

          if mountpoint_hidden "$mountpoint"; then
            continue
          fi

          direct_bytes="$(du -sx --block-size=1 "$mountpoint" 2>/dev/null | cut -f1 || true)"
          if [ -z "$direct_bytes" ]; then
            direct_bytes="0"
          fi

          @jq@/bin/jq -cn \
            --arg name "$(dataset_label "$name")" \
            --arg dataset "$name" \
            --arg mountpoint "$mountpoint" \
            --argjson directBytes "$direct_bytes" \
            '{
              name: $name,
              dataset: $dataset,
              mountpoint: $mountpoint,
              directBytes: $directBytes
            }'
        done < <(zfs list -Hp -o name,mountpoint,mounted 2>/dev/null || true)
      } | @jq@/bin/jq -s 'sort_by(.dataset)')"

      datasets_aggregated_json="$(@jq@/bin/jq -n \
        --argjson poolSizes "$pool_sizes_json" \
        --argjson datasets "$datasets_direct_json" '
          [
            $datasets[]
            | . as $item
            | ($item.dataset | split("/")[0]) as $pool
            | {
                name: $item.name,
                dataset: $item.dataset,
                mountpoint: $item.mountpoint,
                pool: $pool,
                usedBytes: (
                  $datasets
                  | map(select(.dataset == $item.dataset or (.dataset | startswith($item.dataset + "/"))))
                  | map(.directBytes)
                  | add
                ),
                poolBytes: ($poolSizes[$pool] // 0)
              }
            | .percent = (if .poolBytes > 0 then (((.usedBytes * 100) / .poolBytes) | round) else 0 end)
          ]
          | sort_by(.dataset)
        ')
      "

      datasets_json="$({
        printf '%s' "$datasets_aggregated_json" | @jq@/bin/jq -r '
          .[]
          | [
              .name,
              .dataset,
              .mountpoint,
              (.usedBytes | tostring),
              (.poolBytes | tostring),
              (.percent | tostring)
            ]
          | @tsv
        ' | while IFS=$'\t' read -r name dataset mountpoint used_bytes pool_bytes percent; do
          used_text="$(format_size "$used_bytes")"
          pool_text="$(format_size "$pool_bytes")"

          @jq@/bin/jq -cn \
            --arg name "$name" \
            --arg dataset "$dataset" \
            --arg mountpoint "$mountpoint" \
            --arg used "$used_text" \
            --arg total "$pool_text" \
            --arg percent "$percent" \
            --arg summary "$used_text / $pool_text ($percent%)" \
            '{
              name: $name,
              dataset: $dataset,
              mountpoint: $mountpoint,
              used: $used,
              total: $total,
              percent: $percent,
              summary: $summary
            }'
        done
      } | @jq@/bin/jq -s 'sort_by(.dataset)')"

      datasets_by_pool_json="$(@jq@/bin/jq -n \
        --argjson expected "$expected_pools_json" \
        --argjson datasets "$datasets_json" '
          reduce $expected[] as $pool (
            {};
            .[$pool] = (
              $datasets
              | map(. + { pool: (.dataset | split("/")[0]) })
              | map(select(.dataset != .pool))
              | map(select(.pool == $pool))
              | sort_by(.dataset)
              | map(del(.pool))
            )
          )
        ')
      "

      @jq@/bin/jq -n \
        --argjson datasets "$datasets_json" \
        --argjson datasetsByPool "$datasets_by_pool_json" \
        '{
          datasets: $datasets,
          datasetsByPool: $datasetsByPool
        }' > "$tmp_file"

      chmod 0644 "$tmp_file"
      mv "$tmp_file" "$out_dir/zfs-datasets.json"
