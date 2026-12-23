#!/usr/bin/env bash
# SysPet Part 4: The Guard Dog (Security Monitor)
# Runs as non-root user inside a read-only container.
# Checks: (1) new listening ports, (2) unknown high-CPU processes,
#         (3) sha256sum file integrity, (4) failed login attempts.

set -u
export LC_ALL=C

DATA_DIR="${DATA_DIR:-/data}"
GUARD_INTERVAL="${GUARD_INTERVAL:-10}"
GUARD_PROC_CPU="${GUARD_PROC_CPU:-65.0}"
ALLOWLIST_PROCS="${ALLOWLIST_PROCS:-ps,gawk,awk,nginx,yes,stress,stress-ng,glxgears,sleep,firefox,firefox-esr,chromium,code,Xorg,gnome-shell,vmtoolsd,dockerd,containerd,systemd}"
AUTH_ALERT_TTL="${AUTH_ALERT_TTL:-120}"

PORTS_BASELINE="$DATA_DIR/ports.baseline"
HASHES_FILE="$DATA_DIR/integrity.sha256"
WATCHED_POLICY="$DATA_DIR/watched_policy.conf"
AUTH_BASELINE="$DATA_DIR/auth_fail.baseline"
GUARD_JSON="$DATA_DIR/guard.json"
ALERTS_FILE="$DATA_DIR/alerts.log"

mkdir -p "$DATA_DIR"

if [ ! -f "$WATCHED_POLICY" ]; then
    printf "# SysPet Guard Dog Watched Security Policy\nallow_ssh_root=no\nfirewall_mode=strict\n" > "$WATCHED_POLICY"
fi

get_listening_ports() {
    # Monitor non-ephemeral listening ports (< 32768) to avoid false alarms
    # from transient OS/container/browser ephemeral ports (32768-60999) after reboot.
    ss -tuln 2>/dev/null | awk '
        NR > 1 && NF >= 5 {
            n = split($5, parts, ":")
            port = parts[n] + 0
            if (port > 0 && port < 32768) {
                print $1 ":" port
            }
        }
    ' | sort -u
}

if [ ! -s "$PORTS_BASELINE" ]; then
    # Wait briefly so sibling services (e.g. web on :8080) finish binding first
    sleep 5
    get_listening_ports > "$PORTS_BASELINE"
fi

if [ ! -s "$HASHES_FILE" ]; then
    : > "$HASHES_FILE"
    for f in /host/etc/passwd /host/etc/group /host/etc/hosts "$WATCHED_POLICY"; do
        if [ -r "$f" ]; then
            sha256sum "$f" >> "$HASHES_FILE"
        fi
    done
fi

find_auth_log() {
    if [ -r /host/var/log/auth.log ]; then
        printf "/host/var/log/auth.log"
    elif [ -r "$DATA_DIR/auth_events.log" ]; then
        printf "%s/auth_events.log" "$DATA_DIR"
    else
        printf ""
    fi
}

count_failed_logins() {
    local logf="$1"
    if [ -z "$logf" ] || [ ! -r "$logf" ]; then
        printf "0"
        return
    fi
    grep -cE 'Failed password|authentication failure|Invalid user' "$logf" 2>/dev/null || printf "0"
}

if [ ! -f "$AUTH_BASELINE" ]; then
    auth_f="$(find_auth_log)"
    count_failed_logins "$auth_f" > "$AUTH_BASELINE"
fi

last_auth_trigger=0
prev_guard_status="OK"
prev_reason=""

log_security_alert() {
    local msg="$1"
    local dt
    dt="$(date '+%Y-%m-%d %H:%M:%S')"
    printf "%s|CRIT|guard|%s\n" "$dt" "$msg" >> "$ALERTS_FILE"
    printf "[ALERT][%s][CRIT][guard] %s\n" "$dt" "$msg"
}

printf "[guard] SysPet Guard Dog started (uid=%s, interval=%ss)\n" "$(id -u)" "$GUARD_INTERVAL"

