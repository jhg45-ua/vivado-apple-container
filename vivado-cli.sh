#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTAINER_BIN="${CONTAINER_BIN:-$(command -v container || echo /usr/local/bin/container)}"
VIVADO_CPUS="${VIVADO_CPUS:-6}"
VIVADO_MEM="${VIVADO_MEM:-10G}"
PROJECT_DIR="${HOME}/Documents/Dev"

if [ "${1:-}" = "--project" ]; then
    if [ -z "${2:-}" ]; then
        echo "ERROR: --project requiere una ruta de directorio." >&2
        exit 1
    fi
    PROJECT_DIR="$2"
    shift 2
fi

mkdir -p "${PROJECT_DIR}"
PROJECT_DIR="$(cd "${PROJECT_DIR}" && pwd)"

TTY_FLAGS=(-i)
if [ -t 0 ] && [ -t 1 ]; then
    TTY_FLAGS=(-it)
fi

exec "${CONTAINER_BIN}" run --rm "${TTY_FLAGS[@]}" \
    --arch amd64 \
    --rosetta \
    -c "${VIVADO_CPUS}" \
    -m "${VIVADO_MEM}" \
    -v vivado-tools:/tools/Xilinx \
    -v "${PROJECT_DIR}:/workspace" \
    vivado-2025.2:latest \
    cli "$@"
