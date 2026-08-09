import os
import tarfile
import io
import shutil

# Version definitions (matching build.sh)
IPK_VER = "1.2.0-1"
APK_VER = "1.2.0-r1"

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.join(SCRIPT_DIR, "luci-app-nexora", "root")
PACKAGES_DIR = os.path.join(SCRIPT_DIR, "packages")

os.makedirs(PACKAGES_DIR, exist_ok=True)
IPK_FILE = os.path.join(PACKAGES_DIR, f"luci-app-nexora_{IPK_VER}_all.ipk")
APK_FILE = os.path.join(PACKAGES_DIR, f"luci-app-nexora-{APK_VER}.apk")

print("==========================================================")
print("     Building Nexora OpenWrt Packages (.ipk & .apk)      ")
print("                    Natively on Windows                  ")
print("==========================================================")

# TarInfo filter to set owner and group to root (UID/GID 0)
def reset_owner(tarinfo):
    tarinfo.uid = 0
    tarinfo.gid = 0
    tarinfo.uname = "root"
    tarinfo.gname = "root"
    return tarinfo

# Helper to create tar.gz archive from files or folders
# files_dict can map: filename (inside archive) -> string content or file path
def create_tar_gz(dest_path, files_dict, root_dir_path=None):
    with tarfile.open(dest_path, "w:gz") as tar:
        if root_dir_path:
            # We add directory contents recursively
            # To ensure the root prefix is correct, we change directory and add "."
            prev_cwd = os.getcwd()
            os.chdir(root_dir_path)
            try:
                for entry in sorted(os.listdir(".")):
                    tar.add(entry, filter=reset_owner)
            finally:
                os.chdir(prev_cwd)
        
        for arcname, content in files_dict.items():
            if isinstance(content, str):
                encoded = content.encode('utf-8')
                info = tarfile.TarInfo(name=arcname)
                info.size = len(encoded)
                info = reset_owner(info)
                tar.addfile(info, io.BytesIO(encoded))
            elif isinstance(content, bytes):
                info = tarfile.TarInfo(name=arcname)
                info.size = len(content)
                info = reset_owner(info)
                tar.addfile(info, io.BytesIO(content))

# ------------------------------------------------------------------------------
# 1. Build OPKG Package (.ipk)
# ------------------------------------------------------------------------------
print("\n[1/2] Building OpenWrt OPKG Package (.ipk) ...")

# Temporary in-memory files for control.tar.gz
control_content = f"""Package: luci-app-nexora
Version: {IPK_VER}
Architecture: all
Maintainer: OpenWrt Developer
Description: Professional LuCI Nexora Traffic Analytics & Bandwidth QoS Application for OpenWrt.
Depends: luci-base, nftables
"""

conffiles_content = "/etc/config/nexora\n"

postinst_content = """#!/bin/sh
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
[ -x /etc/init.d/uhttpd ] && /etc/init.d/uhttpd restart >/dev/null 2>&1 || true
[ -x /etc/init.d/nginx ] && /etc/init.d/nginx restart >/dev/null 2>&1 || true
/etc/init.d/nexora enable >/dev/null 2>&1 || true
/etc/init.d/nexora restart >/dev/null 2>&1 || true

exit 0
"""

prerm_content = """#!/bin/sh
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
"""

postrm_content = """#!/bin/sh
[ -z "$IPKG_INSTROOT" ] || exit 0
rm -rf /tmp/luci-indexcache /tmp/luci-modulecache/ 2>/dev/null || true
/etc/init.d/rpcd restart >/dev/null 2>&1 || true
exit 0
"""

# Build control.tar.gz and data.tar.gz in memory / temp files
tmp_ipk_dir = os.path.join(PACKAGES_DIR, "tmp_ipk")
os.makedirs(tmp_ipk_dir, exist_ok=True)

control_tar_path = os.path.join(tmp_ipk_dir, "control.tar.gz")
data_tar_path = os.path.join(tmp_ipk_dir, "data.tar.gz")

# Create control.tar.gz
ipk_control_files = {
    "./control": control_content,
    "./conffiles": conffiles_content,
    "./postinst": postinst_content,
    "./prerm": prerm_content,
    "./postrm": postrm_content
}
create_tar_gz(control_tar_path, ipk_control_files)

# Create data.tar.gz from root dir
create_tar_gz(data_tar_path, {}, root_dir_path=ROOT_DIR)

# Build the final IPK (a gzipped tar file containing debian-binary, control.tar.gz, data.tar.gz)
with tarfile.open(IPK_FILE, "w:gz") as ipk:
    # Add debian-binary
    binary_content = "2.0\n".encode('utf-8')
    info = tarfile.TarInfo(name="debian-binary")
    info.size = len(binary_content)
    info = reset_owner(info)
    ipk.addfile(info, io.BytesIO(binary_content))
    
    # Add control.tar.gz
    ipk.add(control_tar_path, arcname="control.tar.gz", filter=reset_owner)
    # Add data.tar.gz
    ipk.add(data_tar_path, arcname="data.tar.gz", filter=reset_owner)

# Cleanup IPK temp files
shutil.rmtree(tmp_ipk_dir)

print(f"[OK] IPK built successfully: {os.path.basename(IPK_FILE)} ({os.path.getsize(IPK_FILE) // 1024} KB)")

# ------------------------------------------------------------------------------
# 2. Build APK Package (.apk)
# ------------------------------------------------------------------------------
print("\n[2/2] Building OpenWrt APK Package (.apk) ...")

pkginfo_content = f"""pkgname = luci-app-nexora
pkgver = {APK_VER}
pkgdesc = Professional LuCI Nexora Traffic Analytics & Bandwidth QoS Application for OpenWrt
url = https://openwrt.org
arch = noarch
license = GPL-3.0
depend = luci-base nftables
"""

postinstall_content = """#!/bin/sh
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
"""

tmp_apk_dir = os.path.join(PACKAGES_DIR, "tmp_apk")
os.makedirs(tmp_apk_dir, exist_ok=True)

control_tar_path_apk = os.path.join(tmp_apk_dir, "control.tar.gz")
data_tar_path_apk = os.path.join(tmp_apk_dir, "data.tar.gz")

# Create control.tar.gz
apk_control_files = {
    ".PKGINFO": pkginfo_content,
    ".post-install": postinstall_content
}
create_tar_gz(control_tar_path_apk, apk_control_files)

# Create data.tar.gz
create_tar_gz(data_tar_path_apk, {}, root_dir_path=ROOT_DIR)

# Concatenate control.tar.gz and data.tar.gz directly to form the APK file
with open(APK_FILE, "wb") as apk_f:
    with open(control_tar_path_apk, "rb") as f:
        apk_f.write(f.read())
    with open(data_tar_path_apk, "rb") as f:
        apk_f.write(f.read())

# Cleanup APK temp files
shutil.rmtree(tmp_apk_dir)

print(f"[OK] APK built successfully: {os.path.basename(APK_FILE)} ({os.path.getsize(APK_FILE) // 1024} KB)")

print("\n==========================================================")
print(" Build completed successfully! Packages are ready.     ")
print("==========================================================")
