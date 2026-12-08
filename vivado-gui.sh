#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTAINER_BIN="${CONTAINER_BIN:-$(command -v container || echo /usr/local/bin/container)}"
VIVADO_CPUS="${VIVADO_CPUS:-6}"
VIVADO_MEM="${VIVADO_MEM:-10G}"
PROJECT_DIR="${1:-${HOME}/Documents/Dev}"

mkdir -p "${PROJECT_DIR}"
PROJECT_DIR="$(cd "${PROJECT_DIR}" && pwd)"

exec "${CONTAINER_BIN}" run --rm \
    --name vivado-gui \
    --arch amd64 \
    --rosetta \
    -c "${VIVADO_CPUS}" \
    -m "${VIVADO_MEM}" \
    -p 127.0.0.1:5901:5901 \
    -p 127.0.0.1:6080:6080 \
    -e "VNC_PASSWORD=${VNC_PASSWORD:-vivado}" \
    -e "VNC_GEOMETRY=${VNC_GEOMETRY:-2000x1300}" \
    -e "VNC_DPI=${VNC_DPI:-144}" \
    -e "AUTO_LAUNCH_VIVADO=${AUTO_LAUNCH_VIVADO:-1}" \
    -e "EXIT_WITH_VIVADO=${EXIT_WITH_VIVADO:-0}" \
    -v vivado-tools:/tools/Xilinx \
    -v "${PROJECT_DIR}:/workspace" \
    vivado-2025.2:latest \
    gui
