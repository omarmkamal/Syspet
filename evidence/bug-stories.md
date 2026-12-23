# Bug Stories (`evidence/bug-stories.md`)

Four real bugs in SysPet, found on 23 December 2026 by testing the guard dog and the brain with
Claude on a Linux VM (Ubuntu 24.04). The outputs below are copied from those tests. The fixes are in
the branches `guard-dog`, `face` and `brain`.

---

## Bug 1: The guard dog missed a program that suddenly used 99% CPU
- **The error:** a program slept for 60 seconds and then used a full core. The guard dog said nothing:
  ```
  ps:   19.9 stranger
  top:  99.0 stranger
  [guard] status=OK | All security checks clean
  ```
- **What it looked like:** the limit of 65% was too high.
- **What it really was:** `ps` shows the average since the program started, so 15 busy seconds after 60
  quiet ones give about 20%.
- **The fix:** `guard/guard.sh` reads the second screen of `top -b -n 2 -d 1`, which shows the last second.
- **Screenshot:** TODO `evidence/bug1.png`

---

## Bug 2: The same program gave a new alert on every patrol
- **The error:** one busy program filled `alerts.log`:
  ```
  00:02:58|CRIT|guard|Unknown high-CPU process: stranger2(pid=590,user=root,cpu=98.7%)
  00:03:01|CRIT|guard|Unknown high-CPU process: stranger2(pid=590,user=root,cpu=99.0%)
  00:03:04|CRIT|guard|Unknown high-CPU process: stranger2(pid=590,user=root,cpu=99.1%)
  ```
- **What it looked like:** the check for "already reported" was missing.
- **What it really was:** the check was there, but it compared the whole text, and the CPU number in it
  changes every time.
- **The fix:** `guard/guard.sh` removes the CPU number with `sed` before it compares.
- **Screenshot:** TODO `evidence/bug2.png`

---

## Bug 3: Failed logins and new users were never noticed
- **The error:** `auth=unavailable` in every line of the guard dog, and no alert after `useradd`.
- **What it looked like:** the search pattern for failed logins was wrong.
- **What it really was:** two problems in `docker-compose.yml`. Only the group `adm` may read
  `/var/log/auth.log`, and our container was not in it. And `useradd` replaces `/etc/passwd` with a new
  file, while a mount of the single file keeps showing the old one.
- **The fix:** `group_add: ["4"]` (4 is `adm`), and mount the folder `/etc` in place of the single files.
- **Screenshot:** TODO `evidence/bug3.png`

---

## Bug 4: A short stress test changed what the brain calls normal
- **The error:** a computer that idles at 4% had a "learned baseline" of 15.9% after 2.5 minutes of stress.
- **What it looked like:** the CPU measurement was wrong.
- **What it really was:** the baseline was an average, and a few very high values pull an average up.
- **The fix:** `brain/brain.sh` uses the median, the middle value. On the same data it stays at 4.0%.
- **Screenshot:** TODO `evidence/bug4.png`
