FROM --platform=linux/amd64 ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8

RUN apt-get update && apt-get install -y --no-install-recommends \
    locales \
    libtinfo5 \
    libncurses5 \
    libncursesw5 \
    libstdc++6 \
    zlib1g \
    libglib2.0-0 \
    libgtk2.0-0 \
    libgtk-3-0 \
    libx11-6 \
    libxext6 \
    libxi6 \
    libxrender1 \
    libxtst6 \
    libxft2 \
    libxcursor1 \
    libxrandr2 \
    libxss1 \
    libsm6 \
    libice6 \
    libfreetype6 \
    fontconfig \
    fonts-dejavu-core \
    libnss3 \
    libgbm1 \
    libasound2 \
    libdbus-1-3 \
    libgl1 \
    libglu1-mesa \
    ocl-icd-libopencl1 \
    build-essential \
    git \
    curl \
    ca-certificates \
    unzip \
    xz-utils \
    python3 \
    rlwrap \
    graphviz \
    sudo \
    procps \
    iproute2 \
    net-tools \
    tigervnc-standalone-server \
    tigervnc-common \
    openbox \
    tint2 \
    xterm \
    novnc \
    websockify \
    dbus-x11 \
    x11-xserver-utils \
    && locale-gen en_US.UTF-8 \
    && update-locale LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -m -u 1000 -s /bin/bash vivado \
    && echo "vivado ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/vivado \
    && chmod 0440 /etc/sudoers.d/vivado \
    && mkdir -p /tools/Xilinx /workspace \
    && chown -R vivado:vivado /tools/Xilinx /workspace

RUN cat <<'EOF' > /etc/profile.d/vivado.sh
if [ -f /tools/Xilinx/2025.2/Vivado/settings64.sh ]; then
    # shellcheck disable=SC1091
    source /tools/Xilinx/2025.2/Vivado/settings64.sh
elif [ -f /tools/Xilinx/Vivado/2025.2/settings64.sh ]; then
    # shellcheck disable=SC1091
    source /tools/Xilinx/Vivado/2025.2/settings64.sh
fi
EOF
RUN chmod 0644 /etc/profile.d/vivado.sh \
    && echo 'source /etc/profile.d/vivado.sh' >> /home/vivado/.bashrc

RUN apt-get update && apt-get install -y --no-install-recommends tigervnc-tools \
    && rm -rf /var/lib/apt/lists/*

RUN mkdir -p /home/vivado/.vnc \
    && PASSWD_BIN="$(command -v vncpasswd || command -v tigervncpasswd)" \
    && printf 'vivado\n' | "${PASSWD_BIN}" -f > /home/vivado/.vnc/passwd \
    && chmod 600 /home/vivado/.vnc/passwd \
    && cat <<'EOF' > /home/vivado/.vnc/xstartup
#!/bin/sh
unset SESSION_MANAGER
unset DBUS_SESSION_BUS_ADDRESS
exec dbus-launch --exit-with-session openbox-session
EOF
RUN chmod +x /home/vivado/.vnc/xstartup \
    && chown -R vivado:vivado /home/vivado/.vnc

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

ENV _JAVA_AWT_WM_NONREPARENTING=1 \
    LIBGL_ALWAYS_SOFTWARE=1 \
    TMPDIR=/tools/Xilinx/tmp

EXPOSE 5901 6080

USER vivado
WORKDIR /workspace

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["cli"]
