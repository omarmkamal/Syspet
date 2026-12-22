#!/usr/bin/env bash
# SysPet Part 1: The Senses (Collector)
# Collects CPU, Memory, Disk, Load, Temperature (or VM extra metric), and Network connections
# Writes CSV history to /data/history.csv and threshold alerts to /data/alerts.log

set -u
export LC_ALL=C

DATA_DIR="${DATA_DIR:-/data}"
PROC_DIR="${PROC_DIR:-/host/proc}"
SYS_DIR="${SYS_DIR:-/host/sys}"
DISK_TARGET="${DISK_TARGET:-/host/root}"

# Fallbacks when running directly on Kali host outside Docker
[ -d "$PROC_DIR" ] || PROC_DIR="/proc"
[ -d "$SYS_DIR" ] || SYS_DIR="/sys"
[ -d "$DISK_TARGET" ] || DISK_TARGET="/"

COLLECT_INTERVAL="${COLLECT_INTERVAL:-5}"
CPU_WARN="${CPU_WARN:-50}"
MEM_WARN="${MEM_WARN:-85}"
LOAD_WARN="${LOAD_WARN:-4.0}"
DISK_FREE_WARN_MB="${DISK_FREE_WARN_MB:-2048}"
DISK_PCT_WARN="${DISK_PCT_WARN:-85}"
TEMP_WARN="${TEMP_WARN:-75}"
OPEN_FILES_WARN="${OPEN_FILES_WARN:-15000}"
SLEEP_CPU_MAX="${SLEEP_CPU_MAX:-34}"
ALERT_COOLDOWN="${ALERT_COOLDOWN:-60}"

HISTORY_FILE="$DATA_DIR/history.csv"
ALERTS_FILE="$DATA_DIR/alerts.log"
SENSES_JSON="$DATA_DIR/senses.json"

mkdir -p "$DATA_DIR"
chmod 755 "$DATA_DIR" 2>/dev/null || true

# Create CSV header if history.csv does not exist or is empty
if [ ! -s "$HISTORY_FILE" ]; then
    printf "timestamp,datetime,cpu_pct,mem_pct,disk_free_mb,disk_pct,load_1m,temp_c,open_files,net_conns,mood,gpu_pct\n" > "$HISTORY_FILE"
fi
chmod 644 "$HISTORY_FILE" 2>/dev/null || true

# Track last alert time per metric so alerts.log stays readable
last_cpu_alert=0
last_mem_alert=0
last_disk_alert=0
last_fever_alert=0

log_alert() {
    local level="$1"
    local source="$2"
    local message="$3"
    local dt
    dt="$(date '+%Y-%m-%d %H:%M:%S')"
    printf "%s|%s|%s|%s\n" "$dt" "$level" "$source" "$message" >> "$ALERTS_FILE"
    chmod 644 "$ALERTS_FILE" 2>/dev/null || true
    printf "[ALERT][%s][%s] %s - %s\n" "$dt" "$level" "$source" "$message"
}

get_cpu_pct() {
    local line1 line2
    read -r line1 < "$PROC_DIR/stat"
    sleep 1
    read -r line2 < "$PROC_DIR/stat"

    awk -v l1="$line1" -v l2="$line2" '
        BEGIN {
            split(l1, a, /[[:space:]]+/)
            split(l2, b, /[[:space:]]+/)
            tot1 = a[2]+a[3]+a[4]+a[5]+a[6]+a[7]+a[8]+a[9]
            tot2 = b[2]+b[3]+b[4]+b[5]+b[6]+b[7]+b[8]+b[9]
            idle1 = a[5] + a[6]
            idle2 = b[5] + b[6]
            dtot = tot2 - tot1
            didle = idle2 - idle1
            if (dtot <= 0) {
                printf "0.0"
            } else {
                printf "%.1f", ((dtot - didle) * 100.0) / dtot
            }
        }
    '
}

get_mem_pct() {
    awk '
        /^MemTotal:/     { total = $2 }
        /^MemAvailable:/ { avail = $2 }
        END {
            if (total > 0) {
                printf "%.1f", ((total - avail) * 100.0) / total
            } else {
                printf "0.0"
            }
        }
    ' "$PROC_DIR/meminfo"
}

get_disk_metrics() {
    df -Pm "$DISK_TARGET" 2>/dev/null | awk '
        NR == 2 {
            gsub(/%/, "", $5)
            printf "%s %s", $4, $5
        }
    '
}

get_load_1m() {
    awk '{ print $1 }' "$PROC_DIR/loadavg"
}

get_temp_c() {
    local max_temp=0
    local f val
    for f in "$SYS_DIR"/class/thermal/thermal_zone*/temp; do
        [ -r "$f" ] || continue
        read -r val < "$f" 2>/dev/null || continue
        if [ -n "$val" ] && [ "$val" -gt 0 ] 2>/dev/null; then
            local c=$(( val / 1000 ))
            if [ "$c" -gt "$max_temp" ]; then
                max_temp="$c"
            fi
        fi
    done
    printf "%d" "$max_temp"
}

