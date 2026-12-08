#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTAINER_BIN="${CONTAINER_BIN:-$(command -v container || echo /usr/local/bin/container)}"
VIVADO_CPUS="${VIVADO_CPUS:-6}"
VIVADO_MEM="${VIVADO_MEM:-10G}"
MODE="${1:-gui}"

INSTALLER_BIN="$(find "${SCRIPT_DIR}/installer" -maxdepth 1 -type f -name '*.bin' | head -n 1 || true)"
if [ -z "${INSTALLER_BIN}" ]; then
    echo "ERROR: No .bin installer found in ${SCRIPT_DIR}/installer/" >&2
    exit 1
fi

case "${MODE}" in
    gui)
        exec "${CONTAINER_BIN}" run --rm \
            --name vivado-install-gui \
            --arch amd64 \
            --rosetta \
            -c "${VIVADO_CPUS}" \
            -m "${VIVADO_MEM}" \
            -p 127.0.0.1:5901:5901 \
            -p 127.0.0.1:6080:6080 \
            -e "VNC_PASSWORD=${VNC_PASSWORD:-vivado}" \
            -e "VNC_GEOMETRY=${VNC_GEOMETRY:-2000x1300}" \
            -e "VNC_DPI=${VNC_DPI:-144}" \
            -v vivado-tools:/tools/Xilinx \
            --mount "type=bind,source=${SCRIPT_DIR}/installer,target=/installer,readonly" \
            vivado-2025.2:latest \
            install-gui
        ;;
    cli)
        exec "${CONTAINER_BIN}" run --rm -it \
            --name vivado-install-cli \
            --arch amd64 \
            --rosetta \
            -c "${VIVADO_CPUS}" \
            -m "${VIVADO_MEM}" \
            -v vivado-tools:/tools/Xilinx \
            --mount "type=bind,source=${SCRIPT_DIR}/installer,target=/installer,readonly" \
            vivado-2025.2:latest \
            install-cli
        ;;
    *)
        echo "Uso: $0 [gui|cli]" >&2
        exit 1
        ;;
esac
