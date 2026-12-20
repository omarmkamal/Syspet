#!/usr/bin/env bash
# SysPet Bonus: Desktop Notifications via notify-send on Kali Linux host
# Usage: ./notify.sh [path/to/alerts.log]

set -u

ALERTS_FILE="${1:-./data/alerts.log}"

if ! command -v notify-send >/dev/null 2>&1; then
    printf "notify-send not found. Install it on Kali with: sudo apt install -y libnotify-bin\n" >&2
    exit 1
fi

touch "$ALERTS_FILE"
printf "[notify] Watching %s for new SysPet alerts...\n" "$ALERTS_FILE"

tail -n 0 -F "$ALERTS_FILE" | while IFS='|' read -r dt level source msg; do
    [ -n "${msg:-}" ] || continue
    urgency="normal"
    [ "$level" = "CRIT" ] && urgency="critical"
    notify-send -u "$urgency" "SysPet Alert [$level · $source]" "$msg ($dt)"
done
