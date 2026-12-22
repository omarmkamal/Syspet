#!/usr/bin/env bash
# Single helper script for running SysPet, desktop notifications, and mood tests on Kali
# Usage:
#   ./syspet.sh start | stop
#   ./syspet.sh notify
#   ./syspet.sh test <happy|tired|hungry|feverish|scared|worried|sleeping|stop>

set -u
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"

stop_tests() {
    killall -9 yes nc 2>/dev/null || true
    pkill -f oroo_fever 2>/dev/null || true
    rm -f "$HOME/big.tmp"
}

case "${1:-}" in
    start)
        mkdir -p "$ROOT_DIR/data"
        chmod 755 "$ROOT_DIR/data" 2>/dev/null || true
        cd "$ROOT_DIR" && docker compose up -d --build
        ;;
    stop)
        cd "$ROOT_DIR" && docker compose down
        ;;
    notify)
        if ! command -v notify-send >/dev/null 2>&1; then
            printf "Install notify-send first: sudo apt update && sudo apt install -y libnotify-bin\n" >&2
            exit 1
        fi
        ALERTS_FILE="$ROOT_DIR/data/alerts.log"
        touch "$ALERTS_FILE"
        printf "[notify] Watching %s ...\n" "$ALERTS_FILE"
        tail -n 0 -F "$ALERTS_FILE" | while IFS='|' read -r dt level source msg; do
            [ -n "${msg:-}" ] || continue
            urgency="normal"
            [ "$level" = "CRIT" ] && urgency="critical"
            notify-send -u "$urgency" "SysPet Alert [$level · $source]" "$msg ($dt)"
        done
        ;;
    test)
        case "${2:-}" in
            tired)
                stop_tests
                for _ in $(seq 1 "$(nproc)"); do yes > /dev/null & done
                printf "[test] TIRED active. Stop with: ./syspet.sh test stop\n"
                ;;
            hungry)
                stop_tests
                avail_mb="$(df -Pm / | awk 'NR==2 { print $4 }')"
                size_mb=$(( avail_mb - 1500 ))
                [ "$size_mb" -gt 0 ] && fallocate -l "${size_mb}M" "$HOME/big.tmp"
                printf "[test] HUNGRY active. Stop with: ./syspet.sh test stop\n"
                ;;
            feverish)
                stop_tests
                for _ in $(seq 1 20); do
                    bash -c 'for i in $(seq 1 500); do eval "exec $((i+10))< /dev/null"; done; exec -a oroo_fever sleep 3600' &
                done
                printf "[test] FEVERISH active. Stop with: ./syspet.sh test stop\n"
                ;;
            scared)
                stop_tests
                nc -lk -p 9999 >/dev/null 2>&1 &
                printf "[test] SCARED active (tcp:9999). Stop with: ./syspet.sh test stop\n"
                ;;
            worried)
                stop_tests
                yes > /dev/null &
                ypid=$!
                (while kill -0 "$ypid" 2>/dev/null; do kill -CONT "$ypid"; sleep 0.25; kill -STOP "$ypid"; sleep 0.55; done) >/dev/null 2>&1 &
                printf "[test] WORRIED active (~42%% CPU). Stop with: ./syspet.sh test stop\n"
                ;;
            sleeping)
                stop_tests
                printf "[test] Idle now — wait 15s for SLEEPING...\n"
                sleep 15 && tail -n 3 "$ROOT_DIR/data/history.csv" 2>/dev/null || true
                ;;
            happy)
                stop_tests
                printf "[test] Waking OROO up to HAPPY...\n"
                find /usr -type f >/dev/null 2>&1
                ;;
            stop)
                stop_tests
                printf "[test] All mood tests stopped.\n"
                ;;
            *)
                printf "Usage: %s test <happy|tired|hungry|feverish|scared|worried|sleeping|stop>\n" "$0"
                exit 1
                ;;
        esac
        ;;
    *)
        printf "Usage: %s <start|stop|notify|test <mood|stop>>\n" "$0"
        exit 1
        ;;
esac
