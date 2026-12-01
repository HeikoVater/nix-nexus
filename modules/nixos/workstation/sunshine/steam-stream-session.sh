readonly steam_unit=@steamUnit@
readonly pegasus_unit=@pegasusUnit@
readonly big_picture_title="Steam Big Picture Mode"
readonly stream_output=@connector@
readonly stream_workspace=@workspace@
readonly stream_workspace_selector=@workspaceSelector@
readonly disconnect_marker="$XDG_RUNTIME_DIR/@disconnectMarker@"
readonly game_process_registry="$XDG_RUNTIME_DIR/sunshine-steam-game-processes"
readonly session_lock="$XDG_RUNTIME_DIR/sunshine-streaming-session.lock"
readonly steam_command=@steam@
readonly stream_pids_file="$XDG_RUNTIME_DIR/sunshine-steam-stream-pids"
audio_snapshot_file=""
cleaned_up=false
default_sink=""
lease_active=false
router_pid=""
snapshot_file=""
steam_cgroup=""

process_belongs_to_steam() {
  local cgroup_file="$1"
  local controllers hierarchy path

  [ -n "$steam_cgroup" ] && [ -r "$cgroup_file" ] || return 1
  while IFS=: read -r hierarchy controllers path; do
    if [ "$hierarchy" = 0 ] && [ -z "$controllers" ]; then
      case "$path" in
        "$steam_cgroup"|"$steam_cgroup"/*) return 0 ;;
      esac
    fi
  done <"$cgroup_file"
  return 1
}

steam_pids() {
  local cgroup_file pid

  for cgroup_file in /proc/[0-9]*/cgroup; do
    [ -r "$cgroup_file" ] || continue
    if process_belongs_to_steam "$cgroup_file"; then
      pid="${cgroup_file#/proc/}"
      printf '%s\n' "${pid%/cgroup}"
    fi
  done
}

steam_pids_json() {
  steam_pids \
    | jq --raw-input --slurp 'split("\n") | map(select(length > 0) | tonumber)'
}

steam_game_roots() {
  local entry environ_file pid value

  for environ_file in /proc/[0-9]*/environ; do
    [ -r "$environ_file" ] || continue
    pid="${environ_file#/proc/}"
    pid="${pid%/environ}"
    [ "$(stat --format=%u "/proc/$pid" 2>/dev/null || true)" = "$UID" ] || continue
    while IFS= read -r -d $'\0' entry; do
      case "$entry" in
        SteamAppId=*|SteamGameId=*)
          value="${entry#*=}"
          if [[ "$value" =~ ^[0-9]+$ && ! "$value" =~ ^0+$ ]]; then
            printf '%s\n' "$pid"
            break
          fi
          ;;
      esac
    done <"$environ_file"
  done
}

process_starttime() {
  local pid="$1"
  local stat_line stat_tail
  local -a stat_fields=()

  [ -r "/proc/$pid/stat" ] || return 1
  IFS= read -r stat_line <"/proc/$pid/stat" || return 1
  stat_tail="${stat_line##*) }"
  read -r -a stat_fields <<<"$stat_tail"
  [ "${#stat_fields[@]}" -gt 19 ] || return 1
  [[ "${stat_fields[19]}" =~ ^[0-9]+$ ]] || return 1
  printf '%s\n' "${stat_fields[19]}"
}

refresh_steam_game_registry() {
  local changed child_pid child_starttime child_uid parent_pid pid recorded_starttime
  local root_pid root_starttime temporary_file
  local -A game_process_set=()

  if [ -r "$game_process_registry" ]; then
    while read -r pid recorded_starttime; do
      [[ "$pid" =~ ^[0-9]+$ && "$recorded_starttime" =~ ^[0-9]+$ ]] || continue
      if [ "$(process_starttime "$pid" 2>/dev/null || true)" = "$recorded_starttime" ]; then
        game_process_set["$pid"]="$recorded_starttime"
      fi
    done <"$game_process_registry"
  fi

  while IFS= read -r root_pid; do
    [ -n "$root_pid" ] || continue
    root_starttime="$(process_starttime "$root_pid" 2>/dev/null || true)"
    [ -n "$root_starttime" ] && game_process_set["$root_pid"]="$root_starttime"
  done < <(steam_game_roots)

  changed=true
  while [ "$changed" = true ]; do
    changed=false
    while read -r child_pid parent_pid; do
      [ -n "${game_process_set[$parent_pid]+x}" ] || continue
      [ -z "${game_process_set[$child_pid]+x}" ] || continue
      child_uid="$(stat --format=%u "/proc/$child_pid" 2>/dev/null || true)"
      [ "$child_uid" = "$UID" ] || continue
      child_starttime="$(process_starttime "$child_pid" 2>/dev/null || true)"
      [ -n "$child_starttime" ] || continue
      game_process_set["$child_pid"]="$child_starttime"
      changed=true
    done < <(ps -e -o pid=,ppid=)
  done

  temporary_file="$game_process_registry.$$"
  if [ "${#game_process_set[@]}" -gt 0 ]; then
    for pid in "${!game_process_set[@]}"; do
      printf '%s %s\n' "$pid" "${game_process_set[$pid]}"
    done | sort --numeric-sort >"$temporary_file"
  else
    : >"$temporary_file"
  fi
  mv "$temporary_file" "$game_process_registry"
}

