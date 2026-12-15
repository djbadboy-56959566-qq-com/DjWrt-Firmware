#!/bin/bash
# Apply JDCloud Luban customizations inside a fresh openwrt-25.12 tree.
# Usage: apply-customizations.sh <openwrt-dir> <kwrt-dir> <jdcloud-luban-dir>
# All logic lives in this repo; the workflow only clones sources and calls
# jdcloud-luban/build.sh, which calls this script.
set -euo pipefail

OWRT="$1"; KWRT="$2"; LUBAN="$3"
cd "$OWRT"

echo "== feeds: add kiddin9, drop telephony"
sed -i '/telephony/d' feeds.conf.default
grep -q '^src-git kiddin9 ' feeds.conf.default || \
	sed -i '$a src-git kiddin9 https://github.com/kiddin9/op-packages.git;main' feeds.conf.default
sed -i 's?git.openwrt.org/\(project\|feed\)?github.com/openwrt?g' feeds.conf.default
./scripts/feeds update -a
# kiddin9 first (force) so its LuCI/HomeProxy/themes win, then the rest.
./scripts/feeds install -a -p kiddin9 -f
./scripts/feeds install -a
# kiddin9 opkg overrides core package/system/opkg; point package compile at
# the feed alias target, exactly as Kwrt devices/common/diy.sh does.
sed -i '/$(curdir)\/compile:/c\$(curdir)/compile: package/opkg/host/compile' package/Makefile
grep -q 'package/opkg/host/compile' package/Makefile

echo "== Kwrt common patches (selected, as in kiddin9/Kwrt 25.12)"
for p in default-packages disable-seccomp-ujail dnsmasq nftables \
	 wifi-scripts luci_mk curl base-files autoreconf cmake rootfs \
	 getcwd-fix package kernel-defaults feeds; do
	f="$KWRT/devices/common/patches/$p.patch"
	[ -f "$f" ] || { echo "missing Kwrt patch $f"; exit 1; }
	patch --no-backup-if-mismatch -p1 -F 1 -i "$f"
done

echo "== fullcone support patches (turboacc, as in Kwrt diy)"
wget -q -N https://github.com/immortalwrt/immortalwrt/raw/refs/heads/openwrt-25.12/package/network/utils/nftables/patches/002-nftables-add-fullcone-expression-support.patch \
	-P package/network/utils/nftables/patches/
wget -q -N https://github.com/immortalwrt/immortalwrt/raw/refs/heads/openwrt-25.12/package/libs/libnftnl/patches/001-libnftnl-add-fullcone-expression-support.patch \
	-P package/libs/libnftnl/patches/
# The libnftnl fullcone patch edits Makefile.am; upstream libnftnl has no
# autoreconf fixup (ImmortalWrt adds one), so add it or the build dies
# looking for automake-1.17 on the runner.
grep -q '^PKG_FIXUP:=autoreconf' package/libs/libnftnl/Makefile || \
	sed -i '/^include $(INCLUDE_DIR)\/package.mk/i PKG_FIXUP:=autoreconf' \
		package/libs/libnftnl/Makefile
grep -q '^PKG_FIXUP:=autoreconf' package/libs/libnftnl/Makefile

echo "== device definition jdcloud_luban (compatible jdcloud,luban)"
cp "$LUBAN/dts/mt7621_jdcloud_luban.dts" target/linux/ramips/dts/
if ! grep -q 'define Device/jdcloud_luban' target/linux/ramips/image/mt7621.mk; then
	cat "$LUBAN/device/jdcloud_luban.mk" >> target/linux/ramips/image/mt7621.mk
fi
# Board scripts upstream key on jdcloud,re-cp-02; our board is jdcloud,luban.
grep -rl 'jdcloud,re-cp-02' target/linux/ramips/ package/base-files/ 2>/dev/null | \
	while read -r f; do sed -i 's/jdcloud,re-cp-02/jdcloud,luban/g' "$f"; done
grep -rl 'jdcloud_re-cp-02' target/linux/ramips/mt7621/base-files/ 2>/dev/null | \
	while read -r f; do sed -i 's/jdcloud_re-cp-02/jdcloud_luban/g' "$f"; done || true

echo "== sing-box dummy placeholder (real core downloads to RAM)"
rm -rf package/feeds/kiddin9/sing-box feeds/kiddin9/sing-box
mkdir -p package/sing-box-dummy
cp -rf "$LUBAN/package/sing-box-dummy/." package/sing-box-dummy/
chmod +x package/sing-box-dummy/files/sing-box-placeholder

