set -euo pipefail

out_dir="$1"
tmp_file="$(mktemp "$out_dir/backup.json.XXXXXX")"

write_snapshot() {
  @jq@/bin/jq -n \
    --arg summary "$1" \
    --arg lastRun "$2" \
    --arg nextRun "$3" \
    --arg detail "$4" \
    '{
      summary: $summary,
      lastRun: $lastRun,
      nextRun: $nextRun,
      detail: $detail
    }' > "$tmp_file"

    chmod 0644 "$tmp_file"
    mv "$tmp_file" "$out_dir/backup.json"
}
