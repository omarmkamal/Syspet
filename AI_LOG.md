# AI Use Log (`AI_LOG.md`)

Record every AI interaction used while learning and building SysPet: what you asked, what you kept, what you changed, and verify that you can explain every line in the discussion.

| Date | Member | Tool | What Was Asked | What Was Kept | What Was Changed / Learned |
|---|---|---|---|---|---|
| 2026-12-23 | Salma | Claude (Opus 5.6) | Test the guard dog and the brain and find real bugs; help with Git | Fixes in `guard/guard.sh` (CPU from `top`, one alert per process), `docker-compose.yml` (`group_add`, `/etc` folder) and `brain/brain.sh` (median). Claude found these bugs and wrote the fixes. | Claude also drafted `evidence/bug-stories.md` and the added lines in `evidence/decisions.md`. |
| `YYYY-MM-DD` | `<Name>` | Antigravity | Project scaffolding for Bash-only SysPet on Kali VMware | Bash collector/brain/guard architecture and Docker Compose layout | Adjusted thresholds from Kali stress diary, customized creature ASCII faces, verified non-root container mounts |