get_open_files() {
    if [ -r "$PROC_DIR/sys/fs/file-nr" ]; then
        awk '{ print $1 }' "$PROC_DIR/sys/fs/file-nr"
    else
        printf "0"
    fi
}

get_net_conns() {
    local c4=0 c6=0
    if [ -r "$PROC_DIR/net/tcp" ]; then
        c4=$(awk 'NR > 1 { c++ } END { print c+0 }' "$PROC_DIR/net/tcp")
    fi
    if [ -r "$PROC_DIR/net/tcp6" ]; then
        c6=$(awk 'NR > 1 { c++ } END { print c+0 }' "$PROC_DIR/net/tcp6")
    fi
    printf "%d" "$(( c4 + c6 ))"
}

get_gpu_metrics() {
    # Output: "<gpu_pct> <gpu_driver>"
    local f val cur max drv="none"
    for f in "$SYS_DIR"/class/drm/card[0-9]/device/uevent; do
        [ -r "$f" ] || continue
        drv="$(awk -F'=' '/^DRIVER=/{print $2; exit}' "$f" 2>/dev/null)"
        [ -n "$drv" ] && break
    done
    drv="${drv:-virtual}"

    # 1. Hardware DRM busy % (AMD / supported DRM drivers)
    for f in "$SYS_DIR"/class/drm/card[0-9]/device/gpu_busy_percent; do
        [ -r "$f" ] || continue
        read -r val < "$f" 2>/dev/null || continue
        if [ -n "$val" ]; then
            printf "%.1f %s" "$val" "$drv"
            return
        fi
    done

    # 2. Intel i915 frequency ratio
    for f in "$SYS_DIR"/class/drm/card[0-9]/gt_cur_freq_mhz; do
        [ -r "$f" ] || continue
        local max_f="${f/gt_cur_freq_mhz/gt_max_freq_mhz}"
        if [ -r "$max_f" ]; then
            read -r cur < "$f" 2>/dev/null || cur=0
            read -r max < "$max_f" 2>/dev/null || max=0
            if [ "${max:-0}" -gt 0 ] 2>/dev/null; then
                awk -v c="$cur" -v m="$max" -v d="$drv" 'BEGIN { printf "%.1f %s", (c*100.0)/m, d }'
                return
            fi
        fi
    done

    # 3. VMware virtual GPU (vmwgfx) fallback: display/compositor render load
    local disp_pct
    disp_pct="$(ps -eo %cpu,comm --no-headers 2>/dev/null | awk '
        $2 ~ /^(Xorg|Xwayland|xfwm4|xfdesktop|gnome-shell|kwin|glxgears|firefox|firefox-esr|chromium)$/ { s += $1 }
        END { if (s > 100) s = 100; printf "%.1f", s + 0 }
    ')"
    printf "%s %s" "${disp_pct:-0.0}" "$drv"
}

printf "[senses] SysPet Collector started (interval=%ss, proc=%s, disk=%s)\n" "$COLLECT_INTERVAL" "$PROC_DIR" "$DISK_TARGET"

