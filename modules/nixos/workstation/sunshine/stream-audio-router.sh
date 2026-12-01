if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
  printf 'Usage: sunshine-stream-audio-router UNIT [PID-FILE]\n' >&2
  exit 2
fi

readonly session_unit="$1"
readonly additional_pids_file="${2:-}"
readonly sink_name=@audioSinkName@
session_cgroup=""

process_belongs_to_session() {
  local cgroup_file="$1"
  local controllers hierarchy path

  [ -n "$session_cgroup" ] && [ -r "$cgroup_file" ] || return 1
  while IFS=: read -r hierarchy controllers path; do
    if [ "$hierarchy" = 0 ] && [ -z "$controllers" ]; then
      case "$path" in
        "$session_cgroup"|"$session_cgroup"/*) return 0 ;;
      esac
    fi
  done <"$cgroup_file"
  return 1
}

process_is_listed() {
  [ -n "$additional_pids_file" ] \
    && [ -r "$additional_pids_file" ] \
    && grep --fixed-strings --line-regexp --quiet "$1" "$additional_pids_file"
}

route_streams() {
  local sink_index

  session_cgroup="$(
    systemctl --user show --property=ControlGroup --value "$session_unit" 2>/dev/null
  )"
  [ -n "$session_cgroup" ] || return

  sink_index="$(
    pactl --format=json list sinks \
      | jq --raw-output --arg sink "$sink_name" \
        'first(.[] | select(.name == $sink) | .index) // empty'
  )"
  if [ -z "$sink_index" ]; then
    return
  fi

  pactl --format=json list sink-inputs \
    | jq --raw-output \
      '.[] | [.index, .sink, (.properties["application.process.id"] // "")] | @tsv' \
    | while IFS=$'\t' read -r input_index current_sink process_id; do
        if [ -z "$process_id" ] || [ "$current_sink" = "$sink_index" ]; then
          continue
        fi

        if process_belongs_to_session "/proc/$process_id/cgroup" \
          || process_is_listed "$process_id"; then
          pactl move-sink-input "$input_index" "$sink_name" >/dev/null 2>&1 || true
        fi
      done
}

export LC_ALL=C
trap 'exit 0' INT TERM HUP
while true; do
  route_streams || true
  sleep 0.5
done
