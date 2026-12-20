# README — SysPet: Noktu the Cyber-Owl

A pure-Bash + Docker + HTML/CSS/JS system-monitoring pet built for **Kali Linux (VMware)** without Python.

## Team & Ownership (Fill in Your Names)
| Part | Branch | Owner (Student Name) | Responsibility |
|---|---|---|---|
| **The Senses** | `senses` | `<Member 1>` | `collector/senses.sh`, `collector/Dockerfile`, CSV format & threshold alerts |
| **The Face & Skeleton** | `face` | `<Member 2>` | `web/*`, `docker-compose.yml`, Git branches, `README.md`, `report.html` |
| **The Brain** | `brain` | `<Member 3>` | `brain/brain.sh`, `brain/Dockerfile`, moving average + 30m linear trend in `awk` |
| **The Guard Dog** | `guard-dog` | `<Member 4>` | `guard/guard.sh`, `guard/Dockerfile`, port/process/sha256/auth checks, container hardening |

## Creature Face Credits
| Mood | ASCII Trigger | Drawn / Customized By |
|---|---|---|
| Happy | Default healthy state | `<Member>` |
| Tired | High CPU / Load / Memory | `<Member>` |
| Hungry | Low free disk space | `<Member>` |
| Feverish | High temp or VM open-files | `<Member>` |
| Scared | Guard Dog security alert | `<Member>` |
| Worried | Brain 30-min warning | `<Member>` |
| Sleeping | Low activity for >= 2 min | `<Member>` |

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
