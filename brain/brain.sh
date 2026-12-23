#!/usr/bin/env bash
# SysPet Part 3: The Brain (Predictor)
# Pure Bash + awk: learns "normal" baseline from history.csv, calculates moving average
# and linear trend over the recent window, and predicts mood for the next 30 minutes.
# Usage:
#   ./brain.sh                   (continuous service loop)
#   ./brain.sh <csv_file> --once (one-shot test against recorded stress-diary CSV)

set -u
export LC_ALL=C

DATA_DIR="${DATA_DIR:-/data}"
HISTORY_FILE="${1:-$DATA_DIR/history.csv}"
ONCE_MODE="${2:-}"

BRAIN_INTERVAL="${BRAIN_INTERVAL:-5}"
WINDOW="${WINDOW:-12}"
MIN_SAMPLES="${MIN_SAMPLES:-4}"
CPU_WARN="${CPU_WARN:-50}"
MEM_WARN="${MEM_WARN:-85}"
DISK_FREE_WARN_MB="${DISK_FREE_WARN_MB:-2048}"

PREDICTION_JSON="$DATA_DIR/prediction.json"
ALERTS_FILE="$DATA_DIR/alerts.log"

mkdir -p "$DATA_DIR"
prev_status="OK"

analyze_history() {
    local csv_path="$1"
    local dt
    dt="$(date '+%Y-%m-%d %H:%M:%S')"

    if [ ! -s "$csv_path" ]; then
        printf '{"datetime":"%s","status":"LEARNING","predicted_mood":"Happy","reason":"Waiting for collector history.csv","samples":0,"baseline":{"cpu_avg":0,"mem_avg":0,"disk_free_avg":0},"projection_30m":{"cpu":0,"mem":0,"disk_free_mb":0},"memory":{"worst_day":"N/A","worst_day_cpu":0},"achievements":{"fever_free_hours":0,"fever_free_24h":false}}\n' "$dt"
        return 0
    fi

    awk -F',' -v win="$WINDOW" -v min_s="$MIN_SAMPLES" \
        -v cpu_w="$CPU_WARN" -v mem_w="$MEM_WARN" -v disk_w="$DISK_FREE_WARN_MB" \
        -v dt="$dt" '
        NR == 1 { next }
        NF >= 11 {
            n++
            ts[n] = $1 + 0
            cpu[n] = $3 + 0
            mem[n] = $4 + 0
            dfree[n] = $5 + 0
            mood[n] = $11
            gsub(/\r/, "", mood[n])

            sum_cpu += cpu[n]
            sum_mem += mem[n]
            sum_df  += dfree[n]

            # Pet memory: aggregate per weekday using gawk strftime
            dname = strftime("%A", ts[n])
            day_cnt[dname]++
            day_cpu[dname] += cpu[n]
            if (mood[n] != "Happy" && mood[n] != "Sleeping") {
                day_bad[dname]++
            }
            if (mood[n] == "Feverish") {
                last_fever_ts = ts[n]
            }
        }
        END {
            worst_day = "N/A"
            worst_score = -1
            worst_cpu = 0
            for (d in day_cnt) {
                avg_d_cpu = day_cpu[d] / day_cnt[d]
                score = (day_bad[d] * 100.0 / day_cnt[d]) + (avg_d_cpu * 0.5)
                if (score > worst_score) {
                    worst_score = score
                    worst_day = d
                    worst_cpu = avg_d_cpu
                }
            }

            fever_hours = 0
            if (n > 0) {
                ref_ts = (last_fever_ts > 0) ? last_fever_ts : ts[1]
                fever_hours = (ts[n] - ref_ts) / 3600.0
                if (fever_hours < 0) fever_hours = 0
            }
            fever_24h = (fever_hours >= 24.0) ? "true" : "false"

            if (n < min_s) {
                printf "{\"datetime\":\"%s\",\"status\":\"LEARNING\",\"predicted_mood\":\"Happy\",\"reason\":\"Learning normal baseline (%d/%d samples collected)\",\"samples\":%d,\"baseline\":{\"cpu_avg\":%.1f,\"mem_avg\":%.1f,\"disk_free_avg\":%.0f},\"projection_30m\":{\"cpu\":%.1f,\"mem\":%.1f,\"disk_free_mb\":%.0f},\"memory\":{\"worst_day\":\"%s\",\"worst_day_cpu\":%.1f},\"achievements\":{\"fever_free_hours\":%.2f,\"fever_free_24h\":%s}}\n", \
                    dt, n, min_s, n, (n>0?sum_cpu/n:0), (n>0?sum_mem/n:0), (n>0?sum_df/n:0), (n>0?sum_cpu/n:0), (n>0?sum_mem/n:0), (n>0?sum_df/n:0), worst_day, worst_cpu, fever_hours, fever_24h
                exit 0
            }

            # Normal = the median (middle value). A short stress test pulls the
            # average up, but it does not move the middle.
            asort(cpu, sorted_cpu)
            asort(mem, sorted_mem)
            middle = int((n + 1) / 2)
            base_cpu = sorted_cpu[middle]
            base_mem = sorted_mem[middle]
            base_df  = sum_df / n

            start = (n > win) ? (n - win + 1) : 1
            k = n - start + 1
            t0 = ts[start]

            sx = 0; sx2 = 0
            sy_c = 0; sxy_c = 0
            sy_m = 0; sxy_m = 0
            sy_d = 0; sxy_d = 0

            for (i = start; i <= n; i++) {
                x = (ts[i] - t0) / 60.0
                sx += x
                sx2 += x * x

                sy_c += cpu[i];   sxy_c += x * cpu[i]
                sy_m += mem[i];   sxy_m += x * mem[i]
                sy_d += dfree[i]; sxy_d += x * dfree[i]
            }

            avg_c = sy_c / k
            avg_m = sy_m / k
            avg_d = sy_d / k

            denom = (k * sx2) - (sx * sx)
            if (denom > 0.0001) {
                slope_c = ((k * sxy_c) - (sx * sy_c)) / denom
                slope_m = ((k * sxy_m) - (sx * sy_m)) / denom
                slope_d = ((k * sxy_d) - (sx * sy_d)) / denom
            } else {
                slope_c = 0; slope_m = 0; slope_d = 0
            }

            proj_c = avg_c + (slope_c * 30.0)
            proj_m = avg_m + (slope_m * 30.0)
            proj_d = avg_d + (slope_d * 30.0)

            if (proj_c < 0) proj_c = 0; if (proj_c > 100) proj_c = 100
            if (proj_m < 0) proj_m = 0; if (proj_m > 100) proj_m = 100
            if (proj_d < 0) proj_d = 0

            # Recent 3-sample average so a resolved spike clears immediately
            r_start = (n >= 3) ? (n - 2) : 1
            r_cnt = n - r_start + 1
            r_c = 0; r_m = 0
            for (i = r_start; i <= n; i++) {
                r_c += cpu[i]
                r_m += mem[i]
            }
            recent_c = r_c / r_cnt
            recent_m = r_m / r_cnt
            prev_c = (n >= 2) ? cpu[n-1] : cpu[n]
            prev_m = (n >= 2) ? mem[n-1] : mem[n]

            status = "OK"
            pred_mood = "Happy"
            reason = sprintf("Stable within learned baseline (CPU normal %.1f%%, MEM normal %.1f%%, Disk avg %.0f MB)", base_cpu, base_mem, base_df)

            if (proj_c >= cpu_w && cpu[n] >= cpu_w * 0.76 && recent_c >= cpu_w * 0.78 && (slope_c > 0.5 || recent_c >= cpu_w * 0.82)) {
                status = "WORRIED"
                pred_mood = "Worried"
                reason = sprintf("CPU moving avg %.1f%% (trend %+.2f%%/min) -> projected %.1f%% in 30m (threshold %s%%)", avg_c, slope_c, proj_c, cpu_w)
            } else if (proj_d <= disk_w && dfree[n] <= avg_d * 1.05 && (slope_d < -5.0 || avg_d <= disk_w * 1.15)) {
                status = "WORRIED"
                pred_mood = "Worried"
                reason = sprintf("Disk free %.0f MB (trend %+.1f MB/min) -> projected %.0f MB in 30m (threshold %s MB)", avg_d, slope_d, proj_d, disk_w)
            } else if (proj_m >= mem_w && recent_m >= mem_w * 0.65 && mem[n] >= prev_m - 3.0 && ((slope_m > 0.5 && avg_m >= mem_w * 0.65) || avg_m >= mem_w * 0.85)) {
                status = "WORRIED"
                pred_mood = "Worried"
                reason = sprintf("Memory moving avg %.1f%% (trend %+.2f%%/min) -> projected %.1f%% in 30m (threshold %s%%)", avg_m, slope_m, proj_m, mem_w)
            }

            printf "{\"datetime\":\"%s\",\"status\":\"%s\",\"predicted_mood\":\"%s\",\"reason\":\"%s\",\"samples\":%d,\"baseline\":{\"cpu_avg\":%.1f,\"mem_avg\":%.1f,\"disk_free_avg\":%.0f},\"slopes_per_min\":{\"cpu\":%.2f,\"mem\":%.2f,\"disk_free_mb\":%.1f},\"projection_30m\":{\"cpu\":%.1f,\"mem\":%.1f,\"disk_free_mb\":%.0f},\"memory\":{\"worst_day\":\"%s\",\"worst_day_cpu\":%.1f},\"achievements\":{\"fever_free_hours\":%.2f,\"fever_free_24h\":%s}}\n", \
                dt, status, pred_mood, reason, n, base_cpu, base_mem, base_df, slope_c, slope_m, slope_d, proj_c, proj_m, proj_d, worst_day, worst_cpu, fever_hours, fever_24h
        }
    ' "$csv_path"
}

