#!/bin/sh
# ==============================================================================
# Nexora LuCI Application - Universal Installer (Linux, macOS, OpenWrt Router)
# Runs locally on PC (via SSH) OR directly on OpenWrt router
# Supports Offline package streaming AND Online GitHub deployment
# ==============================================================================

set -e

GITHUB_USER="jahidulislamzim"
GITHUB_REPO="Nexora"
BRANCH="main"
IPK_VER="1.1.1-1"
APK_VER="1.1.1-r1"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

SSH_OPTS="-o ConnectTimeout=8 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"

SCRIPT_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd || echo "")"

IPK_FILE=""
[ -f "$SCRIPT_DIR/packages/luci-app-nexora_${IPK_VER}_all.ipk" ] && IPK_FILE="$SCRIPT_DIR/packages/luci-app-nexora_${IPK_VER}_all.ipk"
[ -z "$IPK_FILE" ] && [ -f "$SCRIPT_DIR/luci-app-nexora_${IPK_VER}_all.ipk" ] && IPK_FILE="$SCRIPT_DIR/luci-app-nexora_${IPK_VER}_all.ipk"
if [ -z "$IPK_FILE" ]; then
    IPK_FILE="$(find "$SCRIPT_DIR" -maxdepth 2 -type f -name "*.ipk" 2>/dev/null | head -n 1 || echo "")"
fi

APK_FILE=""
[ -f "$SCRIPT_DIR/packages/luci-app-nexora-${APK_VER}.apk" ] && APK_FILE="$SCRIPT_DIR/packages/luci-app-nexora-${APK_VER}.apk"
[ -z "$APK_FILE" ] && [ -f "$SCRIPT_DIR/luci-app-nexora-${APK_VER}.apk" ] && APK_FILE="$SCRIPT_DIR/luci-app-nexora-${APK_VER}.apk"
if [ -z "$APK_FILE" ]; then
    APK_FILE="$(find "$SCRIPT_DIR" -maxdepth 2 -type f -name "*.apk" 2>/dev/null | head -n 1 || echo "")"
fi

# Check if running directly on OpenWrt Router
IS_ROUTER=0
if [ -f /etc/openwrt_release ] || ( [ -f /etc/os-release ] && grep -qi "openwrt" /etc/os-release 2>/dev/null ); then
    IS_ROUTER=1
fi

printf "%b\n" "${CYAN}==========================================================${NC}"
printf "%b\n" "${CYAN}        Nexora OpenWrt Router Deployer (sh/ash)           ${NC}"
printf "%b\n" "${CYAN}==========================================================${NC}"

# Helper downloader
dl_file() {
    URL="$1"
    OUT="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -k -s -L -o "$OUT" "$URL" 2>/dev/null && [ -s "$OUT" ] && return 0
    fi
    if command -v uclient-fetch >/dev/null 2>&1; then
        uclient-fetch --no-check-certificate -q -O "$OUT" "$URL" 2>/dev/null && [ -s "$OUT" ] && return 0
    fi
    wget --no-check-certificate -q -O "$OUT" "$URL" 2>/dev/null && [ -s "$OUT" ] && return 0
    return 1
}

