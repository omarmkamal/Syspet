# Stress Diary (`evidence/stress-diary/`)

Each team member must run **at least 3 stress experiments** on their own Kali Linux VMware machine and save:
1. Exact commands & timestamps
2. A screenshot of SysPet changing mood (with terminal **username and hostname visible**)
3. The matching lines from `data/history.csv`
4. Output of testing `brain.sh` on that recorded CSV (`./brain/brain.sh evidence/stress-diary/<file>.csv --once`)

## Experiment 1 — CPU Stress (`Tired` mood)
```bash
# Terminal 1 (show username@hostname and time)
whoami; hostname; date
yes > /dev/null &
yes > /dev/null &
# Wait ~2 minutes while collector logs history.csv, take screenshot, then stop:
killall yes
date
```

## Experiment 2 — Disk Stress (`Hungry` mood)
```bash
# Adjust size depending on your VMware free disk space (check df -h first!)
df -h /
date
fallocate -l 4G ~/big.tmp
# Wait ~30-60s for collector & brain to detect drop, take screenshot, then clean up:
rm -f ~/big.tmp
date
```

## Experiment 3 — Memory Stress (`Tired` / high MEM%)
```bash
date
# Open several Firefox/Chromium tabs or run a pure-bash memory consumer briefly,
# watch MEM % climb, take screenshot, then close tabs.
date
```

## Experiment 4 (Optional Guard Dog Test — `Scared` mood)
```bash
# Test new listening port detection:
nc -lk -p 9999 &
# Take screenshot showing Scared mood, then close:
kill %1
```