echo "== luci-app-wizard (vendored; not in any current feed)"
rm -rf package/feeds/kiddin9/luci-app-wizard package/luci-app-wizard
mkdir -p package/luci-app-wizard
cp -rf "$LUBAN/package/luci-app-wizard/." package/luci-app-wizard/
chmod +x package/luci-app-wizard/root/etc/init.d/wizard

echo "== trim dependency fixes: Argon without wget-ssl, timedreboot without bash"
# Argon wallpaper/update scripts fall back to uclient-fetch when
# /usr/libexec/wget-ssl is absent; curl is kept in the image anyway.
sed -i 's/+wget-ssl //' package/feeds/kiddin9/luci-theme-argon/Makefile
sed -i 's/DEPENDS:=+bash/DEPENDS:=/' package/feeds/kiddin9/luci-app-timedreboot/Makefile
# luci-app-fan depends on kmod-hwmon-pwmfan/kmod-thermal, unavailable on
# ramips/mt7621 (no PWM_SUPPORT), so defconfig silently drops the fan
# menu the user asked to keep. Luban has no fan; keep the menu, drop
# the kernel-module deps.
sed -i 's/LUCI_DEPENDS:=.*/LUCI_DEPENDS:=+coreutils-stat/' package/feeds/kiddin9/luci-app-fan/Makefile
grep -q 'LUCI_DEPENDS:=+coreutils-stat' package/feeds/kiddin9/luci-app-fan/Makefile
sed -i '1s|#!/bin/bash|#!/bin/sh|' package/feeds/kiddin9/luci-app-timedreboot/root/usr/bin/dorboot

echo "== HomeProxy: fetch core on enable, no ujail around the RAM core"
HP_INIT="package/feeds/kiddin9/luci-app-homeproxy/root/etc/init.d/homeproxy"
# The core is a symlink into /tmp; ujail's mount namespace would not see
# it reliably, and Kwrt's disable-seccomp-ujail patch already drops ujail
# from default packages. Make the init script not require it either.
sed -i 's/if \[ -x "\/sbin\/ujail" \]/if false/' "$HP_INIT"
# When HomeProxy is started/enabled but the core is not in RAM yet,
# kick off the downloader in the background and bail out; the fetcher
# restarts HomeProxy once the core is ready. When HomeProxy is disabled
# the fetcher exits immediately without downloading.
python3 - "$HP_INIT" <<'PY'
import sys
path = sys.argv[1]
src = open(path).read()
hook = '''start_service() {
	if [ ! -x /tmp/sing-box/sing-box ]; then
		/usr/sbin/homeproxy-core-fetch --background-restart
		return 1
	fi
'''
assert 'start_service() {\n' in src, 'homeproxy start_service not found'
if 'homeproxy-core-fetch' not in src:
    src = src.replace('start_service() {\n', hook, 1)
    open(path, 'w').write(src)
print('homeproxy fetch hook installed')
PY

echo "== Kwrt defaults: LAN 192.168.1.1, hostname Kwrt, WiFi CN on, banner, revision"
sed -i 's/OpenWrt/Kwrt/g' package/base-files/files/bin/config_generate \
	package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc || true
sed -i -e "s/set \${s}.country='\${country || ''}'/set \${s}.country='\${country || \"CN\"}'/g" \
	-e "s/set \${s}.disabled=.*/set \${s}.disabled='0'/" \
	package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc || true
cp "$KWRT/devices/common/diy/package/base-files/files/etc/banner" \
	package/base-files/files/etc/banner
date_str="$(date +%m.%d.%Y)"
sed -i -e "/\(# \)\?REVISION:=/c\\REVISION:=$date_str" \
	-e '/VERSION_CODE:=/c\VERSION_CODE:=$(REVISION)' include/version.mk
sed -i "s/^.*vermagic$/\techo '1' > \$(LINUX_DIR)\/.vermagic/" include/kernel-defaults.mk
echo "$(date +%s)" > version.date

echo "== Maofan brand follows hostname live (header + sysauth)"
# Argon already follows the hostname; Maofan read a fixed
# maofan.main.brand_title instead. Point both templates at the
# system hostname so renaming the router updates the brand on
# refresh, no reboot (verified on the real device 2026-12-15).
python3 - <<'PY'
import re
for name in ("header", "sysauth"):
    path = f"package/feeds/kiddin9/luci-theme-maofan/ucode/template/themes/maofan/{name}.ut"
    src = open(path).read()
    new, n = re.subn(
        r"uci\.get\(\s*'maofan'\s*,\s*'main'\s*,\s*'brand_title'\s*\)",
        "uci.get('system', '@system[0]', 'hostname')", src)
    assert n == 1, f"{path}: brand_title uci.get replaced {n} times"
    open(path, "w").write(new)
    print(f"maofan {name}.ut brand -> hostname")
PY

