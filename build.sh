#!/bin/bash
# ==============================================================================
# Nexora LuCI Application - OpenWrt Package Build Automation
# Builds both legacy OPKG (.ipk) and modern OpenWrt 24.10+ APK (.apk) packages
# ==============================================================================

set -e

# ANSI Color codes
GREEN='\033[0;32m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
RED='\033[0;31m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$SCRIPT_DIR/luci-app-nexora/root"

IPK_VER="1.1.1-1"
APK_VER="1.1.1-r1"

mkdir -p "$SCRIPT_DIR/packages"
IPK_FILE="$SCRIPT_DIR/packages/luci-app-nexora_${IPK_VER}_all.ipk"
APK_FILE="$SCRIPT_DIR/packages/luci-app-nexora-${APK_VER}.apk"

echo -e "${CYAN}==========================================================${NC}"
echo -e "${CYAN}      Building Nexora OpenWrt Packages (.ipk & .apk)      ${NC}"
echo -e "${CYAN}==========================================================${NC}"

# Check required build tools
for tool in tar gzip mktemp; do
    if ! command -v $tool >/dev/null 2>&1; then
        echo -e "${RED}Error: Required tool '$tool' is not installed.${NC}"
        exit 1
    fi
done

# Verify root directory exists
if [ ! -d "$ROOT_DIR" ]; then
    echo -e "${RED}Error: Source root directory not found at '$ROOT_DIR'${NC}"
    exit 1
fi

# 0. Enforce executable file permissions on source tree
echo -e "\n${BLUE}[0/2] Setting executable permissions on script binaries ...${NC}"
[ -d "$ROOT_DIR/usr/libexec/nexora" ] && chmod +x "$ROOT_DIR/usr/libexec/nexora/"* 2>/dev/null || true
[ -d "$ROOT_DIR/usr/libexec/rpcd" ] && chmod +x "$ROOT_DIR/usr/libexec/rpcd/"* 2>/dev/null || true
[ -f "$ROOT_DIR/etc/init.d/nexora" ] && chmod +x "$ROOT_DIR/etc/init.d/nexora" 2>/dev/null || true
[ -f "$ROOT_DIR/etc/uci-defaults/80_luci-app-nexora" ] && chmod +x "$ROOT_DIR/etc/uci-defaults/80_luci-app-nexora" 2>/dev/null || true
echo -e "${GREEN}[OK] File permissions configured.${NC}"

# 1. Build IPK Package (.ipk for OpenWrt opkg)
echo -e "\n${BLUE}[1/2] Building OpenWrt OPKG Package (.ipk) ...${NC}"
TMP_BUILD=$(mktemp -d)

# Generate Control Archive (control.tar.gz)
TMP_CTRL=$(mktemp -d)

cat << EOF > "$TMP_CTRL/control"
Package: luci-app-nexora
Version: ${IPK_VER}
Architecture: all
Maintainer: OpenWrt Developer
Description: Professional LuCI Nexora Traffic Analytics & Bandwidth QoS Application for OpenWrt.
Depends: luci-base, nftables
EOF

cat << 'EOF' > "$TMP_CTRL/conffiles"
/etc/config/nexora
EOF

cat << 'EOF' > "$TMP_CTRL/postinst"
#!/bin/sh
[ -z "$IPKG_INSTROOT" ] || exit 0

