# Decision Log (`evidence/decisions.md`)

Write each component's options, your team's choice, and why in your own words.

## 1. The Senses (`collector/senses.sh`)
- **Options considered:** Polling `top -bn1` vs computing CPU delta from `/proc/stat`; using `free -m` vs `MemAvailable` from `/proc/meminfo`.
- **Choice:** `/proc/stat` 1-second delta + `/proc/meminfo` (`MemAvailable`) + `df -Pm` + `/proc/sys/fs/file-nr` (VM extra metric).
- **Why:** `top -bn1` averages CPU since boot unless run in multi-iteration mode, whereas two `/proc/stat` snapshots 1s apart give exact current CPU %. Because Kali runs inside VMware with no physical CPU thermal sensor, `/proc/sys/fs/file-nr` (open file handles) gives a real kernel metric for Feverish.

## 2. Log Format (`data/history.csv`)
- **Options considered:** Pipe-separated log, JSON Lines, or CSV with header.
- **Choice:** CSV with header row (`LC_ALL=C`).
- **Why:** Easy to process in `awk -F','` (for `brain.sh`) and split in browser JavaScript (for `report.html`) without external parsers or Python.

## 3. The Brain (`brain/brain.sh`)
- **Options considered:** Simple fixed threshold, exponential smoothing, or Moving Average + Linear Regression trend.
- **Choice:** Overall mean baseline + 24-sample window OLS linear regression (`awk`) projecting 30 minutes ahead.
- **Why:** A pure moving average misses fast ramps (e.g., `fallocate` filling disk or CPU climbing steadily), while linear slope predicts threshold crossings 30 minutes early and explains *why* (e.g., `+%/min` or `-MB/min`).

## 4. The Guard Dog (`guard/guard.sh`)
- **Options considered:** Running privileged container vs non-root (`1000:1000`) read-only container with `network_mode: host` and `pid: host`.
- **Choice:** Non-root, `read_only: true`, `cap_drop: ALL`, `no-new-privileges: true`.
- **Why:** Follows least-privilege container hardening while still reading `/proc`, `ss -tuln`, `ps`, and `sha256sum` checks cleanly.

## 5. Web UI & Report (`web/`)
- **Options considered:** Server-side HTML generation in Bash vs Nginx serving static HTML/CSS/JS + HTML5 `<canvas>` reading `/data/`.
- **Choice:** `nginxinc/nginx-unprivileged:alpine` (non-root, read-only) serving `index.html` and `report.html`.
- **Why:** Keeps the web container simple, fast, dependency-free, and allows live 3-second polling and interactive Canvas charts without reloading the page.
