#!/usr/bin/env bash
set -euo pipefail

APP_PATH="/Applications/Vivado 2025.2.app"
CONTAINER_BIN="${CONTAINER_BIN:-$(command -v container || echo /usr/local/bin/container)}"
WATCHER_PID_FILE="/tmp/vivado-watcher.pid"
LAUNCHER_LOG="/tmp/vivado-launcher.log"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

PURGE_IMAGE=0
PURGE_ALL=0
ASSUME_YES=0

usage() {
    cat <<'EOF'
Usage: ./uninstall-macos-app.sh [OPTIONS]

Uninstalls /Applications/Vivado 2025.2.app, stops any active vivado-watcher
or vivado-gui container, and removes temporary launcher logs/PID files.
By default, your vivado-2025.2:latest image and vivado-tools volume are kept.

Options:
  --purge-image   Also delete the vivado-2025.2:latest container image
  --purge-all     Also delete the image AND the vivado-tools volume (wipes Vivado install!)
  -y, --yes       Skip confirmation prompt when using --purge-all
  -h, --help      Show this help message
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --purge-image)
            PURGE_IMAGE=1
            shift
            ;;
        --purge-all)
            PURGE_IMAGE=1
            PURGE_ALL=1
            shift
            ;;
        -y|--yes)
            ASSUME_YES=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

if [ "${PURGE_ALL}" -eq 1 ] && [ "${ASSUME_YES}" -ne 1 ]; then
    printf "WARNING: --purge-all will permanently delete the 'vivado-tools' volume (your entire Vivado installation and settings). Continue? [y/N] "
    read -r reply
    case "${reply}" in
        y|Y|yes|YES) ;;
        *)
            echo "Aborted."
            exit 1
            ;;
    esac
fi

if [ -f "${WATCHER_PID_FILE}" ]; then
    watcher_pid="$(cat "${WATCHER_PID_FILE}" 2>/dev/null || true)"
    if [ -n "${watcher_pid}" ] && kill -0 "${watcher_pid}" 2>/dev/null; then
        echo "Stopping vivado-watcher (PID ${watcher_pid})..."
        kill "${watcher_pid}" >/dev/null 2>&1 || true
    fi
    rm -f "${WATCHER_PID_FILE}"
fi
rm -f "${LAUNCHER_LOG}"

if [ -x "${CONTAINER_BIN}" ] && "${CONTAINER_BIN}" system status >/dev/null 2>&1; then
    if "${CONTAINER_BIN}" list 2>/dev/null | grep -qE '^vivado-gui[[:space:]].*[[:space:]]running([[:space:]]|$)'; then
        echo "Stopping running vivado-gui container..."
        "${CONTAINER_BIN}" stop vivado-gui >/dev/null 2>&1 || true
    elif "${CONTAINER_BIN}" list --all 2>/dev/null | grep -qE '^vivado-gui[[:space:]]'; then
        "${CONTAINER_BIN}" rm vivado-gui >/dev/null 2>&1 || true
    fi
fi

if [ -d "${APP_PATH}" ]; then
    if [ -x "${LSREGISTER}" ]; then
        "${LSREGISTER}" -u "${APP_PATH}" >/dev/null 2>&1 || true
    fi
    echo "Removing ${APP_PATH}..."
    rm -rf "${APP_PATH}"
else
    echo "${APP_PATH} is not installed."
fi

if [ "${PURGE_IMAGE}" -eq 1 ] && [ -x "${CONTAINER_BIN}" ] && "${CONTAINER_BIN}" system status >/dev/null 2>&1; then
    if "${CONTAINER_BIN}" image inspect vivado-2025.2:latest >/dev/null 2>&1; then
        echo "Deleting container image vivado-2025.2:latest..."
        "${CONTAINER_BIN}" image delete vivado-2025.2:latest
    else
        echo "Image vivado-2025.2:latest not found."
    fi
fi

if [ "${PURGE_ALL}" -eq 1 ] && [ -x "${CONTAINER_BIN}" ] && "${CONTAINER_BIN}" system status >/dev/null 2>&1; then
    if "${CONTAINER_BIN}" volume inspect vivado-tools >/dev/null 2>&1; then
        echo "Deleting persistent volume vivado-tools..."
        "${CONTAINER_BIN}" volume delete vivado-tools
    else
        echo "Volume vivado-tools not found."
    fi
fi

echo ""
echo "Uninstall complete."
if [ "${PURGE_IMAGE}" -eq 0 ]; then
    echo "  - Container image 'vivado-2025.2:latest' was kept."
fi
if [ "${PURGE_ALL}" -eq 0 ]; then
    echo "  - Persistent volume 'vivado-tools' (Vivado installation & settings) was kept."
fi
