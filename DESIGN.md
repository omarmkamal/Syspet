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
  12. `gpu_pct` (Hardware DRM GPU busy % from `/sys/class/drm`, or VMware `vmwgfx` display/compositor load % fallback)

## B. Thresholds (Calibrate From Your Stress Diary)
- **CPU Tired:** `CPU_WARN=50%` or `LOAD_WARN=4.0` (replace with your measured idle vs stress numbers from `evidence/stress-diary/`).
- **Memory Tired:** `MEM_WARN=85%`.
- **Disk Hungry:** `DISK_FREE_WARN_MB=2048` (2 GB free) or `DISK_PCT_WARN=85%`.
- **Feverish (VM Extra Metric):** `TEMP_WARN=75°C` on bare metal; in Kali VMware (`temp_c=0`), `OPEN_FILES_WARN=15000` triggers Feverish.
- **Sleeping:** Current CPU `<= 34%` across 3 consecutive samples (15 seconds: 3 x 5s) with hysteresis wake at `> 40%`, calibrated to our measured Kali VMware desktop idle (`26%–32%` with Firefox and Docker running).

## C. Personality & Creature
- **Creature Name:** OROO the Monitor Monkey (register with your TA in Stage 1).
- **Voice:** Playful jungle-canopy monitor monkey that talks about branches, banana barrels (disk), and canopy heat.
- **Habit:** Chatters and swings branches whenever active TCP sockets (`net_conns`) exceed `35`.
- **Time-of-day awareness:** Displays Morning Canopy / Midday Forage / Sunset Branch / Night Watch.

## D. Extra Metric (VMware VM)
- Because VMware VMs do not expose physical CPU thermal sensors (`/sys/class/thermal`), we collect **allocated open file handles** (`/proc/sys/fs/file-nr`) as our VM extra metric for **Feverish**, plus active TCP socket count (`net_conns`) for OROO's personality habit.

## E. Report Style
- Dedicated `report.html` styled with `style.css` (clean light student dashboard + print stylesheet).
- Includes 4 KPI summary cards, an HTML5 `<canvas>` line chart of CPU % and Memory % over the last 60 minutes (with `CPU_WARN` threshold line from `syspet.env`), a Mood Distribution table, Recent Alerts table, Team Machines table, and Last 10 Telemetry Rows table.

