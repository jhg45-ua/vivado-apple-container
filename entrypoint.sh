#!/usr/bin/env bash
set -euo pipefail

# Ensure persistent /tools/Xilinx mountpoint, tmp, and user config directories are writable without recursive chown
sudo mkdir -p /tools/Xilinx/tmp /tools/Xilinx/user-config/.Xilinx /tools/Xilinx/user-config/.java
sudo chown vivado:vivado /tools/Xilinx /tools/Xilinx/tmp /tools/Xilinx/user-config /tools/Xilinx/user-config/.Xilinx /tools/Xilinx/user-config/.java

for cfg_dir in .Xilinx .java; do
    if [ ! -L "${HOME}/${cfg_dir}" ]; then
        rm -rf "${HOME}/${cfg_dir}"
        ln -s "/tools/Xilinx/user-config/${cfg_dir}" "${HOME}/${cfg_dir}"
    fi
done

LNF_INI="/tools/Xilinx/user-config/.Xilinx/Vivado/2025.2/new_lnf.ini"
if [ ! -f "${LNF_INI}" ]; then
    mkdir -p "$(dirname "${LNF_INI}")"
    printf '#new_lnf.ini\nUPGRADE_LOOK_AND_FEEL=true\nUPGRADE_LOOK_AND_FEEL_DEFAULT_THEME=light\n' > "${LNF_INI}"
fi

GIT_CFG="/tools/Xilinx/user-config/.gitconfig"
if [ ! -f "${GIT_CFG}" ]; then
    cat <<'EOF' > "${GIT_CFG}"
[http]
	version = HTTP/1.1
	postBuffer = 524288000
	lowSpeedLimit = 0
	lowSpeedTime = 999999
[pack]
	threads = 2
EOF
fi
if [ ! -L "${HOME}/.gitconfig" ]; then
    rm -f "${HOME}/.gitconfig"
    ln -s "${GIT_CFG}" "${HOME}/.gitconfig"
fi

export TMPDIR=/tools/Xilinx/tmp
export _JAVA_OPTIONS="${_JAVA_OPTIONS:-} -Djava.io.tmpdir=/tools/Xilinx/tmp"
export _JAVA_AWT_WM_NONREPARENTING=1
export LIBGL_ALWAYS_SOFTWARE=1

if [ -f /etc/profile.d/vivado.sh ]; then
    # shellcheck disable=SC1091
    source /etc/profile.d/vivado.sh
fi

INSTALLER_BIN="$(find /installer -maxdepth 1 -type f -name '*.bin' 2>/dev/null | head -n 1 || true)"
INSTALLER_DIR="/tools/Xilinx/tmp/vivado-installer"

extract_installer() {
    if [ -x "${INSTALLER_DIR}/xsetup" ]; then
        echo "Instalador ya extraído en ${INSTALLER_DIR}."
        return 0
    fi
    if [ -z "${INSTALLER_BIN}" ] || [ ! -f "${INSTALLER_BIN}" ]; then
        echo "ERROR: No se encuentra ningún instalador .bin en /installer" >&2
        exit 1
    fi
    echo "Extrayendo instalador de AMD Vivado 2025.2 en ${INSTALLER_DIR}..."
    "${INSTALLER_BIN}" --keep --noexec --target "${INSTALLER_DIR}"
}

PIDS=()
cleanup() {
    for pid in "${PIDS[@]:-}"; do
        if kill -0 "$pid" 2>/dev/null; then
            kill "$pid" 2>/dev/null || true
        fi
    done
    wait 2>/dev/null || true
}
trap cleanup EXIT SIGTERM SIGINT

