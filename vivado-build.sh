#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTAINER_BIN="${CONTAINER_BIN:-$(command -v container || echo /usr/local/bin/container)}"

if ! "${CONTAINER_BIN}" system status >/dev/null 2>&1; then
    echo "Iniciando servicio de Apple Containers..."
    "${CONTAINER_BIN}" system start --enable-kernel-install
fi

echo "Asegurando builder con recursos suficientes (4 CPUs, 4G RAM)..."
if ! "${CONTAINER_BIN}" builder status >/dev/null 2>&1; then
    "${CONTAINER_BIN}" builder start --cpus 4 --memory 4G || true
fi

echo "Construyendo imagen vivado-2025.2:latest (amd64)..."
"${CONTAINER_BIN}" build \
    --arch amd64 \
    --cpus 4 \
    --memory 4G \
    -t vivado-2025.2:latest \
    "${SCRIPT_DIR}"

if ! "${CONTAINER_BIN}" volume inspect vivado-tools >/dev/null 2>&1; then
    echo "Creando volumen persistente vivado-tools (máx. 150G sparse)..."
    "${CONTAINER_BIN}" volume create -s 150G vivado-tools
else
    echo "El volumen vivado-tools ya existe."
fi

echo "Listo. Siguiente paso: ./vivado-install.sh"
