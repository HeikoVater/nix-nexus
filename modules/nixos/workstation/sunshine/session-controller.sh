readonly session_unit=@unit@
readonly other_unit=@otherUnit@
readonly stream_output=@connector@
readonly stream_workspace=@workspace@
readonly stream_workspace_selector=@workspaceSelector@
readonly disconnect_marker="$XDG_RUNTIME_DIR/@disconnectMarker@"
readonly session_environment="$XDG_RUNTIME_DIR/@environmentFile@"
readonly session_lock="$XDG_RUNTIME_DIR/sunshine-streaming-session.lock"

cleanup() {
  trap - EXIT
  trap "" INT TERM HUP
  systemctl --user stop "$session_unit" >/dev/null 2>&1 || true
  rm -f "$disconnect_marker" "$session_environment"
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

  if [ -z "$local_monitor" ]; then
    printf 'Unable to determine the focused local monitor.\n' >&2
    return 1
  fi

  hyprctl --batch \
    "dispatch workspace $stream_workspace_selector ; dispatch focusmonitor $local_monitor ; dispatch movecursor $cursor_x $cursor_y" \
    >/dev/null

  stream_workspace_is_active
}

exec 9>"$session_lock"
if ! flock --nonblock 9; then
  printf 'Sunshine session refused: another streaming session owns the session lock.\n' >&2
  exit 1
fi

if systemctl --user --quiet is-active "$other_unit"; then
  printf 'Sunshine session refused: %s is already active.\n' "$other_unit" >&2
  exit 1
fi

trap cleanup EXIT
trap 'exit 0' INT TERM HUP
rm -f "$disconnect_marker"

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

umask 077
printf 'SUNSHINE_CLIENT_WIDTH=%s\nSUNSHINE_CLIENT_HEIGHT=%s\nSUNSHINE_CLIENT_FPS=%s\n' \
  "$SUNSHINE_CLIENT_WIDTH" \
  "$SUNSHINE_CLIENT_HEIGHT" \
  "$SUNSHINE_CLIENT_FPS" \
  >"$session_environment"

systemctl --user reset-failed "$session_unit" >/dev/null 2>&1 || true
if ! systemctl --user start "$session_unit"; then
  exit 1
fi

gamescope_ready=false
for _ in {1..200}; do
  [ ! -e "$disconnect_marker" ] || exit 0
  if hyprctl clients -j \
    | jq --exit-status --arg workspace "$stream_workspace" \
      'any(.[]; .class == "gamescope" and .workspace.name == $workspace)' \
      >/dev/null; then
    gamescope_ready=true
    break
  fi

  if ! systemctl --user --quiet is-active "$session_unit"; then
    break
  fi

  sleep 0.1
done

if [ "$gamescope_ready" != true ]; then
  printf 'Gamescope did not map to workspace %s before the launch timeout.\n' \
    "$stream_workspace" >&2
  exit 1
fi

if ! activate_stream_workspace; then
  exit 1
fi

while systemctl --user --quiet is-active "$session_unit"; do
  [ ! -e "$disconnect_marker" ] || exit 0
  if ! stream_workspace_is_active; then
    activate_stream_workspace || true
  fi
  sleep 1
done

if systemctl --user --quiet is-failed "$session_unit"; then
  exit 1
fi
