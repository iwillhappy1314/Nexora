# Nexora - OpenWrt Traffic Monitoring & Management System

[![OpenWrt](https://img.shields.io/badge/OpenWrt-19.07%20%7C%2021.02%20%7C%2022.03%20%7C%2023.05%20%7C%2024.10-blue.svg)](https://openwrt.org)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

Nexora is a lightweight, high-performance bandwidth monitoring and QoS traffic management application for OpenWrt routers. It integrates into the LuCI web interface to provide real-time traffic statistics, per-device accounting, and network rate limiting.

---

## Features

- **Real-Time Bandwidth Monitor** — High-precision traffic monitoring with live graphs
- **Per-Device Accounting** — Tracks download/upload usage per MAC/IP address
- **Quality of Service (QoS)** — Granular rate limiting and throttling per connected device
- **Historical Traffic Records** — Persistent daily and monthly usage storage
- **Dual Package Support** — Native `.apk` for OpenWrt 24.10+ and `.ipk` for OpenWrt 19.07–23.05
- **Self-Healing Extraction** — Automatic fallback extraction if the package manager encounters issues

---

## How to Connect to Router via SSH

Before running installation commands, you need to connect to your OpenWrt router terminal via SSH.

### 1. Windows (PowerShell / Command Prompt) or macOS / Linux (Terminal)

Open your terminal or PowerShell and run:

```bash
ssh root@192.168.1.1
```
*(Replace `192.168.1.1` with your router's IP address if different)*

- **First-time connection notice:** Type `yes` and press Enter when asked to trust the host key.
- **Password:** Enter your router root password when prompted. (Note: If no password has been set on OpenWrt yet, simply press Enter).

---

### 2. Using PuTTY on Windows (GUI Method)

1. Download and open [PuTTY](https://www.putty.org/).
2. In **Host Name (or IP address)**, enter: `192.168.1.1`.
3. Ensure **Port** is set to `22` and Connection Type is `SSH`.
4. Click **Open**.
5. When the terminal opens, type `root` for **login as**, then press Enter.

---

## Installation

There are two ways to install Nexora depending on whether your router has internet access.

### Option 1 — Online Installation (Router has internet access)

Connect to your router via SSH and run one of the following commands:

**Using wget (available by default on OpenWrt):**
```bash
wget -qO- https://raw.githubusercontent.com/jahidulislamzim/Nexora/main/install.sh | sh
```

**Using curl:**
```bash
curl -sSL https://raw.githubusercontent.com/jahidulislamzim/Nexora/main/install.sh | sh
```

The script will detect your package manager, download the correct package, install it, and restart all required services automatically.

---

### Option 2 — Offline Installation (Deploy from your PC)

Use this method when your router has no internet access or you want to deploy a specific local package file.

**Prerequisites:**
- Download the Nexora release folder to your PC
- The `.apk` or `.ipk` package file must be inside the `packages/` subfolder
- Your PC must be on the same network as your router
- SSH must be enabled on the router

#### On Linux, macOS, or Git Bash (Windows)

Open a terminal, navigate to the Nexora folder, and run:

```bash
# Prompts for router IP interactively
./install.sh

# Or specify the router IP directly
./install.sh 192.168.1.1
```

#### On Windows (PowerShell or CMD)

**Easiest method — double-click:**

Double-click `install.bat` in File Explorer. Enter your router IP when prompted.

**From PowerShell:**

```powershell
# Prompts for router IP interactively
.\install.ps1

# Or specify the router IP directly
.\install.ps1 192.168.1.1
```

Both methods automatically detect the correct package type (`.apk` or `.ipk`), upload it to the router using SCP, install it, and restart all services.

---

### Manual Installation (Windows — Advanced)

If you prefer to run the commands manually instead of using the installer scripts:

> **Note on SCP:** OpenWrt uses the Dropbear SSH server, which does not include an SFTP server by default. You must use the `-O` flag with `scp` to force legacy SCP mode. Without it, you will get a `sftp-server: not found` error.

**For OpenWrt 24.10+ (APK package manager):**

```cmd
scp -O packages\luci-app-nexora-1.1.1-r1.apk root@192.168.1.1:/tmp/nexora.apk
ssh root@192.168.1.1 "apk add --allow-untrusted --force-overwrite /tmp/nexora.apk && /etc/init.d/rpcd restart && /etc/init.d/nexora restart"
```

**For OpenWrt 19.07 – 23.05 (OPKG package manager):**

```cmd
scp -O packages\luci-app-nexora_1.1.1-1_all.ipk root@192.168.1.1:/tmp/nexora.ipk
ssh root@192.168.1.1 "opkg install --force-depends --force-reinstall --force-overwrite /tmp/nexora.ipk && /etc/init.d/rpcd restart && /etc/init.d/nexora restart"
```

---

### Troubleshooting — If SCP Fails

If `scp` fails with `sftp-server: not found`, try one of these alternatives:

**Alternative A — GUI file transfer (WinSCP or FileZilla)**

1. Install [WinSCP](https://winscp.net) (Windows) or [FileZilla](https://filezilla-project.org) (any OS).
2. Create a new connection with these settings:
   - Protocol: `SCP` (not SFTP)
   - Host: `192.168.1.1`
   - Username: `root`
   - Password: your router password
3. Connect and drag the `.apk` or `.ipk` file into the `/tmp/` directory on the router.

**Alternative B — Transfer via Python HTTP server**

1. Start a temporary web server on your PC from the Nexora folder:
   ```powershell
   python -m http.server 8000
   ```
2. SSH into the router and download the package directly:
   ```bash
   ssh root@192.168.1.1
   # Replace YOUR_PC_IP with your computer's local IP address (e.g. 192.168.1.5)
   wget -O /tmp/nexora.apk http://YOUR_PC_IP:8000/packages/luci-app-nexora-1.1.1-r1.apk
   ```

**Alternative C — Install SFTP support on the router**

If your router has internet access and you want standard `scp` to work permanently:
```bash
ssh root@192.168.1.1
opkg update
opkg install openssh-sftp-server
```

---

## Uninstallation

### Online (Router has internet access)

SSH into your router and run:

```bash
wget -qO- https://raw.githubusercontent.com/jahidulislamzim/Nexora/main/uninstall.sh | sh
```

Or with curl:
```bash
curl -sSL https://raw.githubusercontent.com/jahidulislamzim/Nexora/main/uninstall.sh | sh
```

### From PC via SSH

**Linux, macOS, or Git Bash:**
```bash
./uninstall.sh 192.168.1.1
```

**Windows — double-click:**

Double-click `uninstall.bat` in File Explorer.

**Windows — PowerShell:**
```powershell
# Prompts for router IP interactively
.\uninstall.ps1

# Or specify the router IP directly
.\uninstall.ps1 192.168.1.1
```

---

## Accessing the Dashboard

Once installed, open your browser and navigate to:

```
http://192.168.1.1/cgi-bin/luci/admin/network/nexora
```

Replace `192.168.1.1` with your router's actual IP address if it is different.

You can also access it through the LuCI menu:

```
LuCI Web Interface  >  Network  >  Nexora
```

---

## License

This project is licensed under the MIT License.

---

<div align="center">
<a href="mailto:jahidulislamzim845@gmail.com"><img src='https://img.shields.io/badge/Gmail-D14836?style=for-the-badge&logo=gmail&logoColor=white' alt='jahidul islam zim' /></a> <a href="tel:+8801780115943"><img src='https://img.shields.io/badge/WhatsApp-25D366?style=for-the-badge&logo=whatsapp&logoColor=white' alt='jahidul islam zim' /></a> <a href="https://jahidulislamzim.netlify.app" target="_blank"><img src='https://img.shields.io/badge/website-000000?style=for-the-badge&logo=About.me&logoColor=white' alt='jahidul islam zim' /></a> <a href="https://www.facebook.com/jahidulislamzim43" target="_blank"><img src='https://img.shields.io/badge/Facebook-1877F2?style=for-the-badge&logo=facebook&logoColor=white' alt='jahidul islam zim' /></a> <a href="https://www.linkedin.com/in/jahidulislamzim/" target="_blank"><img src='https://img.shields.io/badge/LinkedIn-0077B5?style=for-the-badge&logo=linkedin&logoColor=white' alt='jahidul islam zim' /></a> <a href="https://github.com/jahidulislamzim" target="_blank"><img src='https://img.shields.io/badge/GitHub-100000?style=for-the-badge&logo=github&logoColor=white' alt='jahidul islam zim' /></a>
</div>
