service="borgbackup-job-@hostName@.service"
timer="borgbackup-job-@hostName@.timer"

prop() {
  local unit="$1"
  local property="$2"

  systemctl show "$unit" --property="$property" --value 2>/dev/null || true
}

clean_value() {
  local value="$1"
  local fallback="$2"

  if [ -z "$value" ] || [ "$value" = "n/a" ]; then
    printf '%s' "$fallback"
  else
    printf '%s' "$value"
  fi
}

timer_active="$(prop "$timer" ActiveState)"
next_run="$(clean_value "$(prop "$timer" NextElapseUSecRealtime)" "Not scheduled")"
last_trigger="$(clean_value "$(prop "$timer" LastTriggerUSec)" "Never")"

service_active="$(prop "$service" ActiveState)"
service_result="$(prop "$service" Result)"
service_status="$(clean_value "$(prop "$service" ExecMainStatus)" "0")"

if [ -z "$timer_active$service_active" ]; then
  summary="Unavailable"
  detail="Backup units were not found"
elif [ "$service_active" = "active" ]; then
  summary="Running"
  detail="Borg is writing a new archive"
elif [ "$timer_active" != "active" ]; then
  summary="Paused"
  detail="The backup timer is not active"
elif [ "$last_trigger" = "Never" ]; then
  summary="Scheduled"
  detail="Waiting for the first scheduled run"
elif [ "$service_result" = "success" ]; then
  summary="Healthy"
  detail="Last run completed successfully"
elif [ -n "$service_result" ]; then
  summary="Attention"
  detail="Last result: $service_result (exit $service_status)"
else
  summary="Idle"
  detail="Waiting for the next scheduled run"
fi

write_snapshot "$summary" "$last_trigger" "$next_run" "$detail"