steam_game_pids() {
  local pid recorded_starttime

  [ -r "$game_process_registry" ] || return 0
  while read -r pid recorded_starttime; do
    [[ "$pid" =~ ^[0-9]+$ && "$recorded_starttime" =~ ^[0-9]+$ ]] || continue
    if [ "$(process_starttime "$pid" 2>/dev/null || true)" = "$recorded_starttime" ]; then
      printf '%s\n' "$pid"
    fi
  done <"$game_process_registry"
}

steam_game_pids_json() {
  steam_game_pids \
    | jq --raw-input --slurp 'split("\n") | map(select(length > 0) | tonumber)'
}

# shellcheck disable=SC2329 # Invoked by the EXIT trap through cleanup.
signal_steam_game_pids() {
  local signal="$1"
  local game_pid

  while IFS= read -r game_pid; do
    [ -n "$game_pid" ] || continue
    kill "-$signal" "$game_pid" >/dev/null 2>&1 || true
  done < <(steam_game_pids)
}

# shellcheck disable=SC2329 # Invoked by the EXIT trap through cleanup.
refresh_and_signal_steam_games() {
  local signal="$1"

  refresh_steam_game_registry
  signal_steam_game_pids "$signal"
}

steam_games_are_running() {
  local game_pid

  while IFS= read -r game_pid; do
    if [ -n "$game_pid" ]; then
      return 0
    fi
  done < <(steam_game_pids)
  return 1
}

# shellcheck disable=SC2329 # Invoked by the EXIT trap through cleanup.
remove_process_files() {
  rm -f \
    "$game_process_registry" \
    "$game_process_registry.$$" \
    "$stream_pids_file" \
    "$stream_pids_file.$$"
}

clear_game_registry() {
  rm -f "$game_process_registry" "$game_process_registry.$$"
}

initialize_game_registry() {
  clear_game_registry
  refresh_steam_game_registry
}

# shellcheck disable=SC2329 # Invoked by the EXIT trap through cleanup.
terminate_steam_games() {
  refresh_and_signal_steam_games TERM
  for _ in {1..30}; do
    sleep 0.1
    refresh_steam_game_registry
    if ! steam_games_are_running; then
      return
    fi
    signal_steam_game_pids TERM
  done

  refresh_and_signal_steam_games KILL
}

steam_game_registry_is_empty() {
  if steam_games_are_running; then
    return 1
  fi
  return 0
}

write_stream_pids() {
  local temporary_file

  refresh_steam_game_registry
  temporary_file="$stream_pids_file.$$"
  {
    steam_pids
    steam_game_pids
  } | sort --numeric-sort --unique >"$temporary_file"
  mv "$temporary_file" "$stream_pids_file"
}

steam_ready() {
  # shellcheck disable=SC2016 # The nested shell expands its positional argument.
  [ -p "$HOME/.steam/steam.pipe" ] \
    && timeout --signal=KILL 0.25 \
      @bash@ -c 'exec 3>"$1"' bash "$HOME/.steam/steam.pipe"
}

stream_workspace_is_active() {
  hyprctl monitors -j \
    | jq --exit-status \
      --arg output "$stream_output" \
      --arg workspace "$stream_workspace" \
      'any(.[]; .name == $output and .activeWorkspace.name == $workspace)' \
      >/dev/null
}

activate_stream_workspace() {
  local cursor cursor_x cursor_y local_monitor

  local_monitor="$(hyprctl activeworkspace -j | jq --raw-output '.monitor // empty')"
  cursor="$(hyprctl cursorpos -j)"
  cursor_x="$(printf '%s' "$cursor" | jq --raw-output '.x')"
  cursor_y="$(printf '%s' "$cursor" | jq --raw-output '.y')"
  [ -n "$local_monitor" ] || return 1

  hyprctl dispatch moveworkspacetomonitor \
    "$stream_workspace_selector" "$stream_output" >/dev/null
  hyprctl --batch \
    "dispatch workspace $stream_workspace_selector ; dispatch focusmonitor $local_monitor ; dispatch movecursor $cursor_x $cursor_y" \
    >/dev/null
  stream_workspace_is_active
}

