#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_PATH="/Applications/Vivado 2025.2.app"
CONTENTS_DIR="${APP_PATH}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
CONTAINER_BIN="${CONTAINER_BIN:-$(command -v container || echo /usr/local/bin/container)}"
ICON_SRC="${SCRIPT_DIR}/vivado-icon.png"
TMP_EXTRACTED_ICON=""

if [ ! -f "${ICON_SRC}" ] && [ -x "${CONTAINER_BIN}" ] && "${CONTAINER_BIN}" system status >/dev/null 2>&1; then
    if "${CONTAINER_BIN}" image inspect vivado-2025.2:latest >/dev/null 2>&1 \
        && ! "${CONTAINER_BIN}" list 2>/dev/null | grep -qE '^vivado-gui[[:space:]].*[[:space:]]running([[:space:]]|$)'; then
        TMP_ICON_OUT_DIR="$(mktemp -d)"
        if "${CONTAINER_BIN}" run --rm --arch amd64 --rosetta -c 2 -m 1G \
            -v vivado-tools:/tools/Xilinx \
            -v "${TMP_ICON_OUT_DIR}:/workspace" \
            vivado-2025.2:latest cli \
            bash -c 'cp /tools/Xilinx/2025.2/Vivado/doc/images/vivado_logo.png /workspace/vivado-icon.png 2>/dev/null' >/dev/null 2>&1; then
            if [ -f "${TMP_ICON_OUT_DIR}/vivado-icon.png" ]; then
                TMP_EXTRACTED_ICON="${TMP_ICON_OUT_DIR}/vivado-icon.png"
                ICON_SRC="${TMP_EXTRACTED_ICON}"
            fi
        fi
        if [ -z "${TMP_EXTRACTED_ICON}" ]; then
            rm -rf "${TMP_ICON_OUT_DIR}"
        fi
    fi
fi

echo "Creando ${APP_PATH}..."
rm -rf "${APP_PATH}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cat <<'EOF' > "${CONTENTS_DIR}/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>es</string>
    <key>CFBundleDisplayName</key>
    <string>Vivado 2025.2</string>
    <key>CFBundleExecutable</key>
    <string>vivado-launcher</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>local.vivado.apple-container</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Vivado 2025.2</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2025.2</string>
    <key>CFBundleVersion</key>
    <string>2025.2</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
EOF

if [ -f "${ICON_SRC}" ]; then
    TMP_ICON_DIR="$(mktemp -d)"
    ICONSET_DIR="${TMP_ICON_DIR}/AppIcon.iconset"
    SQUARE_PNG="${TMP_ICON_DIR}/square.png"
    mkdir -p "${ICONSET_DIR}"

    cp "${ICON_SRC}" "${SQUARE_PNG}"
    WIDTH="$(sips -g pixelWidth "${SQUARE_PNG}" | awk '/pixelWidth/ {print $2}')"
    HEIGHT="$(sips -g pixelHeight "${SQUARE_PNG}" | awk '/pixelHeight/ {print $2}')"
    if [ "${WIDTH}" -ne "${HEIGHT}" ]; then
        MAX_DIM=$(( WIDTH > HEIGHT ? WIDTH : HEIGHT ))
        sips --padToHeightWidth "${MAX_DIM}" "${MAX_DIM}" "${SQUARE_PNG}" >/dev/null
    fi

    sips -z 16 16     "${SQUARE_PNG}" --out "${ICONSET_DIR}/icon_16x16.png" >/dev/null
    sips -z 32 32     "${SQUARE_PNG}" --out "${ICONSET_DIR}/icon_16x16@2x.png" >/dev/null
    sips -z 32 32     "${SQUARE_PNG}" --out "${ICONSET_DIR}/icon_32x32.png" >/dev/null
    sips -z 64 64     "${SQUARE_PNG}" --out "${ICONSET_DIR}/icon_32x32@2x.png" >/dev/null
    sips -z 128 128   "${SQUARE_PNG}" --out "${ICONSET_DIR}/icon_128x128.png" >/dev/null
    sips -z 256 256   "${SQUARE_PNG}" --out "${ICONSET_DIR}/icon_128x128@2x.png" >/dev/null
    sips -z 256 256   "${SQUARE_PNG}" --out "${ICONSET_DIR}/icon_256x256.png" >/dev/null
    sips -z 512 512   "${SQUARE_PNG}" --out "${ICONSET_DIR}/icon_256x256@2x.png" >/dev/null
    sips -z 512 512   "${SQUARE_PNG}" --out "${SQUARE_PNG%.png}_512.png" >/dev/null
    cp "${SQUARE_PNG%.png}_512.png" "${ICONSET_DIR}/icon_512x512.png"
    sips -z 1024 1024 "${SQUARE_PNG}" --out "${ICONSET_DIR}/icon_512x512@2x.png" >/dev/null

    iconutil -c icns "${ICONSET_DIR}" -o "${RESOURCES_DIR}/AppIcon.icns"
    rm -rf "${TMP_ICON_DIR}"
    if [ -n "${TMP_EXTRACTED_ICON}" ]; then
        rm -rf "$(dirname "${TMP_EXTRACTED_ICON}")"
    fi
    echo "Icono AppIcon.icns generado correctamente."