build_machines_json() {
    local out_tmp="$DATA_DIR/.machines.json.tmp"
    local out_file="$DATA_DIR/machines.json"
    local first=1
    local f mname row

    printf "[" > "$out_tmp"
    for f in "$HISTORY_FILE" "$DATA_DIR"/machines/*.csv; do
        [ -s "$f" ] || continue
        if [ "$f" = "$HISTORY_FILE" ]; then
            mname="this-kali-vm"
        else
            mname="$(basename "$f" .csv)"
        fi
        row="$(awk -F',' -v name="$mname" '
            NR == 1 { next }
            NF >= 6 {
                n++; sc += $3; sm += $4
                if ($3 + 0 > mc) mc = $3 + 0
                if (n == 1 || $5 + 0 < md) md = $5 + 0
            }
            END {
                if (n > 0) {
                    printf "{\"machine\":\"%s\",\"samples\":%d,\"avg_cpu\":%.1f,\"max_cpu\":%.1f,\"avg_mem\":%.1f,\"min_disk_mb\":%.0f}", name, n, sc/n, mc, sm/n, md
                }
            }
        ' "$f")"
        if [ -n "$row" ]; then
            [ "$first" -eq 0 ] && printf "," >> "$out_tmp"
            printf "%s" "$row" >> "$out_tmp"
            first=0
        fi
    done
    printf "]\n" >> "$out_tmp"
    chmod 644 "$out_tmp" 2>/dev/null || true
    mv "$out_tmp" "$out_file"
}

if [ "$ONCE_MODE" = "--once" ]; then
    result_json="$(analyze_history "$HISTORY_FILE")"
    printf "%s\n" "$result_json"
    exit 0
fi

printf "[brain] SysPet Brain started (interval=%ss, window=%s samples)\n" "$BRAIN_INTERVAL" "$WINDOW"

while true; do
    result_json="$(analyze_history "$HISTORY_FILE")"

    tmp_json="$DATA_DIR/.prediction.json.tmp"
    printf "%s\n" "$result_json" > "$tmp_json"
    chmod 644 "$tmp_json" 2>/dev/null || true
    mv "$tmp_json" "$PREDICTION_JSON"

    build_machines_json

    cur_status="$(printf "%s" "$result_json" | sed -n 's/.*"status":"\([^"]*\)".*/\1/p')"
    cur_reason="$(printf "%s" "$result_json" | sed -n 's/.*"reason":"\([^"]*\)".*/\1/p')"

    printf "[brain] status=%s | %s\n" "$cur_status" "$cur_reason"

    if [ "$cur_status" = "WORRIED" ] && [ "$prev_status" != "WORRIED" ]; then
        dt_now="$(date '+%Y-%m-%d %H:%M:%S')"
        printf "%s|WARN|brain|%s\n" "$dt_now" "$cur_reason" >> "$ALERTS_FILE"
        printf "[ALERT][%s][WARN][brain] %s\n" "$dt_now" "$cur_reason"
    fi
    prev_status="$cur_status"

    sleep "$BRAIN_INTERVAL"
done