echo "== package manager: no auto opkg update on entry"
# kiddin9's package-manager auto-clicks "Update lists" when the
# lists are older than today. The user wants manual update only.
python3 - <<'PY'
path = "package/feeds/kiddin9/luci-app-package-manager/htdocs/luci-static/resources/view/package-manager.js"
src = open(path).read()
old = "return needUpdate && hasResolvContent;"
new = "return false; /* Luban: no auto opkg update on entry, manual only */"
assert src.count(old) == 1, "package-manager auto-update check not found"
open(path, "w").write(src.replace(old, new, 1))
print("package-manager auto update disabled")
PY

echo "== drop dead targets feed from distfeeds"
# Kwrt publishes no targets/ramips/mt7621/packages feed (404,
# verified 2026-12-15); the generated core line only makes
# opkg update fail. Remove it from the generator.
python3 - <<'PY'
path = "include/feeds.mk"
src = open(path).read()
old = "  echo 'src/gz %d_core %U/targets/%S/packages'; \\\n"
assert src.count(old) == 1, "feeds.mk core feed line not found"
open(path, "w").write(src.replace(old, "", 1))
print("dead targets feed removed from distfeeds generator")
PY

echo "== HomeProxy resource update: jsDelivr fallback when GitHub API unreachable"
# update_resources.sh first queries api.github.com for the latest
# commit; on the Luban that name does not even resolve, so all four
# lists fail before any download. Fall back to downloading the
# branch directly from jsDelivr, then via gh-proxy, replacing only
# with a non-empty file.
python3 - <<'PY'
path = "package/feeds/kiddin9/luci-app-homeproxy/root/etc/homeproxy/scripts/update_resources.sh"
src = open(path).read()

old_fail = '''\tif [ -z "$list_sha" ] || [ -z "$list_ver" ]; then
\t\tlog "[$(to_upper "$listtype")] Failed to get the latest version, please retry later."
\t\treturn 1
\tfi
'''
new_fail = '''\tif [ -z "$list_sha" ] || [ -z "$list_ver" ]; then
\t\t# Luban fallback: GitHub API unreachable (name may not even
\t\t# resolve); skip the version check and fetch the branch
\t\t# directly from jsDelivr / gh-proxy below.
\t\tlog "[$(to_upper "$listtype")] GitHub API unreachable, falling back to direct branch download."
\t\tlist_sha="$listref"
\t\tlist_ver="branch-$listref-$(date +%Y%m%d%H%M%S)"
\tfi
'''
assert src.count(old_fail) == 1, "update_resources API-fail block not found"
src = src.replace(old_fail, new_fail, 1)

old_dl = '''\tif ! $wget "https://fastly.jsdelivr.net/gh/$listrepo@$list_sha/$listname" -O "$RUN_DIR/$listname" || [ ! -s "$RUN_DIR/$listname" ]; then
\t\trm -f "$RUN_DIR/$listname"
\t\tlog "[$(to_upper "$listtype")] Update failed."
\t\treturn 1
\tfi
'''
new_dl = '''\t# Luban fallback sources: jsDelivr branch, then gh-proxy raw.
\tlocal dl_ok=0 dl_url
\tfor dl_url in \\
\t\t"https://fastly.jsdelivr.net/gh/$listrepo@$list_sha/$listname" \\
\t\t"https://gh-proxy.com/https://raw.githubusercontent.com/$listrepo/$listref/$listname"; do
\t\tif $wget "$dl_url" -O "$RUN_DIR/$listname" && [ -s "$RUN_DIR/$listname" ]; then
\t\t\tdl_ok=1
\t\t\tbreak
\t\tfi
\t\trm -f "$RUN_DIR/$listname"
\tdone
\tif [ "$dl_ok" != "1" ]; then
\t\tlog "[$(to_upper "$listtype")] Update failed."
\t\treturn 1
\tfi
'''
assert src.count(old_dl) == 1, "update_resources download block not found"
src = src.replace(old_dl, new_dl, 1)
open(path, "w").write(src)
print("homeproxy resource update fallback installed")
PY
sh -n package/feeds/kiddin9/luci-app-homeproxy/root/etc/homeproxy/scripts/update_resources.sh

echo "== files overlay (fetch script, init, uci-defaults)"
mkdir -p files
cp -rf "$LUBAN/files/." files/
chmod +x files/usr/sbin/homeproxy-core-fetch \
	files/etc/init.d/homeproxy-core \
	files/usr/sbin/luban-tf-expand \
	files/etc/init.d/luban-tf \
	files/etc/hotplug.d/block/99-luban-tf \
	files/usr/sbin/luban-gateway-adapt \
	files/etc/init.d/luban-gateway \
	files/etc/uci-defaults/99-zz-luban-settings

echo "customizations applied"