while true; do
    ts="$(date +%s)"
    dt="$(date '+%Y-%m-%d %H:%M:%S')"
    issues=""

    # Check 1: New listening ports
    current_ports="$(get_listening_ports)"
    new_ports="$(comm -13 "$PORTS_BASELINE" <(printf "%s\n" "$current_ports" | grep -v '^$') | tr '\n' ' ' | sed 's/ $//')"
    if [ -n "$new_ports" ]; then
        issues="New listening port(s): $new_ports"
    fi

    # Check 2: Unknown high-CPU processes
    # ps shows an average since the process started, so a sudden spike stays hidden.
    # top's second screen shows the last second. Columns: 1 pid, 2 user, 9 cpu, 12 name
    high_proc="$(top -b -n 2 -d 1 2>/dev/null | awk '
        /^top -/ { screen++ }
        screen == 2 && $1 ~ /^[0-9]+$/ { print $1, $2, $9, $12 }
    ' | awk -v lim="$GUARD_PROC_CPU" -v allow="$ALLOWLIST_PROCS" '
        BEGIN {
            n = split(allow, arr, ",")
            for (i = 1; i <= n; i++) safe[arr[i]] = 1
        }
        $3 + 0 >= lim {
            cmd = $4
            if (!(cmd in safe)) {
                printf "%s(pid=%s,user=%s,cpu=%s%%)", cmd, $1, $2, $3
                exit 0
            }
        }
    ')"
    if [ -n "$high_proc" ]; then
        [ -n "$issues" ] && issues="$issues; "
        issues="${issues}Unknown high-CPU process: $high_proc"
    fi

    # Check 3: File integrity via sha256sum
    if [ -s "$HASHES_FILE" ]; then
        changed_files="$(sha256sum -c "$HASHES_FILE" 2>/dev/null | awk -F':' '/FAILED/ { gsub(/^[[:space:]]+/, "", $1); printf "%s ", $1 }')"
        if [ -n "$changed_files" ]; then
            [ -n "$issues" ] && issues="$issues; "
            issues="${issues}File integrity changed: ${changed_files% }"
        fi
    fi

    # Check 4: Failed logins
    auth_f="$(find_auth_log)"
    auth_status="unavailable"
    if [ -n "$auth_f" ]; then
        auth_status="active"
        cur_fails="$(count_failed_logins "$auth_f")"
        base_fails=0
        read -r base_fails < "$AUTH_BASELINE" 2>/dev/null || base_fails=0
        if [ "$cur_fails" -gt "$base_fails" ] 2>/dev/null; then
            diff_fails=$(( cur_fails - base_fails ))
            printf "%s\n" "$cur_fails" > "$AUTH_BASELINE"
            last_auth_trigger="$ts"
            [ -n "$issues" ] && issues="$issues; "
            issues="${issues}Failed login attempts (+${diff_fails})"
        elif [ "$last_auth_trigger" -gt 0 ] && [ $(( ts - last_auth_trigger )) -lt "$AUTH_ALERT_TTL" ]; then
            [ -n "$issues" ] && issues="$issues; "
            issues="${issues}Recent failed login detected"
        fi
    fi

    if [ -n "$issues" ]; then
        status="SCARED"
        reason="$issues"
    else
        status="OK"
        reason="All security checks clean (ports, processes, sha256sum, auth=${auth_status})"
    fi

    safe_reason="${reason//\"/\\\"}"
    port_count="$(printf "%s\n" "$current_ports" | grep -c . || printf 0)"

    tmp_json="$DATA_DIR/.guard.json.tmp"
    printf '{\n  "datetime": "%s",\n  "status": "%s",\n  "reason": "%s",\n  "listening_ports_count": %s,\n  "auth_monitor": "%s",\n  "checks": {\n    "new_ports": "%s",\n    "unknown_cpu": "%s",\n    "integrity": "%s",\n    "failed_logins": "%s"\n  }\n}\n' \
        "$dt" "$status" "$safe_reason" "$port_count" "$auth_status" \
        "$([ -n "$new_ports" ] && printf "ALERT" || printf "OK")" \
        "$([ -n "$high_proc" ] && printf "ALERT" || printf "OK")" \
        "$([ -n "${changed_files:-}" ] && printf "ALERT" || printf "OK")" \
        "$([ "$last_auth_trigger" -gt 0 ] && [ $(( ts - last_auth_trigger )) -lt "$AUTH_ALERT_TTL" ] && printf "ALERT" || printf "OK")" > "$tmp_json"
    chmod 644 "$tmp_json" 2>/dev/null || true
    mv "$tmp_json" "$GUARD_JSON"

    # The CPU number changes on every patrol. Remove it before comparing,
    # so the same process gives one alert and not one every 10 seconds.
    alert_key="$(printf "%s" "$reason" | sed 's/,cpu=[0-9.]*%//')"
    if [ "$status" = "SCARED" ] && { [ "$prev_guard_status" != "SCARED" ] || [ "$alert_key" != "$prev_reason" ]; }; then
        log_security_alert "$reason"
    fi
    prev_guard_status="$status"
    prev_reason="$alert_key"

    printf "[guard] %s | status=%s | %s\n" "$dt" "$status" "$reason"
    sleep "$GUARD_INTERVAL"
done
