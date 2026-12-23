# AI Usage and Contribution Log

### Salma
- Designed and built the web interface, including the overall design and layout.
- Created the website and implemented the user interface.
- Made the existing commits related to the design, web page, and interface.
- Established the visual identity of Oroo and integrated the design into the project.

### Omar
- Wrote the first version of the four main components: Collector, Guard Dog, Brain, and Web Page.
- Wrote the Dockerfiles, `docker-compose.yml`, and `syspet.conf`.
- Installed Multipass, created the Ubuntu 24.04 virtual machine, and installed Docker inside it.

### Antigravity (AI Assistance)
- Ran setup commands and analyzed error logs when steps failed.
- Assisted with designing Oroo and generating the first version of its seven faces.
- Wrote the initial drafts of the README, DESIGN document, decision log, and bug stories.
- Ran stress tests in `evidence/stress-diary/antigravity-test-vm/` using its own test VM.
- Added the `BIND` setting and the Mac installation instructions.

### Issues Encountered and Corrections

- **Disk prediction:** The Brain component remained in a worried state after disk space was freed because a short-term dip affected the trend line. This was corrected in `forecast()` in `brain/predict.awk`.
- **CPU baseline:** The initial implementation used the average CPU usage as the normal baseline. A single stress test distorted the result, making normal CPU usage appear to be 23% on a machine that idles at 1%. The average was replaced with the median.
- **CPU threshold wording:** The first replacement still used the wording "rarely above 100%", which was subsequently revised.
- **Zombie process threshold:** The initial threshold was set to 5 without sufficient testing. Opening Chrome alone produced 4 zombie processes, so the threshold was increased to 10.
- **Memory stress testing:** The first memory test was too intensive and caused the test VM to run out of memory. The test was repeated with fewer browser tabs.
- **Host operating system compatibility:** The initial implementation did not establish which operating system the user was running. The web page was initially accessible only inside Linux, preventing the Mac browser from reaching it through the VM.
- **Mac installation instructions:** The initial instructions assumed the ZIP file was located in Downloads under an exact filename, causing the copy command to fail. Additionally, commands placed after `multipass shell` in the same command block did not execute as intended. The instructions were subsequently corrected.
