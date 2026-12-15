# Docker Compact

Reclaim Windows disk space from Docker Desktop's WSL 2 data disk. The script runs TRIM when Docker is open, stops Docker Desktop, waits for the VHDX to be released, and runs DiskPart. It reports the file size before and after and starts Docker again if it was open.

Requires Windows, Docker Desktop with the WSL 2 backend, and a Docker CLI that supports `docker desktop start` and `stop`. The script expects the default data disk at `%LOCALAPPDATA%\Docker\wsl\disk\docker_data.vhdx`.

1. Run `docker-compact.bat` and approve the Windows UAC prompt for DiskPart.
2. To run it from any directory, run `install-path.bat`, restart your terminal app, then enter `docker-compact`.
3. Run `remove-path.bat` from the same folder to remove its entry from your user PATH. Both helpers preserve unrelated entries and leave the machine PATH alone.

Containers are temporarily unavailable during compaction. The script does not prune images, containers, or volumes.
