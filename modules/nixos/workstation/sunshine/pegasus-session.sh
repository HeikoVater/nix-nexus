readonly stream_output=@connector@
readonly client_width="$SUNSHINE_CLIENT_WIDTH"
readonly client_height="$SUNSHINE_CLIENT_HEIGHT"
readonly client_fps="$SUNSHINE_CLIENT_FPS"

if ! hyprctl monitors all -j \
  | jq --exit-status \
    --arg output "$stream_output" \
    --argjson width @outerWidth@ \
    --argjson height @outerHeight@ \
    --argjson refresh @refreshRate@ \
    'any(.[];
      .name == $output
      and (.disabled | not)
      and .width == $width
      and .height == $height
      and (((.refreshRate - $refresh) | if . < 0 then -. else . end) < 0.001)
    )' >/dev/null; then
  printf 'Sunshine output %s is not active at %sx%s@%s Hz.\n' \
    "$stream_output" \
    @outerWidth@ \
    @outerHeight@ \
    @refreshRateArg@ >&2
  exit 1
fi

# A pre-existing singleton would keep its desktop display and audio
# environment instead of inheriting the streaming session's environment.
if pgrep --uid "$UID" --full -- @pegasusPattern@ \
  >/dev/null; then
  printf 'Sunshine session refused: an existing Pegasus process is already running.\n' >&2
  exit 1
fi

for process in steam steamwebhelper lutris; do
  if pgrep --uid "$UID" --exact "$process" >/dev/null; then
    printf 'Sunshine session refused: an existing %s process is already running.\n' \
      "$process" >&2
    exit 1
  fi
done

hyprctl dispatch moveworkspacetomonitor \
  @workspaceSelector@ "$stream_output" >/dev/null

router_pid=""
session_pid=""

cleanup() {
  if [ -n "$session_pid" ]; then
    kill "$session_pid" >/dev/null 2>&1 || true
    wait "$session_pid" >/dev/null 2>&1 || true
  fi
  if [ -n "$router_pid" ]; then
    kill "$router_pid" >/dev/null 2>&1 || true
    wait "$router_pid" >/dev/null 2>&1 || true
  fi
}

trap cleanup EXIT
trap 'exit 0' INT TERM HUP

@streamAudioRouter@ @pegasusUnit@ &
router_pid=$!

@wrapperDir@/gamescope \
  --backend wayland \
  --fullscreen \
  --output-width @outerWidth@ \
  --output-height @outerHeight@ \
  --nested-width "$client_width" \
  --nested-height "$client_height" \
  --nested-refresh "$client_fps" \
  --nested-unfocused-refresh "$client_fps" \
  --scaler fit \
  --hide-cursor-delay 1000 \
  --rt \
  -- @pegasusCommand@ &
session_pid=$!
wait "$session_pid"