while true; do
    ts="$(date +%s)"
    dt="$(date '+%Y-%m-%d %H:%M:%S')"

    cpu_pct="$(get_cpu_pct)"
    mem_pct="$(get_mem_pct)"
    read -r disk_free_mb disk_pct <<< "$(get_disk_metrics)"
    disk_free_mb="${disk_free_mb:-0}"
    disk_pct="${disk_pct:-0}"
    load_1m="$(get_load_1m)"
    temp_c="$(get_temp_c)"
    open_files="$(get_open_files)"
    net_conns="$(get_net_conns)"
    read -r gpu_pct gpu_driver <<< "$(get_gpu_metrics)"
    gpu_pct="${gpu_pct:-0.0}"
    gpu_driver="${gpu_driver:-virtual}"

    is_cpu_high="$(awk -v c="$cpu_pct" -v w="$CPU_WARN" -v l="$load_1m" -v lw="$LOAD_WARN" 'BEGIN { print (c + 0 >= w + 0 || l + 0 >= lw + 0) ? 1 : 0 }')"
    is_mem_high="$(awk -v m="$mem_pct" -v w="$MEM_WARN" 'BEGIN { print (m + 0 >= w + 0) ? 1 : 0 }')"
    is_disk_low="$(awk -v df="$disk_free_mb" -v dfw="$DISK_FREE_WARN_MB" -v dp="$disk_pct" -v dpw="$DISK_PCT_WARN" 'BEGIN { print (df + 0 <= dfw + 0 || dp + 0 >= dpw + 0) ? 1 : 0 }')"
    is_fever="$(awk -v t="$temp_c" -v tw="$TEMP_WARN" -v of="$open_files" -v ofw="$OPEN_FILES_WARN" 'BEGIN { print ((t + 0 > 0 && t + 0 >= tw + 0) || (t + 0 == 0 && of + 0 >= ofw + 0)) ? 1 : 0 }')"

    is_cpu_high="${is_cpu_high:-0}"
    is_mem_high="${is_mem_high:-0}"
    is_disk_low="${is_disk_low:-0}"
    is_fever="${is_fever:-0}"

    if [ "$is_fever" -eq 1 ]; then
        mood="Feverish"
    elif [ "$is_disk_low" -eq 1 ]; then
        mood="Hungry"
    elif [ "$is_cpu_high" -eq 1 ] || [ "$is_mem_high" -eq 1 ]; then
        mood="Tired"
    else
        mood="Happy"
    fi

    if [ "$is_cpu_high" -eq 1 ] && [ $(( ts - last_cpu_alert )) -ge "$ALERT_COOLDOWN" ]; then
        log_alert "WARN" "senses" "High CPU/Load detected (CPU=${cpu_pct}%, Load=${load_1m})"
        last_cpu_alert="$ts"
    fi

    if [ "$is_mem_high" -eq 1 ] && [ $(( ts - last_mem_alert )) -ge "$ALERT_COOLDOWN" ]; then
        log_alert "WARN" "senses" "High Memory usage detected (MEM=${mem_pct}%)"
        last_mem_alert="$ts"
    fi

    if [ "$is_disk_low" -eq 1 ] && [ $(( ts - last_disk_alert )) -ge "$ALERT_COOLDOWN" ]; then
        log_alert "WARN" "senses" "Low disk space detected (Free=${disk_free_mb}MB, Used=${disk_pct}%)"
        last_disk_alert="$ts"
    fi

    if [ "$is_fever" -eq 1 ] && [ $(( ts - last_fever_alert )) -ge "$ALERT_COOLDOWN" ]; then
        if [ "$temp_c" -gt 0 ]; then
            log_alert "WARN" "senses" "High CPU temperature detected (${temp_c}C)"
        else
            log_alert "WARN" "senses" "VM extra metric high: open file handles=${open_files}"
        fi
        last_fever_alert="$ts"
    fi

    printf "%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n" \
        "$ts" "$dt" "$cpu_pct" "$mem_pct" "$disk_free_mb" "$disk_pct" \
        "$load_1m" "$temp_c" "$open_files" "$net_conns" "$mood" "$gpu_pct" >> "$HISTORY_FILE"
    chmod 644 "$HISTORY_FILE" 2>/dev/null || true

    tmp_json="$DATA_DIR/.senses.json.tmp"
    printf '{\n  "timestamp": %s,\n  "datetime": "%s",\n  "cpu_pct": %s,\n  "mem_pct": %s,\n  "disk_free_mb": %s,\n  "disk_pct": %s,\n  "load_1m": %s,\n  "temp_c": %s,\n  "open_files": %s,\n  "net_conns": %s,\n  "gpu_pct": %s,\n  "gpu_driver": "%s",\n  "senses_mood": "%s",\n  "thresholds": {\n    "cpu_warn": %s,\n    "mem_warn": %s,\n    "load_warn": %s,\n    "disk_free_warn_mb": %s,\n    "disk_pct_warn": %s,\n    "temp_warn": %s,\n    "open_files_warn": %s,\n    "sleep_cpu_max": %s\n  }\n}\n' \
        "$ts" "$dt" "$cpu_pct" "$mem_pct" "$disk_free_mb" "$disk_pct" \
        "$load_1m" "$temp_c" "$open_files" "$net_conns" "$gpu_pct" "$gpu_driver" "$mood" \
        "$CPU_WARN" "$MEM_WARN" "$LOAD_WARN" "$DISK_FREE_WARN_MB" "$DISK_PCT_WARN" "$TEMP_WARN" "$OPEN_FILES_WARN" "$SLEEP_CPU_MAX" > "$tmp_json"
    chmod 644 "$tmp_json" 2>/dev/null || true
    mv "$tmp_json" "$SENSES_JSON"

    printf "[senses] %s | CPU=%s%% MEM=%s%% GPU=%s%%(%s) DISK=%sMB(%s%%) LOAD=%s TEMP=%sC FILES=%s NET=%s | mood=%s\n" \
        "$dt" "$cpu_pct" "$mem_pct" "$gpu_pct" "$gpu_driver" "$disk_free_mb" "$disk_pct" "$load_1m" "$temp_c" "$open_files" "$net_conns" "$mood"

    sleep_sec=$(( COLLECT_INTERVAL > 1 ? COLLECT_INTERVAL - 1 : 1 ))
    sleep "$sleep_sec"
done
