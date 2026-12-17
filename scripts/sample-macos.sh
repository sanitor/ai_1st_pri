#!/bin/bash
# Sample a single desktop app instance. No project names or terminal data.
set -euo pipefail
export LC_ALL=C
count=${1:-30}
interval=${2:-2}
if ! [[ "$count" =~ ^[1-9][0-9]*$ && "$interval" =~ ^[1-9][0-9]*$ ]]; then
  echo "Usage: $0 [sample_count] [interval_seconds]" >&2
  exit 2
fi
pid=$(ps -axo pid=,comm= | awk '/\/ai_1st_school_overlay.app\/Contents\/MacOS\/ai_1st_school_overlay$/ {print $1}')
if ! [[ "$pid" =~ ^[0-9]+$ ]]; then
  echo "Expected exactly one running AI 1st Pri. app" >&2
  exit 1
fi
start=$(ps -p "$pid" -o lstart=)
echo 'utc,uptime,cpu_percent,rss_kib'
for ((i=0; i<count; i++)); do
  if [[ "$(ps -p "$pid" -o lstart=)" != "$start" ]]; then
    echo "App exited or restarted during sampling" >&2
    exit 1
  fi
  read -r uptime cpu rss < <(ps -p "$pid" -o etime=,%cpu=,rss=)
  printf '%s,%s,%s,%s\n' "$(date -u +%FT%TZ)" "$uptime" "$cpu" "$rss"
  if (( i + 1 < count )); then sleep "$interval"; fi
done