else
    echo "Aviso: no se encontró ${ICON_SRC}; la app usará el icono por defecto."
fi

cat <<'EOF' > "${MACOS_DIR}/vivado-launcher"
#!/usr/bin/env bash
set -euo pipefail

export PATH="/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"

CONTAINER_BIN="${CONTAINER_BIN:-/usr/local/bin/container}"
PROJECT_DIR="${VIVADO_PROJECT_DIR:-${HOME}/Documents/Dev}"
VIVADO_CPUS="${VIVADO_CPUS:-6}"
VIVADO_MEM="${VIVADO_MEM:-10G}"
VNC_GEOMETRY="${VNC_GEOMETRY:-2000x1300}"
VNC_DPI="${VNC_DPI:-144}"
VNC_PASSWORD="${VNC_PASSWORD:-vivado}"
LOG_FILE="/tmp/vivado-launcher.log"
WATCHER_PID_FILE="/tmp/vivado-watcher.pid"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

exec >>"${LOG_FILE}" 2>&1
echo "=== $(date '+%Y-%m-%d %H:%M:%S') Lanzando Vivado 2025.2 ==="

notify() {
    local msg="$1"
    osascript -e "display notification \"${msg}\" with title \"Vivado 2025.2\"" >/dev/null 2>&1 || true
}

alert_error() {
    local msg="$1"
    osascript -e "display alert \"Error al iniciar Vivado 2025.2\" message \"${msg}\" as critical" >/dev/null 2>&1 || true
}

start_watcher() {
    if [ -f "${WATCHER_PID_FILE}" ]; then
        local old_pid
        old_pid="$(cat "${WATCHER_PID_FILE}" 2>/dev/null || true)"
        if [ -n "${old_pid}" ] && kill -0 "${old_pid}" 2>/dev/null; then
            kill "${old_pid}" >/dev/null 2>&1 || true
        fi
    fi
    nohup "${SCRIPT_DIR}/vivado-watcher" >/dev/null 2>&1 &
    printf '%s\n' "$!" > "${WATCHER_PID_FILE}"
}

if [ ! -x "${CONTAINER_BIN}" ]; then
    alert_error "No se encontró el binario ${CONTAINER_BIN}."
    exit 1
fi

if ! "${CONTAINER_BIN}" system status >/dev/null 2>&1; then
    notify "Iniciando Apple Containers..."
    if ! "${CONTAINER_BIN}" system start --enable-kernel-install; then
        alert_error "No se pudo iniciar el servicio Apple Containers. Revisa ${LOG_FILE}."
        exit 1
    fi
fi

