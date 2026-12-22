# README — SysPet: OROO Monkey Pet

A pure-Bash + Docker + HTML/CSS/JS system-monitoring pet built for **Kali Linux (VMware)** without Python.

## Team & Ownership (Fill in Your Names)
| Part | Branch | Owner (Student Name) | Responsibility |
|---|---|---|---|
| **The Senses** | `senses`  | `collector/senses.sh`, `collector/Dockerfile`, CSV format & threshold alerts |
| **The Face & Skeleton** | `face` | `web/*`, `docker-compose.yml`, Git branches, `README.md`, `report.html` |
| **The Brain** | `brain` | `brain/brain.sh`, `brain/Dockerfile`, moving average + 30m linear trend in `awk` |
| **The Guard Dog** | `guard-dog` | `guard/guard.sh`, `guard/Dockerfile`, port/process/sha256/auth checks, container hardening |

## Creature Face Credits
| Mood | ASCII Trigger | Drawn / Customized By |
|---|---|---|
| Happy | Default healthy state | 
| Tired | High CPU / Load / Memory | 
| Hungry | Low free disk space | 
| Feverish | High temp or VM open-files | 
| Scared | Guard Dog security alert | 
| Worried | Brain 30-min warning | 
| Sleeping | Low activity for >= 2 min | 

## Quick Start on Kali Linux (VMware)
```bash
docker compose up -d --build
```
Open in Kali browser:
- Live Pet Dashboard: `http://localhost:8080`
- Last-Hour HTML Report: `http://localhost:8080/report.html`

Stop services:
```bash
docker compose down
```

## Project Structure
```text
syspet/
├── collector/        # Part 1: Bash + awk sensor collector
├── brain/            # Part 3: Bash + awk 30-minute predictor
├── guard/            # Part 4: Non-root, read-only security guard dog
├── web/              # Part 2: Nginx + HTML/CSS/JS pet UI & last-hour report
├── data/             # Shared runtime logs (history.csv, alerts.log, JSON state)
├── evidence/         # Stress diary screenshots, bug stories, decision log
├── docker-compose.yml
├── DESIGN.md
├── AI_LOG.md
└── README.md
```