# ==============================================================================
# DIRECT ON-ROUTER INSTALLATION MODE
# ==============================================================================
if [ "$IS_ROUTER" -eq 1 ]; then
    printf "\n%b\n" "${BLUE}[1/3] Direct Router Environment Detected.${NC}"
    printf "%b\n" "${BLUE}[2/3] Protecting existing traffic records & settings ...${NC}"

    [ -x /usr/libexec/nexora/stats-archiver.sh ] && /usr/libexec/nexora/stats-archiver.sh sync >/dev/null 2>&1 || true
    [ -f /etc/config/nexora ] && cp -f /etc/config/nexora /tmp/nexora.config.bak 2>/dev/null || true

    HIST_PATH=$(uci -q get nexora.global.storage_path || echo "/etc/nexora/history")
    rm -rf /tmp/nexora_history_backup
    mkdir -p /tmp/nexora_history_backup

    [ -d "$HIST_PATH" ] && cp -rf "$HIST_PATH"/* /tmp/nexora_history_backup/ 2>/dev/null || true
    [ -d /etc/nexora/history ] && cp -rf /etc/nexora/history/* /tmp/nexora_history_backup/ 2>/dev/null || true
    [ -d /tmp/nexora ] && cp -rf /tmp/nexora/*.json /tmp/nexora/*.dat /tmp/nexora_history_backup/ 2>/dev/null || true
    printf "%b\n" "${GREEN}[OK] Data backup complete.${NC}"

    printf "\n%b\n" "${BLUE}[3/3] Installing Nexora package ...${NC}"

    if command -v apk >/dev/null 2>&1; then
        printf "%b\n" " Using ${YELLOW}APK${NC} package manager ..."
        if [ -n "$APK_FILE" ] && [ -f "$APK_FILE" ]; then
            apk add --allow-untrusted --force-non-repository --force-overwrite "$APK_FILE" 2>/dev/null || apk add --allow-untrusted "$APK_FILE" 2>/dev/null || true
        else
            dl_file "https://github.com/${GITHUB_USER}/${GITHUB_REPO}/releases/latest/download/luci-app-nexora-${APK_VER}.apk" /tmp/nexora.apk || dl_file "https://raw.githubusercontent.com/${GITHUB_USER}/${GITHUB_REPO}/${BRANCH}/packages/luci-app-nexora-${APK_VER}.apk" /tmp/nexora.apk || true
            [ -s /tmp/nexora.apk ] && apk add --allow-untrusted --force-overwrite /tmp/nexora.apk 2>/dev/null || true
        fi
    else
        printf "%b\n" " Using ${YELLOW}OPKG${NC} package manager ..."
        if [ -n "$IPK_FILE" ] && [ -f "$IPK_FILE" ]; then
            opkg install --force-depends --force-reinstall --force-overwrite "$IPK_FILE" 2>/dev/null || opkg install "$IPK_FILE" 2>/dev/null || true
        else
            dl_file "https://github.com/${GITHUB_USER}/${GITHUB_REPO}/releases/latest/download/luci-app-nexora_${IPK_VER}_all.ipk" /tmp/nexora.ipk || dl_file "https://raw.githubusercontent.com/${GITHUB_USER}/${GITHUB_REPO}/${BRANCH}/packages/luci-app-nexora_${IPK_VER}_all.ipk" /tmp/nexora.ipk || true
            [ -s /tmp/nexora.ipk ] && (opkg update >/dev/null 2>&1 || true; opkg install --force-reinstall --force-overwrite /tmp/nexora.ipk 2>/dev/null || true)
        fi
    fi

    if [ ! -f /usr/libexec/nexora/netmon-daemon.sh ]; then
        for pkg in "$IPK_FILE" /tmp/nexora.ipk /tmp/luci-app-nexora*.ipk /tmp/*.ipk; do
            if [ -n "$pkg" ] && [ -s "$pkg" ]; then
                rm -rf /tmp/ipk_extract && mkdir -p /tmp/ipk_extract
                (tar -xzf "$pkg" -C /tmp/ipk_extract 2>/dev/null || tar -xf "$pkg" -C /tmp/ipk_extract 2>/dev/null || true)
                [ -f /tmp/ipk_extract/data.tar.gz ] && tar -xzf /tmp/ipk_extract/data.tar.gz -C / 2>/dev/null || true
                rm -rf /tmp/ipk_extract
            fi
        done
        for pkg in "$APK_FILE" /tmp/nexora.apk /tmp/luci-app-nexora*.apk /tmp/*.apk; do
            if [ -n "$pkg" ] && [ -s "$pkg" ]; then
                rm -rf /tmp/apk_extract && mkdir -p /tmp/apk_extract
                (tar -xzf "$pkg" -C /tmp/apk_extract 2>/dev/null || tar -xf "$pkg" -C /tmp/apk_extract 2>/dev/null || true)
                [ -f /tmp/apk_extract/data.tar.gz ] && tar -xzf /tmp/apk_extract/data.tar.gz -C / 2>/dev/null || true
                rm -rf /tmp/apk_extract
            fi
        done
    fi

    rm -f /tmp/nexora.ipk /tmp/nexora.apk 2>/dev/null || true

    [ -d /usr/libexec/nexora ] && chmod +x /usr/libexec/nexora/* 2>/dev/null || true
    [ -d /usr/libexec/rpcd ] && chmod +x /usr/libexec/rpcd/* 2>/dev/null || true
    [ -f /etc/init.d/nexora ] && chmod +x /etc/init.d/nexora 2>/dev/null || true
    rm -f /etc/cron.d/nexora 2>/dev/null || true

    if [ -f /etc/uci-defaults/80_luci-app-nexora ]; then
        sh /etc/uci-defaults/80_luci-app-nexora >/dev/null 2>&1 || true
        rm -f /etc/uci-defaults/80_luci-app-nexora
    fi

    if [ -f /tmp/nexora.config.bak ]; then
        cp -f /tmp/nexora.config.bak /etc/config/nexora
        rm -f /tmp/nexora.config.bak
    fi

    mkdir -p "$HIST_PATH" /tmp/nexora /tmp/nexora/ram_buffer
    if [ -d /tmp/nexora_history_backup ] && [ "$(ls -A /tmp/nexora_history_backup 2>/dev/null)" ]; then
        cp -rf /tmp/nexora_history_backup/* "$HIST_PATH"/ 2>/dev/null || true
        cp -rf /tmp/nexora_history_backup/* /tmp/nexora/ 2>/dev/null || true
        cp -rf /tmp/nexora_history_backup/* /tmp/nexora/ram_buffer/ 2>/dev/null || true
        rm -rf /tmp/nexora_history_backup
    fi

    touch /www/luci-static/resources/view/nexora/*.js 2>/dev/null || true
    rm -rf /tmp/luci-indexcache /tmp/luci-modulecache/
    /etc/init.d/rpcd restart >/dev/null 2>&1 || true
    [ -x /etc/init.d/uhttpd ] && /etc/init.d/uhttpd restart >/dev/null 2>&1 || true
    /etc/init.d/nexora enable >/dev/null 2>&1 || true
    /etc/init.d/nexora restart >/dev/null 2>&1 || true

    if [ -f /usr/libexec/nexora/netmon-daemon.sh ]; then
        printf "\n%b\n" "${CYAN}==========================================================${NC}"
        printf "%b\n" "${GREEN} SUCCESS: Nexora application installed successfully!     ${NC}"
        printf "%b\n" "${CYAN}==========================================================${NC}"
    else
        printf "\n%b\n" "${RED}Error: Installation failed! Core files missing.${NC}"
        exit 1
    fi
    exit 0
fi

# ==============================================================================
# REMOTE SSH DEPLOYMENT MODE (PC to Router)
# ==============================================================================
ROUTER_IP="$1"
if [ -z "$ROUTER_IP" ]; then
    printf "Enter Router IP address [default: 192.168.1.1]: "
    read INPUT_IP
    ROUTER_IP="${INPUT_IP:-192.168.1.1}"
fi

printf "\n%b\n" "${CYAN}==========================================================${NC}"
printf "%b\n" "${CYAN}   Connecting to Router ($ROUTER_IP) ...                  ${NC}"
printf "%b\n" "${CYAN}==========================================================${NC}"

# 1. Test SSH Connection
printf "\n%b\n" "${BLUE}[1/4] Testing SSH connection to root@$ROUTER_IP ...${NC}"
if ! ssh $SSH_OPTS "root@$ROUTER_IP" "echo connection_ok" >/dev/null 2>&1; then
    printf "%b\n" "${RED}Error: Could not connect to root@$ROUTER_IP via SSH.${NC}"
    exit 1
fi
printf "%b\n" "${GREEN}[OK] SSH connection successful.${NC}"

# 2. Protect data
printf "\n%b\n" "${BLUE}[2/4] Protecting existing traffic records & settings ...${NC}"
ssh $SSH_OPTS "root@$ROUTER_IP" "[ -x /usr/libexec/nexora/stats-archiver.sh ] && /usr/libexec/nexora/stats-archiver.sh sync >/dev/null 2>&1 || true; [ -f /etc/config/nexora ] && cp -f /etc/config/nexora /tmp/nexora.config.bak 2>/dev/null || true; HIST_PATH=\$(uci -q get nexora.global.storage_path || echo /etc/nexora/history); rm -rf /tmp/nexora_history_backup; mkdir -p /tmp/nexora_history_backup; [ -d \$HIST_PATH ] && cp -rf \$HIST_PATH/* /tmp/nexora_history_backup/ 2>/dev/null || true; [ -d /etc/nexora/history ] && cp -rf /etc/nexora/history/* /tmp/nexora_history_backup/ 2>/dev/null || true; [ -d /tmp/nexora ] && cp -rf /tmp/nexora/*.json /tmp/nexora/*.dat /tmp/nexora_history_backup/ 2>/dev/null || true" >/dev/null 2>&1 || true
printf "%b\n" "${GREEN}[OK] Traffic history data backed up.${NC}"

# 3. Upload or Download package
printf "\n%b\n" "${BLUE}[3/4] Deploying application package to router ...${NC}"
LOCAL_FOUND=0
if [ -n "$IPK_FILE" ] && [ -f "$IPK_FILE" ]; then
    printf "%s\n" " Uploading OPKG package ..."
    cat "$IPK_FILE" | ssh $SSH_OPTS "root@$ROUTER_IP" "cat > /tmp/luci-app-nexora_${IPK_VER}_all.ipk"
    LOCAL_FOUND=1
fi

if [ -n "$APK_FILE" ] && [ -f "$APK_FILE" ]; then
    printf "%s\n" " Uploading APK package ..."
    cat "$APK_FILE" | ssh $SSH_OPTS "root@$ROUTER_IP" "cat > /tmp/luci-app-nexora-${APK_VER}.apk"
    LOCAL_FOUND=1
fi

if [ "$LOCAL_FOUND" -eq 0 ]; then
    printf "%s\n" " Local package not found. Downloading latest build from GitHub directly on router ..."
    ssh $SSH_OPTS "root@$ROUTER_IP" "USER=\"$GITHUB_USER\" REPO=\"$GITHUB_REPO\" BRANCH=\"$BRANCH\" IPK_V=\"$IPK_VER\" APK_V=\"$APK_VER\" sh -s" << 'EOF' >/dev/null 2>&1 || true
        dl_file() {
            URL="$1"
            OUT="$2"
            if command -v curl >/dev/null 2>&1; then
                curl -k -s -L -o "$OUT" "$URL" 2>/dev/null && [ -s "$OUT" ] && return 0
            fi
            if command -v uclient-fetch >/dev/null 2>&1; then
                uclient-fetch --no-check-certificate -q -O "$OUT" "$URL" 2>/dev/null && [ -s "$OUT" ] && return 0
            fi
            wget --no-check-certificate -q -O "$OUT" "$URL" 2>/dev/null && [ -s "$OUT" ] && return 0
            return 1
        }
        REL_URL="https://github.com/${USER}/${REPO}/releases/latest/download"
        RAW_URL="https://raw.githubusercontent.com/${USER}/${REPO}/${BRANCH}"
        if command -v apk >/dev/null 2>&1; then
            dl_file "$REL_URL/luci-app-nexora-${APK_V}.apk" /tmp/nexora.apk || dl_file "$RAW_URL/packages/luci-app-nexora-${APK_V}.apk" /tmp/nexora.apk || true
        else
            dl_file "$REL_URL/luci-app-nexora_${IPK_V}_all.ipk" /tmp/nexora.ipk || dl_file "$RAW_URL/packages/luci-app-nexora_${IPK_V}_all.ipk" /tmp/nexora.ipk || true
        fi
EOF
fi
printf "%b\n" "${GREEN}[OK] Package payload deployed.${NC}"

# 4. Install & restart services
printf "\n%b\n" "${BLUE}[4/4] Installing application & configuring services ...${NC}"
ssh $SSH_OPTS "root@$ROUTER_IP" "if command -v apk >/dev/null 2>&1; then [ -f /tmp/nexora.apk ] && apk add --allow-untrusted --force-overwrite /tmp/nexora.apk 2>/dev/null || true; [ -f /tmp/luci-app-nexora-${APK_VER}.apk ] && apk add --allow-untrusted --force-non-repository --force-overwrite /tmp/luci-app-nexora-${APK_VER}.apk 2>/dev/null || true; else [ -f /tmp/nexora.ipk ] && opkg install --force-reinstall --force-overwrite --force-depends /tmp/nexora.ipk 2>/dev/null || true; [ -f /tmp/luci-app-nexora_${IPK_VER}_all.ipk ] && opkg install --force-depends --force-reinstall --force-overwrite /tmp/luci-app-nexora_${IPK_VER}_all.ipk 2>/dev/null || true; fi; if [ ! -f /usr/libexec/nexora/netmon-daemon.sh ]; then for pkg in /tmp/nexora.ipk /tmp/luci-app-nexora*.ipk /tmp/*.ipk; do if [ -s \$pkg ]; then rm -rf /tmp/ipk_extract && mkdir -p /tmp/ipk_extract && (tar -xzf \$pkg -C /tmp/ipk_extract 2>/dev/null || tar -xf \$pkg -C /tmp/ipk_extract 2>/dev/null || true); [ -f /tmp/ipk_extract/data.tar.gz ] && tar -xzf /tmp/ipk_extract/data.tar.gz -C / 2>/dev/null || true; rm -rf /tmp/ipk_extract; fi; done; for pkg in /tmp/nexora.apk /tmp/luci-app-nexora*.apk /tmp/*.apk; do if [ -s \$pkg ]; then rm -rf /tmp/apk_extract && mkdir -p /tmp/apk_extract && (tar -xzf \$pkg -C /tmp/apk_extract 2>/dev/null || tar -xf \$pkg -C /tmp/apk_extract 2>/dev/null || true); [ -f /tmp/apk_extract/data.tar.gz ] && tar -xzf /tmp/apk_extract/data.tar.gz -C / 2>/dev/null || true; rm -rf /tmp/apk_extract; fi; done; fi; rm -f /tmp/nexora.* /tmp/luci-app-nexora* 2>/dev/null || true; [ -d /usr/libexec/nexora ] && chmod +x /usr/libexec/nexora/*; [ -d /usr/libexec/rpcd ] && chmod +x /usr/libexec/rpcd/*; [ -f /etc/init.d/nexora ] && chmod +x /etc/init.d/nexora; rm -f /etc/cron.d/nexora 2>/dev/null || true; if [ -f /tmp/nexora.config.bak ]; then cp -f /tmp/nexora.config.bak /etc/config/nexora && rm -f /tmp/nexora.config.bak; fi; if [ -f /etc/uci-defaults/80_luci-app-nexora ]; then sh /etc/uci-defaults/80_luci-app-nexora >/dev/null 2>&1 || true; rm -f /etc/uci-defaults/80_luci-app-nexora; fi; HIST_PATH=\$(uci -q get nexora.global.storage_path || echo /etc/nexora/history); mkdir -p \$HIST_PATH /tmp/nexora /tmp/nexora/ram_buffer; if [ -d /tmp/nexora_history_backup ]; then cp -rf /tmp/nexora_history_backup/* \$HIST_PATH/ 2>/dev/null || true; cp -rf /tmp/nexora_history_backup/* /tmp/nexora/ 2>/dev/null || true; cp -rf /tmp/nexora_history_backup/* /tmp/nexora/ram_buffer/ 2>/dev/null || true; rm -rf /tmp/nexora_history_backup; fi; touch /www/luci-static/resources/view/nexora/*.js 2>/dev/null || true; rm -rf /tmp/luci-indexcache /tmp/luci-modulecache/; /etc/init.d/rpcd restart >/dev/null 2>&1 || true; [ -x /etc/init.d/uhttpd ] && /etc/init.d/uhttpd restart >/dev/null 2>&1 || true; /etc/init.d/nexora enable >/dev/null 2>&1 || true; /etc/init.d/nexora restart >/dev/null 2>&1 || true" >/dev/null 2>&1 || true

printf "\n%b\n" "${BLUE}Verifying installation ...${NC}"
FINAL_CHECK=$(ssh $SSH_OPTS "root@$ROUTER_IP" '[ -f /usr/libexec/nexora/netmon-daemon.sh ] && [ -f /usr/share/luci/menu.d/luci-app-nexora.json ] && echo "ok" || echo "failed"' 2>/dev/null | tr -d '\r\n')

if [ "$FINAL_CHECK" = "ok" ]; then
    printf "%b\n" "${CYAN}==========================================================${NC}"
    printf "%b\n" "${GREEN} SUCCESS: Nexora installation verified on router!        ${NC}"
    printf "%b\n" "${CYAN}==========================================================${NC}"
    printf "%b\n" " Router Dashboard: ${YELLOW}http://$ROUTER_IP/cgi-bin/luci/admin/network/nexora${NC}"
    printf "%b\n" "${CYAN}==========================================================${NC}"
else
    printf "%b\n" "${RED}Error: Installation failed! Core files were not installed properly.${NC}"
    exit 1
fi