chmod +x /usr/libexec/nexora/* 2>/dev/null || true
chmod +x /usr/libexec/rpcd/* 2>/dev/null || true
chmod +x /etc/init.d/nexora 2>/dev/null || true

rm -f /etc/cron.d/nexora 2>/dev/null || true

if [ -f /etc/uci-defaults/80_luci-app-nexora ]; then
    sh /etc/uci-defaults/80_luci-app-nexora >/dev/null 2>&1 || true
    rm -f /etc/uci-defaults/80_luci-app-nexora
fi

HIST_PATH=$(uci -q get nexora.global.storage_path || echo "/etc/nexora/history")
mkdir -p "$HIST_PATH" /tmp/nexora /tmp/nexora/ram_buffer
if [ -d /tmp/nexora_history_backup ] && [ "$(ls -A /tmp/nexora_history_backup 2>/dev/null)" ]; then
    cp -rf /tmp/nexora_history_backup/* "$HIST_PATH"/ 2>/dev/null || true
    cp -rf /tmp/nexora_history_backup/* /tmp/nexora/ 2>/dev/null || true
    cp -rf /tmp/nexora_history_backup/* /tmp/nexora/ram_buffer/ 2>/dev/null || true
    rm -rf /tmp/nexora_history_backup
fi

touch /www/luci-static/resources/view/nexora/*.js 2>/dev/null || true
rm -rf /tmp/luci-indexcache /tmp/luci-modulecache/ 2>/dev/null || true
/etc/init.d/rpcd restart >/dev/null 2>&1 || true
/etc/init.d/nexora enable >/dev/null 2>&1 || true
/etc/init.d/nexora restart >/dev/null 2>&1 || true

exit 0
EOF

cat << 'EOF' > "$TMP_CTRL/prerm"
#!/bin/sh
[ -z "$IPKG_INSTROOT" ] || exit 0
if [ -x /usr/libexec/nexora/stats-archiver.sh ]; then
    /usr/libexec/nexora/stats-archiver.sh sync >/dev/null 2>&1 || true
fi

HIST_PATH=$(uci -q get nexora.global.storage_path || echo "/etc/nexora/history")
rm -rf /tmp/nexora_history_backup
mkdir -p /tmp/nexora_history_backup

if [ -d "$HIST_PATH" ] && [ "$(ls -A "$HIST_PATH" 2>/dev/null)" ]; then
    cp -rf "$HIST_PATH"/* /tmp/nexora_history_backup/ 2>/dev/null || true
fi
if [ -d /etc/nexora/history ] && [ "$(ls -A /etc/nexora/history 2>/dev/null)" ]; then
    cp -rf /etc/nexora/history/* /tmp/nexora_history_backup/ 2>/dev/null || true
fi
if [ -d /tmp/nexora ]; then
    cp -rf /tmp/nexora/*.json /tmp/nexora_history_backup/ 2>/dev/null || true
    cp -rf /tmp/nexora/*.dat /tmp/nexora_history_backup/ 2>/dev/null || true
fi
if [ -d /tmp/nexora/ram_buffer ] && [ "$(ls -A /tmp/nexora/ram_buffer 2>/dev/null)" ]; then
    cp -rf /tmp/nexora/ram_buffer/* /tmp/nexora_history_backup/ 2>/dev/null || true
fi

/etc/init.d/nexora stop >/dev/null 2>&1 || true
/etc/init.d/nexora disable >/dev/null 2>&1 || true
exit 0
EOF

cat << 'EOF' > "$TMP_CTRL/postrm"
#!/bin/sh
[ -z "$IPKG_INSTROOT" ] || exit 0
rm -rf /tmp/luci-indexcache /tmp/luci-modulecache/ 2>/dev/null || true
/etc/init.d/rpcd restart >/dev/null 2>&1 || true
exit 0
EOF

chmod +x "$TMP_CTRL/postinst" "$TMP_CTRL/prerm" "$TMP_CTRL/postrm"

echo "2.0" > "$TMP_BUILD/debian-binary"
(cd "$TMP_CTRL" && tar --owner=0 --group=0 -czf "$TMP_BUILD/control.tar.gz" ./control ./conffiles ./postinst ./prerm ./postrm)
rm -rf "$TMP_CTRL"

(cd "$ROOT_DIR" && tar --owner=0 --group=0 -czf "$TMP_BUILD/data.tar.gz" .)

(cd "$TMP_BUILD" && tar --owner=0 --group=0 -czf "$IPK_FILE" debian-binary control.tar.gz data.tar.gz)
rm -rf "$TMP_BUILD"
echo -e "${GREEN}[OK] IPK built successfully: $(basename "$IPK_FILE") ($(du -h "$IPK_FILE" | cut -f1)) [Ver: ${IPK_VER}]${NC}"

# 2. Build APK Package (.apk for OpenWrt 24.10+ apk)
echo -e "\n${BLUE}[2/2] Building OpenWrt APK Package (.apk) ...${NC}"
TMP_APK_CTRL=$(mktemp -d)
TMP_APK_DATA=$(mktemp -d)
TMP_APK_STAGE=$(mktemp -d)

cat << EOF > "$TMP_APK_CTRL/.PKGINFO"
pkgname = luci-app-nexora
pkgver = ${APK_VER}
pkgdesc = Professional LuCI Nexora Traffic Analytics & Bandwidth QoS Application for OpenWrt
url = https://openwrt.org
arch = noarch
license = GPL-3.0
depend = luci-base nftables
EOF

cat << 'EOF' > "$TMP_APK_CTRL/.post-install"
#!/bin/sh
chmod +x /usr/libexec/nexora/* 2>/dev/null || true
chmod +x /usr/libexec/rpcd/* 2>/dev/null || true
chmod +x /etc/init.d/nexora 2>/dev/null || true

rm -f /etc/cron.d/nexora 2>/dev/null || true

if [ -f /etc/uci-defaults/80_luci-app-nexora ]; then
    sh /etc/uci-defaults/80_luci-app-nexora >/dev/null 2>&1 || true
    rm -f /etc/uci-defaults/80_luci-app-nexora
fi

HIST_PATH=$(uci -q get nexora.global.storage_path || echo "/etc/nexora/history")
mkdir -p "$HIST_PATH" /tmp/nexora /tmp/nexora/ram_buffer
if [ -d /tmp/nexora_history_backup ] && [ "$(ls -A /tmp/nexora_history_backup 2>/dev/null)" ]; then
    cp -rf /tmp/nexora_history_backup/* "$HIST_PATH"/ 2>/dev/null || true
    cp -rf /tmp/nexora_history_backup/* /tmp/nexora/ 2>/dev/null || true
    cp -rf /tmp/nexora_history_backup/* /tmp/nexora/ram_buffer/ 2>/dev/null || true
    rm -rf /tmp/nexora_history_backup
fi

touch /www/luci-static/resources/view/nexora/*.js 2>/dev/null || true
rm -rf /tmp/luci-indexcache /tmp/luci-modulecache/ 2>/dev/null || true
/etc/init.d/rpcd restart >/dev/null 2>&1 || true
/etc/init.d/nexora enable >/dev/null 2>&1 || true
/etc/init.d/nexora restart >/dev/null 2>&1 || true
exit 0
EOF
chmod +x "$TMP_APK_CTRL/.post-install"

(cd "$TMP_APK_CTRL" && tar --owner=0 --group=0 -czf "$TMP_APK_STAGE/control.tar.gz" .PKGINFO .post-install)
(cd "$ROOT_DIR" && tar --owner=0 --group=0 -czf "$TMP_APK_STAGE/data.tar.gz" .)

(cd "$TMP_APK_STAGE" && cat control.tar.gz data.tar.gz > "$APK_FILE")
rm -rf "$TMP_APK_CTRL" "$TMP_APK_DATA" "$TMP_APK_STAGE"
echo -e "${GREEN}[OK] APK built successfully: $(basename "$APK_FILE") ($(du -h "$APK_FILE" | cut -f1)) [Ver: ${APK_VER}]${NC}"

echo -e "\n${CYAN}==========================================================${NC}"
echo -e "${GREEN} Build completed successfully! Packages are ready.     ${NC}"
echo -e "${CYAN}==========================================================${NC}"
