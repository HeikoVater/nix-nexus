set -euo pipefail

out_dir="$1"
tmp_file="$(mktemp "$out_dir/cooling.json.XXXXXX")"
sensors_json="$(sensors -j 2>/dev/null || printf '{}')"

temps_json="$(@jq@/bin/jq '
  def dimm_label(chip):
    if chip | endswith("-51") then "DIMM 1"
    elif chip | endswith("-53") then "DIMM 2"
    else "DIMM"
    end;

  def temp_rank(sensorLabel):
    if sensorLabel == "CPU Control" then 10
    elif sensorLabel | test("^CPU CCD [0-9]+$") then 20 + ((sensorLabel | capture("^CPU CCD (?<index>[0-9]+)$").index) | tonumber)
    elif sensorLabel == "CPU Die" then 30
    elif sensorLabel == "CPU Package" then 40
    elif sensorLabel == "System" then 50
    elif sensorLabel == "NVMe" then 60
    elif sensorLabel | test("^NVMe Sensor [0-9]+$") then 60 + ((sensorLabel | capture("^NVMe Sensor (?<index>[0-9]+)$").index) | tonumber)
    elif sensorLabel | test("^DIMM [0-9]+$") then 70 + ((sensorLabel | capture("^DIMM (?<index>[0-9]+)$").index) | tonumber)
    elif sensorLabel | test("^GPU ") then 80
    else 90
    end;

  def clean_temp_label(chip; sensorLabel):
    if chip | test("^spd5118-") then
      dimm_label(chip)
    elif chip | test("^nvme-") then
      if sensorLabel == "Composite" then "NVMe"
      elif sensorLabel == "Sensor 1" then "NVMe Sensor 1"
      elif sensorLabel == "Sensor 2" then "NVMe Sensor 2"
      else "NVMe " + sensorLabel
      end
    else
      sensorLabel
      | sub("^Package id 0$"; "CPU Package")
      | sub("^CPUTIN$"; "CPU")
      | sub("^SYSTIN$"; "System")
      | sub("^AUXTIN[0-9]*$"; "Auxiliary")
      | sub("^Tctl$"; "CPU Control")
      | sub("^Tdie$"; "CPU Die")
      | (
        if test("^Tccd[0-9]+$") then
          "CPU CCD " + (capture("^Tccd(?<index>[0-9]+)$").index)
        else
          .
        end
      )
      | sub("^edge$"; "GPU Edge")
      | sub("^junction$"; "GPU Junction")
      | sub("^temp[0-9]+$"; "Temperature")
    end;

  [
    to_entries[]
    | select(.value | type == "object")
    | .key as $chip
    | .value
    | to_entries[]
    | select(.value | type == "object")
    | .key as $label
    | .value as $props
    | ($props | to_entries | map(select(.key | endswith("_input"))) | first? | .value) as $input
    | select($input != null)
    | select(($label | test("(?i)^fan")) | not)
    | select(
        (($props | keys | join(" ")) | test("_crit|_max|_alarm"))
        or ($label | test("(?i)(cpu|package|tdie|tctl|tccd|temp|sys|board|composite|edge|junction|pch|vrm)"))
      )
    | {
        label: clean_temp_label($chip; $label),
        value: ($input | tonumber)
      }
  ]
  | map(. + { rank: temp_rank(.label) })
  | sort_by(.rank, .label)
  | .[:8]
  | if length == 0 then
      [{ label: "No thermal sensors", text: "Unavailable" }]
    else
      map(del(.rank) | . + {
        text: ((((.value * 10) | round) / 10 | tostring) + " C")
      })
    end
' <<< "$sensors_json")"

fans_json="$(@jq@/bin/jq '
  def fan_rank(sensorLabel):
    if sensorLabel | test("^Fan [0-9]+$") then
      (sensorLabel | capture("^Fan (?<index>[0-9]+)$").index | tonumber)
    else
      999
    end;

  [
    to_entries[]
    | select(.value | type == "object")
    | .value
    | to_entries[]
    | select(.value | type == "object")
    | .key as $label
    | .value as $props
    | ($props | to_entries | map(select(.key | endswith("_input"))) | first? | .value) as $input
    | select($input != null)
    | select($label | test("(?i)^fan"))
    | {
        label: ($label | sub("(?i)^fan"; "Fan ")),
        value: ($input | tonumber)
      }
    | select(.value > 0)
  ]
  | map(. + { rank: fan_rank(.label) })
  | sort_by(.rank, .label)
  | .[:6]
  | if length == 0 then
      [{ label: "No fan telemetry", text: "Unavailable" }]
    else
      map(del(.rank) | . + {
        text: ((.value | round | tostring) + " RPM")
      })
    end
' <<< "$sensors_json")"

@jq@/bin/jq -n \
  --argjson temps "$temps_json" \
  --argjson fans "$fans_json" \
  '{
    temps: $temps,
    fans: $fans
  }' > "$tmp_file"

chmod 0644 "$tmp_file"
mv "$tmp_file" "$out_dir/cooling.json"