steam_big_picture_is_open() {
  hyprctl clients -j \
    | jq --exit-status \
      --arg title "$big_picture_title" \
      'any(.[]; .class == "steam" and .title == $title)' \
      >/dev/null
}

move_stream_windows() {
  local address

  hyprctl clients -j \
    | jq --raw-output \
      --arg title "$big_picture_title" \
      --argjson game_pids "$(steam_game_pids_json)" \
      '.[]
        | select(
            (.class == "steam" and .title == $title)
            or (.pid as $pid | $game_pids | index($pid))
          )
        | .address' \
    | while IFS= read -r address; do
        [ -n "$address" ] || continue
        hyprctl dispatch movetoworkspacesilent \
          "$stream_workspace_selector,address:$address" >/dev/null 2>&1 || true
      done
}

# shellcheck disable=SC2329 # Invoked by the EXIT trap through cleanup.
restore_windows() {
  local address workspace

  [ -n "$snapshot_file" ] && [ -s "$snapshot_file" ] || return
  jq --raw-output '.[] | [.address, .workspace] | @tsv' "$snapshot_file" \
    | while IFS=$'\t' read -r address workspace; do
        if hyprctl clients -j \
          | jq --exit-status --arg address "$address" \
            'any(.[]; .address == $address)' >/dev/null; then
          hyprctl dispatch movetoworkspacesilent \
            "$workspace,address:$address" >/dev/null 2>&1 || true
        fi
      done
}

# shellcheck disable=SC2329 # Invoked by the EXIT trap through cleanup.
close_stream_windows() {
  local address

  hyprctl clients -j \
    | jq --raw-output \
      --arg title "$big_picture_title" \
      --argjson game_pids "$(steam_game_pids_json)" \
      '.[]
        | select(
            (.class == "steam" and .title == $title)
            or (.pid as $pid | $game_pids | index($pid))
          )
        | .address' \
    | while IFS= read -r address; do
        [ -n "$address" ] || continue
        hyprctl dispatch closewindow "address:$address" >/dev/null 2>&1 || true
      done
}

# shellcheck disable=SC2329 # Invoked by the EXIT trap through cleanup.
restore_audio() {
  local input_index original_sink process_id target_sink

  [ -n "$default_sink" ] || return
  pactl --format=json list sink-inputs \
    | jq --raw-output \
      '.[] | [.index, (.properties["application.process.id"] // "")] | @tsv' \
    | while IFS=$'\t' read -r input_index process_id; do
        if [[ "$process_id" =~ ^[0-9]+$ ]] \
          && process_belongs_to_steam "/proc/$process_id/cgroup"; then
          original_sink="$(
            jq --raw-output \
              --argjson index "$input_index" \
              --argjson pid "$process_id" \
              'first(.[] | select(.index == $index and .pid == $pid) | .sink) // empty' \
              "$audio_snapshot_file"
          )"
          target_sink="${original_sink:-$default_sink}"
          pactl move-sink-input "$input_index" "$target_sink" \
            >/dev/null 2>&1 || true
        fi
      done
}

# shellcheck disable=SC2329 # Registered below as the EXIT trap.
cleanup() {
  trap - EXIT
  trap "" INT TERM HUP
  if [ "$cleaned_up" = true ]; then
    return
  fi
  cleaned_up=true

  if [ "$lease_active" = true ]; then
    if [ -n "$router_pid" ]; then
      kill "$router_pid" >/dev/null 2>&1 || true
      wait "$router_pid" >/dev/null 2>&1 || true
      router_pid=""
    fi

    terminate_steam_games

    timeout --kill-after=1s 3s \
      "$steam_command" steam://close/bigpicture >/dev/null 2>&1 || true
    sleep 0.5
    close_stream_windows || true
    restore_windows || true
    restore_audio || true
  fi

  rm -f \
    "$disconnect_marker" \
    "$audio_snapshot_file" \
    "$snapshot_file"
  remove_process_files
  flock --unlock 9 >/dev/null 2>&1 || true
  exec 9>&-
}

exec 9>"$session_lock"
if ! flock --nonblock 9; then
  printf 'Sunshine session refused: another streaming session owns the session lock.\n' >&2
  exit 1