if "${CONTAINER_BIN}" list 2>/dev/null | grep -qE '^vivado-gui[[:space:]].*[[:space:]]running([[:space:]]|$)'; then
    notify "Reconectando a Vivado 2025.2..."
    open "vnc://127.0.0.1:5901"
    start_watcher
    exit 0
fi

# Limpiar un contenedor previo parado si existiera
if "${CONTAINER_BIN}" list --all 2>/dev/null | grep -qE '^vivado-gui[[:space:]]'; then
    "${CONTAINER_BIN}" rm vivado-gui >/dev/null 2>&1 || true
fi

if nc -z 127.0.0.1 5901 >/dev/null 2>&1; then
    if "${CONTAINER_BIN}" list 2>/dev/null | grep -qE '^vivado-install-gui[[:space:]].*[[:space:]]running([[:space:]]|$)'; then
        alert_error "El puerto VNC 5901 está ocupado por vivado-install-gui. Detén primero ese contenedor (container stop vivado-install-gui)."
    else
        alert_error "El puerto 5901 ya está en uso por otro proceso."
    fi
    exit 1
fi

mkdir -p "${PROJECT_DIR}"
PROJECT_DIR="$(cd "${PROJECT_DIR}" && pwd)"

notify "Iniciando Vivado 2025.2..."
if ! "${CONTAINER_BIN}" run -d --rm \
    --name vivado-gui \
    --arch amd64 \
    --rosetta \
    -c "${VIVADO_CPUS}" \
    -m "${VIVADO_MEM}" \
    -p 127.0.0.1:5901:5901 \
    -p 127.0.0.1:6080:6080 \
    -e "VNC_PASSWORD=${VNC_PASSWORD}" \
    -e "VNC_GEOMETRY=${VNC_GEOMETRY}" \
    -e "VNC_DPI=${VNC_DPI}" \
    -e "AUTO_LAUNCH_VIVADO=1" \
    -e "EXIT_WITH_VIVADO=1" \
    -v vivado-tools:/tools/Xilinx \
    -v "${PROJECT_DIR}:/workspace" \
    vivado-2025.2:latest \
    gui; then
    alert_error "Falló el arranque del contenedor vivado-gui. Revisa ${LOG_FILE}."
    exit 1
fi

for _ in $(seq 1 60); do
    if nc -z 127.0.0.1 5901 >/dev/null 2>&1; then
        sleep 1
        open "vnc://127.0.0.1:5901"
        start_watcher
        exit 0
    fi
    if ! "${CONTAINER_BIN}" list 2>/dev/null | grep -qE '^vivado-gui[[:space:]].*[[:space:]]running([[:space:]]|$)'; then
        LOGS="$("${CONTAINER_BIN}" logs vivado-gui 2>&1 | tail -n 10 || true)"
        echo "Contenedor detenido inesperadamente: ${LOGS}"
        alert_error "El contenedor vivado-gui se detuvo antes de abrir VNC. Revisa ${LOG_FILE}."
        exit 1
    fi
    sleep 0.5
done

alert_error "Tiempo de espera agotado esperando al puerto VNC 5901. Revisa ${LOG_FILE}."
exit 1
EOF

cat <<'EOF' > "${MACOS_DIR}/vivado-watcher"
#!/usr/bin/env bash
set -euo pipefail

export PATH="/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"

CONTAINER_BIN="${CONTAINER_BIN:-/usr/local/bin/container}"
LOG_FILE="/tmp/vivado-launcher.log"
WATCHER_PID_FILE="/tmp/vivado-watcher.pid"

exec >>"${LOG_FILE}" 2>&1

cleanup_pid() {
    if [ -f "${WATCHER_PID_FILE}" ] && [ "$(cat "${WATCHER_PID_FILE}" 2>/dev/null || true)" = "$$" ]; then
        rm -f "${WATCHER_PID_FILE}"
    fi
}
trap cleanup_pid EXIT

