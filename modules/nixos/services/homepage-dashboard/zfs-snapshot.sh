set -euo pipefail

out_dir="$1"
tmp_file="$(mktemp "$out_dir/zfs.json.XXXXXX")"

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

pools_json="$({
  while IFS=$'\t' read -r name size alloc free health; do
    [ -n "$name" ] || continue

    used_text="$(format_size "$alloc")"
    size_text="$(format_size "$size")"
    free_text="$(format_size "$free")"
    percent="$(percent_used "$alloc" "$size")"

    @jq@/bin/jq -cn \
      --arg name "$name" \
      --arg summary "$used_text / $size_text ($percent%)" \
      --arg health "$health" \
      --arg used "$used_text" \
      --arg total "$size_text" \
      --arg free "$free_text" \
      --arg percent "$percent" \
      '{
        name: $name,
        summary: $summary,
        health: $health,
        used: $used,
        total: $total,
        free: $free,
        percent: $percent
      }'
  done < <(zpool list -Hp -o name,size,alloc,free,health 2>/dev/null || true)
} | @jq@/bin/jq -s '
  if length == 0 then
    [{ name: "Unavailable", summary: "No imported pools detected" }]
  else
    .
  end
')"

status_json='{}'

if printf '%s' "$pools_json" | @jq@/bin/jq -e 'all(.[]; has("health"))' >/dev/null; then
  attention_count="$(printf '%s' "$pools_json" | @jq@/bin/jq '[.[] | select(.health != "ONLINE")] | length')"
  if [ "$attention_count" = "0" ]; then
    overall="Healthy"
    attention="All pools are ONLINE"
  else
    overall="Needs attention"
    attention="$(printf '%s' "$pools_json" | @jq@/bin/jq -r '[.[] | select(.health != "ONLINE") | "\(.name): \(.health)"] | join("; ")')"
    status_json="$(zpool status -j 2>/dev/null || printf '{}')"
  fi
else
  overall="Unavailable"
  attention="Pool health unavailable"
fi

pool_health_json="$(@jq@/bin/jq -n \
  --argjson pools "$pools_json" \
  --argjson status "$status_json" '
    $pools
    | map(
        . as $pool
        | ($status.pools[$pool.name] // null) as $pool_status
        | (
            $pool_status.scan_stats
            | if type == "object" and (.state // "") != "" and .state != "FINISHED" then
                (
                  [(.function // "SCAN"), .state]
                  + (
                    if (.examined // null) != null and (.to_examine // null) != null and .to_examine != "-" and .to_examine != "0B" then
                      [(.examined + "/" + .to_examine)]
                    else
                      []
                    end
                  )
                  | join(" ")
                )
              else
                null
              end
          ) as $scan
        | ($pool_status.error_count // "0") as $error_count
        | {
            name: $pool.name,
            summary: (
              [($pool.health // "Unavailable")]
              + (if $scan != null then [$scan] else [] end)
              + (if $error_count != "0" then ["errors " + $error_count] else [] end)
              | join(" | ")
            )
          }
      )
  ')
"

@jq@/bin/jq -n \
  --arg overall "$overall" \
  --arg attention "$attention" \
  --argjson pools "$pools_json" \
  --argjson poolHealth "$pool_health_json" \
  '{
    overall: $overall,
    attention: $attention,
    pools: $pools,
    poolHealth: $poolHealth
  }' > "$tmp_file"

chmod 0644 "$tmp_file"
mv "$tmp_file" "$out_dir/zfs.json"
