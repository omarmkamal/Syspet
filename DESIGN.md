# SysPet Design Choices (`DESIGN.md`)

> Note: Update the thresholds in Section B and creature customization in Section C after running your team's stress diary on Kali Linux VMware and registering your creature with your TA.

## A. Log Format
- **File:** `data/history.csv`
- **Format:** CSV with header row, comma-separated (`LC_ALL=C` dot decimals).
- **Columns (in order):**
  1. `timestamp` (Unix epoch seconds from `date +%s`)
  2. `datetime` (`YYYY-MM-DD HH:MM:SS`)
  3. `cpu_pct` (Percentage 0.0–100.0 computed from `/proc/stat` delta)
  4. `mem_pct` (Percentage 0.0–100.0 computed from `MemTotal` and `MemAvailable`)
  5. `disk_free_mb` (Available MB on `/` via `df -Pm`)
  6. `disk_pct` (Disk used percentage)
  7. `load_1m` (1-minute load average from `/proc/loadavg`)
  8. `temp_c` (CPU temperature in Celsius if thermal zone exists; `0` in VMware VM)
  9. `open_files` (Allocated kernel file handles from `/proc/sys/fs/file-nr`)
  10. `net_conns` (Active TCP + TCP6 sockets from `/proc/net/tcp*`)
  11. `mood` (Base sensor mood: `Happy`, `Tired`, `Hungry`, `Feverish`)

## B. Thresholds (Calibrate From Your Stress Diary)
- **CPU Tired:** `CPU_WARN=50%` or `LOAD_WARN=2.0` (replace with your measured idle vs stress numbers from `evidence/stress-diary/`).
- **Memory Tired:** `MEM_WARN=85%`.
- **Disk Hungry:** `DISK_FREE_WARN_MB=2048` (2 GB free) or `DISK_PCT_WARN=85%`.
- **Feverish (VM Extra Metric):** `TEMP_WARN=75°C` on bare metal; in Kali VMware (`temp_c=0`), `OPEN_FILES_WARN=15000` triggers Feverish.
- **Sleeping:** CPU `< 15%`, Load `< 0.8`, and `Happy` for 24 consecutive samples (~2 minutes).

## C. Personality & Creature
- **Creature Name:** Noktu the Cyber-Owl (customize & register with your TA in Stage 1).
- **Voice:** Guarded, alert night-watch owl that speaks in nest/wing metaphors.
- **Habit:** Ruffles its feathers whenever active network sockets (`net_conns`) exceed `35`.
- **Time-of-day awareness:** Displays Morning Perch / Afternoon Watch / Evening Patrol / Night Owl Mode.

## D. Extra Metric (VMware VM)
- Because VMware VMs do not expose physical CPU thermal sensors (`/sys/class/thermal`), we collect **allocated open file handles** (`/proc/sys/fs/file-nr`) as our VM extra metric for **Feverish**, plus active TCP socket count (`net_conns`) for Noktu's personality habit.

## E. Report Style
- Dedicated `report.html` styled with `style.css` (dark-mode screen layout + clean print stylesheet).
- Includes 4 KPI summary cards, an HTML5 `<canvas>` line chart of CPU % and Memory % over the last 60 minutes (with 70% threshold line), a Mood Distribution table, Recent Alerts table, and Last 10 Telemetry Rows table.