notify() {
    local msg="$1"
    /usr/bin/osascript -e "display notification \"${msg}\" with title \"Vivado 2025.2\"" >/dev/null 2>&1 || true
}

is_container_running() {
    "${CONTAINER_BIN}" list 2>/dev/null | grep -qE '^vivado-gui[[:space:]].*[[:space:]]running([[:space:]]|$)'
}

has_gui_client() {
    /usr/sbin/lsof -nP -iTCP:5901 -sTCP:ESTABLISHED 2>/dev/null | grep -qE -- '->(127\.0\.0\.1|\[::1\]):5901' \
        || /usr/sbin/lsof -nP -iTCP:6080 -sTCP:ESTABLISHED 2>/dev/null | grep -qE -- '->(127\.0\.0\.1|\[::1\]):6080'
}

close_screen_sharing_if_idle() {
    local ss_pids pid other_conns
    ss_pids="$(/usr/bin/pgrep -x "Screen Sharing" 2>/dev/null || true)"
    if [ -z "${ss_pids}" ]; then
        return 0
    fi
    for pid in ${ss_pids}; do
        other_conns="$(/usr/sbin/lsof -nP -a -p "${pid}" -iTCP -sTCP:ESTABLISHED 2>/dev/null | grep -vE ':(5901)([[:space:]]|$)' | grep -v '^COMMAND' || true)"
        if [ -n "${other_conns}" ]; then
            echo "Screen Sharing tiene otras conexiones activas; no se cierra la app."
            return 0
        fi
    done
    echo "Cerrando Compartir Pantalla..."
    /usr/bin/osascript -e 'tell application id "com.apple.ScreenSharing" to quit' >/dev/null 2>&1 || true
    sleep 2
    ss_pids="$(/usr/bin/pgrep -x "Screen Sharing" 2>/dev/null || true)"
    if [ -n "${ss_pids}" ]; then
        kill -TERM ${ss_pids} >/dev/null 2>&1 || true
    fi
}

connected=0
for i in $(seq 1 120); do
    if ! is_container_running; then
        echo "Contenedor vivado-gui detenido antes de conectar."
        close_screen_sharing_if_idle
        notify "Vivado 2025.2 cerrado"
        exit 0
    fi
    if has_gui_client; then
        echo "Cliente VNC conectado; vigilando sesión..."
        connected=1
        break
    fi
    if [ "${i}" -ge 5 ] && ! /usr/bin/pgrep -x "Screen Sharing" >/dev/null 2>&1 && ! has_gui_client; then
        echo "Compartir Pantalla cerrada antes de conectar; deteniendo vivado-gui..."
        "${CONTAINER_BIN}" stop vivado-gui >/dev/null 2>&1 || true
        notify "Vivado 2025.2 detenido"
        exit 0
    fi
    sleep 1
done

if [ "${connected}" -ne 1 ]; then
    echo "Tiempo de espera de conexión inicial agotado; deteniendo watcher."
    exit 0
fi

while true; do
    if ! is_container_running; then
        echo "Vivado cerrado; cerrando Compartir Pantalla..."
        close_screen_sharing_if_idle
        notify "Vivado 2025.2 cerrado"
        exit 0
    fi
    if ! has_gui_client; then
        sleep 4
        if ! has_gui_client; then
            echo "Compartir Pantalla desconectada; deteniendo contenedor vivado-gui..."
            if is_container_running; then
                notify "Cerrando Vivado 2025.2..."
                "${CONTAINER_BIN}" stop vivado-gui >/dev/null 2>&1 || true
            fi
            close_screen_sharing_if_idle
            exit 0
        fi
    fi
    sleep 2
done
EOF

chmod +x "${MACOS_DIR}/vivado-launcher" "${MACOS_DIR}/vivado-watcher"

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [ -x "${LSREGISTER}" ]; then
    "${LSREGISTER}" -f "${APP_PATH}" || true
fi

echo "App instalada correctamente en ${APP_PATH}"
