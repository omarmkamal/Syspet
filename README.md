# README — SysPet: OROO the Monitor Monkey

A pure-Bash + Docker + HTML/CSS/JS system-monitoring pet built for **Kali Linux (VMware)** without Python.

## Team & Ownership
> Note: Split across all 4 feature branches between **Omar Kamal** and **Salma**; every branch is merged into `main` via Pull Requests reviewed by the other member.

| Part | Feature Branch | Owner (Student Name) | Responsibility |
|---|---|---|---|
| **The Senses** | `senses` | Omar Kamal (`omarmkamal`) | `collector/senses.sh`, `collector/Dockerfile`, CSV format, GPU & threshold alerts |
| **The Brain** | `brain` | Omar Kamal (`omarmkamal`) | `brain/brain.sh`, `brain/Dockerfile`, moving average + 30m linear trend in `awk` |
| **The Face & Skeleton** | `face` | Salma | `web/*`, `docker-compose.yml`, Git branches, `README.md`, `report.html` |
| **The Guard Dog** | `guard-dog` | Salma | `guard/guard.sh`, `guard/Dockerfile`, port/process/sha256/auth checks, container hardening |

## Creature Face Credits
| Mood | ASCII Trigger | Drawn / Customized By |
|---|---|---|
| Happy | Default healthy state | Salma |
| Tired | High CPU / Load / Memory | Omar Kamal |
| Hungry | Low free disk space | Omar Kamal |
| Feverish | High temp or VM open-files | Omar Kamal |
| Scared | Guard Dog security alert | Salma |
| Worried | Brain 30-min warning | Omar Kamal |
| Sleeping | Low activity (`<= 34%` CPU for 15s) | Salma |

## Quick Start on Kali Linux (VMware)
```bash
docker compose up -d --build
# Or use the single helper script:
./syspet.sh start
./syspet.sh notify      # Desktop popups via notify-send
./syspet.sh test tired  # Quick mood tester
```
Open in Kali browser:
- Live Pet Dashboard: `http://localhost:8080`
- Last-Hour HTML Report: `http://localhost:8080/report.html`

Edit all thresholds & intervals in one place: `syspet.env`.

Stop services:
```bash
docker compose down
```

## Bonus Features Included
- **Pet Memory:** Tracks the worst day of the week in `brain/brain.sh` (`data/prediction.json`).
- **Sound on Mood Change:** Per-mood Web Audio chimes (`Sound: ON/OFF`) in `web/index.html`.
- **Time-of-Day Awareness:** Morning Canopy / Midday Forage / Sunset Branch / Night Watch.
- **Desktop Notifications:** Run `./syspet.sh notify` on your Kali host to get `notify-send` popups on alerts.
- **Multi-Machine Stats:** Drop teammates' CSVs into `data/machines/<name>.csv` to compare machines in `report.html`.
- **Achievements:** Tracks `"24 Hours Without a Fever"` and healthy/security streaks.

## Git Branching & Pull Request Workflow
- `main` only receives **Pull Requests** from feature branches (`senses`, `face`, `brain`, `guard-dog`).
- Never commit directly to `main` after Stage 1 setup.
- Each member reviews and merges the other member's Pull Requests (Omar ↔ Salma).
- Sync active branches with `git pull origin main` after each PR merge.
