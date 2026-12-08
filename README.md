# AMD Vivado 2025.2 on Apple Silicon (Apple Containers + Rosetta 2)

Run **AMD Vivado 2025.2** (both **GUI** and **CLI/Tcl**) on Apple Silicon Macs (`arm64`) using **[Apple Containers (`apple/container`)](https://github.com/apple/container)** and **Rosetta 2** `x86_64` binary translation, with a native `/Applications/Vivado 2025.2.app` macOS launcher.

---

## Features

- **Native Apple Containers micro-VM + Rosetta 2:** Each container runs inside an isolated lightweight Linux VM (`Virtualization.framework`) executing `linux/amd64` binaries at near-native speed without Docker Desktop.
- **Persistent Sparse Storage (`vivado-tools`):** Vivado is installed into a 150 GiB sparse named volume (`/tools/Xilinx`) that only consumes disk space as data is written, keeping the container image small (~784 MB).
- **Persistent User Preferences & Modern UI:** Symlinks `~/.Xilinx`, `~/.java`, and `~/.gitconfig` into `/tools/Xilinx/user-config/` so Vivado's **new 2025.2 Look & Feel** (`new_lnf.ini`), themes, display scaling, recent projects, and settings survive ephemeral `--rm` container runs.
- **Vivado Store Fix Built-in:** Configures Git with `HTTP/1.1`, an enlarged `postBuffer`, and disabled low-speed timeouts so `XilinxBoardStore` (>160 MB) refreshes reliably from GitHub.
- **Dual GUI Access:** Connects via macOS **Screen Sharing** (`vnc://127.0.0.1:5901`) or browser **noVNC** (`http://127.0.0.1:6080/vnc.html`), defaulting to `2000x1300` at `144 DPI`.
- **Native macOS App Launcher (`/Applications/Vivado 2025.2.app`):** Double-click to boot Apple Containers, mount `~/Documents/Dev`, wait for VNC, and open Screen Sharing—with **bidirectional auto-close sync**:
  - Exiting Vivado (`File -> Exit`) stops the container to reclaim ~10 GB RAM and closes Screen Sharing (if no other VNC sessions are active).
  - Closing Screen Sharing stops the `vivado-gui` container after a ~4-second grace period.

---

## Requirements

- **Mac:** Apple Silicon (`M1` / `M2` / `M3` / `M4` or newer)
- **OS:** macOS 26 (Tahoe) or newer
- **Tools:**
  - [Apple `container` CLI](https://github.com/apple/container/releases) (`brew install container` or `.pkg` installer)
  - Rosetta 2 (`softwareupdate --install-rosetta`)
  - *(Optional, for flashing physical FPGAs)* `openFPGALoader` (`brew install openfpgaloader`)
- **Resources:**
  - **RAM:** 16 GB+ recommended on the host (defaults to 10 GB / 6 CPUs for the Vivado container)
  - **Disk:** 60–120 GB free depending on selected FPGA device families
- **Installer:** AMD **Linux Self-Extracting Web Installer** (`FPGAs_AdaptiveSoCs_Unified_*.bin`) downloaded from AMD's website

---

## Quick Start

### 1. Clone the repository and stage the AMD installer

```bash
git clone https://github.com/jhg45-ua/vivado-apple-container.git
cd vivado-apple-container
mkdir -p installer
# Copy your downloaded AMD Linux .bin installer into installer/
cp ~/Downloads/FPGAs_AdaptiveSoCs_Unified_*_Lin64.bin installer/
chmod +x installer/*.bin
```

### 2. Build the container image and create the persistent volume

```bash
./vivado-build.sh
```

This starts the `container` service and BuildKit builder (if needed), builds `vivado-2025.2:latest` (`linux/amd64` based on Ubuntu 22.04 with `libtinfo5`, `libncurses5`, X11/OpenGL, TigerVNC, Openbox, and noVNC), and creates the `vivado-tools` sparse volume (150 GiB max).

### 3. Install Vivado 2025.2

**Option A — Graphical Installer (recommended):**

```bash
./vivado-install.sh
```

Open either of the following on your Mac (default VNC password: `vivado`):
- **macOS Screen Sharing:** `vnc://127.0.0.1:5901`
- **Browser (noVNC):** http://127.0.0.1:6080/vnc.html

In the AMD installer wizard:
1. Sign in with your AMD account.
2. Select **Vivado** -> **Vivado ML Standard** (free, no license file needed) and pick only the FPGA families you need.
3. Keep the destination path as `/tools/Xilinx`.

**Option B — Headless Batch Installer:**

```bash
./vivado-install.sh cli
# Inside the container:
./xsetup -b AuthTokenGen
./xsetup -b ConfigGen
./xsetup --agree XilinxEULA,3rdPartyEULA --batch Install -c ~/.Xilinx/install_config.txt
```

### 4. Install the native macOS `.app` launcher (optional)

```bash
./install-macos-app.sh
```

This creates `/Applications/Vivado 2025.2.app` (using the official Vivado icon extracted from `/tools/Xilinx` when available) so you can launch Vivado from Spotlight, Launchpad, or `/Applications`.

---

## Daily Usage

### macOS App Launcher

Double-click **`/Applications/Vivado 2025.2.app`**.

- On first connect, enter VNC password `vivado` and check **"Remember password in my keychain"** so future launches open straight into Vivado.
- Your `~/Documents/Dev` directory is mounted at `/workspace`.
- **Save your project before closing Screen Sharing**: closing Screen Sharing automatically shuts down the `vivado-gui` container after ~4 seconds to free RAM.

### Terminal GUI Launcher

```bash
# Mounts ~/Documents/Dev by default
./vivado-gui.sh

# Or specify a custom project directory
./vivado-gui.sh ~/path/to/projects
```

Connect via `vnc://127.0.0.1:5901` or http://127.0.0.1:6080/vnc.html (password `vivado`).

### CLI / Tcl Batch Mode

```bash
# Interactive shell with vivado in PATH (mounts ~/Documents/Dev at /workspace)
./vivado-cli.sh

# Specify a custom project directory
./vivado-cli.sh --project ~/Documents/Dev/my_fpga

# Run Vivado in Tcl batch mode
./vivado-cli.sh --project ~/Documents/Dev/my_fpga vivado -mode batch -source build.tcl
```

---

## Configuration (Environment Variables)

| Variable | Default | Description |
| :--- | :--- | :--- |
| `VIVADO_CPUS` | `6` | CPU cores allocated to the container |
| `VIVADO_MEM` | `10G` | RAM allocated to the container |
| `VIVADO_PROJECT_DIR` | `$HOME/Documents/Dev` | Host directory mounted at `/workspace` (`install-macos-app.sh`) |
| `VNC_GEOMETRY` | `2000x1300` | Virtual X11 display resolution |
| `VNC_DPI` | `144` | X11/Xft DPI scaling (1.5x at 144 DPI) |
| `VNC_PASSWORD` | `vivado` | VNC authentication password |
| `AUTO_LAUNCH_VIVADO` | `1` | Launch `vivado` automatically when entering `gui` mode (`0` for desktop only) |
| `EXIT_WITH_VIVADO` | `0` (`1` in `.app`) | Automatically stop container when `vivado` exits |

Example override from terminal:

```bash
VIVADO_CPUS=8 VIVADO_MEM=12G VNC_GEOMETRY=1710x1112 ./vivado-gui.sh
```

---

## Programming FPGAs from macOS (`openFPGALoader`)

Apple's `Virtualization.framework` does not forward USB JTAG cables into containers. Generate your `.bit` bitstream inside `/workspace` (which is shared directly with your Mac) and flash the board natively on macOS:

```bash
openFPGALoader -b <board_name> ~/Documents/Dev/<project>/<bitstream>.bit
```

---

## Repository Structure

```text
vivado-apple-container/
├── Dockerfile               # Ubuntu 22.04 amd64 image with Vivado deps, TigerVNC, Openbox & noVNC
├── entrypoint.sh            # Container entrypoint (gui, install-gui, install-cli, cli) + persistent symlinks
├── vivado-build.sh          # Builds image & creates 150G sparse volume 'vivado-tools'
├── vivado-install.sh        # Runs the AMD .bin installer in GUI or CLI mode
├── vivado-gui.sh            # Launches Vivado GUI container from terminal
├── vivado-cli.sh            # Launches Vivado CLI / Tcl batch container
├── install-macos-app.sh     # Creates /Applications/Vivado 2025.2.app with bidirectional Screen Sharing sync
├── uninstall-macos-app.sh   # Removes /Applications/Vivado 2025.2.app (optional --purge-image / --purge-all)
├── LICENSE                  # MIT License
└── README.md
```

---

## Uninstalling

```bash
# Remove only /Applications/Vivado 2025.2.app (keeps image & vivado-tools volume)
./uninstall-macos-app.sh

# Also delete the vivado-2025.2:latest container image
./uninstall-macos-app.sh --purge-image

# Remove app, image, AND the vivado-tools persistent volume (wipes Vivado installation)
./uninstall-macos-app.sh --purge-all
```

---

## Troubleshooting

- **`VZErrorDomain Code=2: The storage device attachment is invalid`**: Apple Containers attaches named disk-image volumes (`vivado-tools`) exclusively to one running VM at a time. Stop `vivado-gui` before running `./vivado-cli.sh`, or exec inside the running container:
  ```bash
  container exec -it vivado-gui bash
  ```
- **Reclaim ~500 MB after installation:** Remove the extracted installer from the persistent volume:
  ```bash
  ./vivado-cli.sh rm -rf /tools/Xilinx/tmp/vivado-installer
  ```
- **Font / UI sizing inside Vivado:** Adjust fine-grained scaling under **Tools -> Settings -> Display** inside Vivado (saved persistently in `~/.Xilinx`).

---

## Disclaimer & License

AMD and Vivado are trademarks of Advanced Micro Devices, Inc. This repository contains only containerization and launcher scripts; you must obtain the AMD Vivado installer directly from AMD under their license terms.

Released under the [MIT License](LICENSE).
