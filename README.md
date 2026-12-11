# Malina Server v0.1

Ultra-lightweight **Malina Server** firmware, WebUI, and bot runner for Raspberry Pi (target: Raspberry Pi Zero 2 W / Raspberry Pi OS Lite armhf).

## Repository Structure

- `boot/server.conf` — firmware and runtime configuration (`/boot/server.conf`)
- `webui/server.py` & `webui/malina-webui.html` — web control panel and config API
- `bot/` — Telegram and Discord bot runners
- `scripts/build-profile.sh` & `scripts/build-image.sh` — profile preparation and image build scripts
- `assets/` — project graphics and assets
- `.github/workflows/build.yml` — automated CI checks and firmware build pipeline

## Build & CI

Workflow **Build Malina Server Image** runs on pushes and pull requests to `main` (and via `workflow_dispatch`):

1. Installs build tools (`curl`, `xz-utils`, `e2fsprogs`, `dosfstools`, `python3`).
2. Checks project files and compiles `webui/server.py`.
3. Restores/saves cache under `.cache/malina`.
4. Runs `scripts/build-profile.sh` and `scripts/build-image.sh`.