fi
trap cleanup EXIT
trap 'exit 0' INT TERM HUP
rm -f "$disconnect_marker"
umask 077

if systemctl --user --quiet is-active "$pegasus_unit"; then
  printf 'Sunshine session refused: %s is already active.\n' "$pegasus_unit" >&2
  exit 1
fi

case "$SUNSHINE_CLIENT_WIDTH"x"$SUNSHINE_CLIENT_HEIGHT" in
  1280x720|1920x1080|3840x2160) ;;
  *)
    printf 'Unsupported Moonlight resolution: %sx%s. Expected 720p, 1080p, or 4K.\n' \
      "$SUNSHINE_CLIENT_WIDTH" "$SUNSHINE_CLIENT_HEIGHT" >&2
    exit 1
    ;;
esac
case "$SUNSHINE_CLIENT_FPS" in
  30|60) ;;
  *)
    printf 'Unsupported Moonlight frame rate: %s. Expected 30 or 60 FPS.\n' \
      "$SUNSHINE_CLIENT_FPS" >&2
    exit 1
    ;;
esac

systemctl --user start "$steam_unit"
ready_checks=0
for _ in {1..600}; do
  [ ! -e "$disconnect_marker" ] || exit 0
  steam_cgroup="$(
    systemctl --user show --property=ControlGroup --value "$steam_unit" 2>/dev/null
  )"
  if systemctl --user --quiet is-active "$steam_unit" \
    && [ -n "$steam_cgroup" ] \
    && [ -n "$(steam_pids)" ] \
    && steam_ready; then
    ready_checks=$((ready_checks + 1))
    if [ "$ready_checks" -ge 3 ]; then
      break
    fi
  else
    ready_checks=0
  fi
  sleep 0.1
done
if ! systemctl --user --quiet is-active "$steam_unit" \
  || [ -z "$steam_cgroup" ] \
  || [ -z "$(steam_pids)" ] \
  || [ "$ready_checks" -lt 3 ]; then
  printf 'Sunshine session refused: %s did not become ready.\n' "$steam_unit" >&2
  exit 1
fi

initialize_game_registry
if ! steam_game_registry_is_empty; then
  printf 'Sunshine session refused: a Steam game is already running.\n' >&2
  exit 1
fi

audio_snapshot_file="$(mktemp "$XDG_RUNTIME_DIR/sunshine-steam-audio.XXXXXX")"
snapshot_file="$(mktemp "$XDG_RUNTIME_DIR/sunshine-steam-windows.XXXXXX")"
default_sink="$(pactl get-default-sink)"
pactl --format=json list sink-inputs \
  | jq --argjson pids "$(steam_pids_json)" \
    '[.[]
      | (.properties["application.process.id"] // "" | tonumber?) as $pid
      | select($pid != null and ($pids | index($pid)))
      | { index, sink, pid: $pid }
    ]' >"$audio_snapshot_file"
hyprctl clients -j \
  | jq --argjson pids "$(steam_pids_json)" \
    '[.[]
      | select(.pid as $pid | $pids | index($pid))
      | {
          address,
          workspace: (
            if .workspace.id > 0 then
              .workspace.id | tostring
            elif .workspace.name | startswith("special:") then
              .workspace.name
            else
              "name:" + .workspace.name
            end
          )
        }
    ]' >"$snapshot_file"
lease_active=true

write_stream_pids
@streamAudioRouter@ "$steam_unit" "$stream_pids_file" &
router_pid=$!
"$steam_command" steam://open/gamepadui >/dev/null

big_picture_ready=false
for _ in {1..200}; do
  [ ! -e "$disconnect_marker" ] || exit 0
  if steam_big_picture_is_open; then
    big_picture_ready=true
    break
  fi
  systemctl --user --quiet is-active "$steam_unit" || break
  sleep 0.1
done
if [ "$big_picture_ready" != true ]; then
  printf 'Steam Big Picture did not open before the launch timeout.\n' >&2
  exit 1
fi

move_stream_windows
if ! activate_stream_workspace; then
  printf 'Unable to activate Steam streaming workspace %s.\n' "$stream_workspace" >&2
  exit 1
fi

while systemctl --user --quiet is-active "$steam_unit"; do
  [ ! -e "$disconnect_marker" ] || exit 0
  write_stream_pids
  move_stream_windows
  if ! stream_workspace_is_active; then
    activate_stream_workspace || true
  fi
  sleep 0.25
done

printf 'Persistent Steam service stopped during streaming.\n' >&2
exit 1