start_vnc() {
    local vnc_pass="${VNC_PASSWORD:-vivado}"
    local vnc_geom="${VNC_GEOMETRY:-2000x1300}"
    local vnc_dpi="${VNC_DPI:-144}"
    local passwd_bin

    passwd_bin="$(command -v tigervncpasswd || command -v vncpasswd)"
    mkdir -p "${HOME}/.vnc"
    printf '%s\n' "${vnc_pass}" | "${passwd_bin}" -f > "${HOME}/.vnc/passwd"
    chmod 600 "${HOME}/.vnc/passwd"

    sudo mkdir -p /tmp/.X11-unix
    sudo chmod 1777 /tmp/.X11-unix
    rm -f /tmp/.X1-lock /tmp/.X11-unix/X1

    Xtigervnc :1 \
        -rfbport 5901 \
        -localhost no \
        -SecurityTypes VncAuth \
        -rfbauth "${HOME}/.vnc/passwd" \
        -geometry "${vnc_geom}" \
        -dpi "${vnc_dpi}" \
        -depth 24 \
        -AlwaysShared &
    PIDS+=("$!")

    export DISPLAY=:1
    for _ in $(seq 1 30); do
        if xrandr --display :1 >/dev/null 2>&1; then
            break
        fi
        sleep 0.3
    done

    if command -v xrdb >/dev/null 2>&1; then
        printf 'Xft.dpi: %s\n' "${vnc_dpi}" | xrdb -merge
    fi

    dbus-launch --exit-with-session openbox-session &
    PIDS+=("$!")
    tint2 &
    PIDS+=("$!")
    xterm -fa "DejaVu Sans Mono" -fs 11 -e bash &
    PIDS+=("$!")

    websockify --web=/usr/share/novnc 6080 localhost:5901 &
    PIDS+=("$!")

    echo "============================================================"
    echo "GUI lista para conectar:"
    echo "  Navegador (noVNC):        http://127.0.0.1:6080/vnc.html"
    echo "  macOS Compartir Pantalla: vnc://127.0.0.1:5901"
    echo "  Contraseña VNC:           ${vnc_pass}"
    echo "============================================================"
}

MODE="${1:-cli}"

case "${MODE}" in
    gui)
        start_vnc
        if command -v vivado >/dev/null 2>&1; then
            if [ "${AUTO_LAUNCH_VIVADO:-1}" = "1" ]; then
                echo "Lanzando Vivado GUI en DISPLAY=:1..."
                (cd /workspace && vivado) &
                VIVADO_PID="$!"
                PIDS+=("${VIVADO_PID}")
                if [ "${EXIT_WITH_VIVADO:-0}" = "1" ]; then
                    wait "${VIVADO_PID}" || true
                    echo "Vivado cerrado. Deteniendo contenedor..."
                    exit 0
                fi
            fi
        else
            echo "AVISO: Vivado no está instalado todavía en /tools/Xilinx."
            echo "Usa ./vivado-install.sh para instalarlo o abre una terminal en el escritorio VNC."
        fi
        wait "${PIDS[0]}"
        ;;
    install-gui)
        extract_installer
        start_vnc
        echo "Lanzando xsetup en DISPLAY=:1..."
        (cd "${INSTALLER_DIR}" && "${INSTALLER_DIR}/xsetup") &
        PIDS+=("$!")
        wait "${PIDS[0]}"
        ;;
    install-cli)
        extract_installer
        cat <<'EOF'
============================================================
Instalación de AMD Vivado 2025.2 por CLI (modo batch)
============================================================
Ejecuta estos 3 pasos en orden dentro de este directorio:

1) Generar token de autenticación de tu cuenta AMD:
   ./xsetup -b AuthTokenGen

2) Generar el archivo de configuración (selecciona Vivado Standard/Enterprise):
   ./xsetup -b ConfigGen
   (Después puedes editar ~/.Xilinx/install_config.txt si quieres ajustar
    Destination=/tools/Xilinx o los dispositivos FPGA.)

3) Lanzar la instalación desatendida:
   ./xsetup --agree XilinxEULA,3rdPartyEULA --batch Install -c ~/.Xilinx/install_config.txt
============================================================
EOF
        cd "${INSTALLER_DIR}"
        exec bash
        ;;
    cli)
        shift
        if [ "$#" -eq 0 ]; then
            exec bash
        else
            exec "$@"
        fi
        ;;
    *)
        exec "$@"
        ;;
esac
