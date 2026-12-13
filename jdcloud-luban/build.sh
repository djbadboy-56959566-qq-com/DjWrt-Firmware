#!/bin/bash
# Build the JDCloud Luban firmware. Called by
# .github/workflows/jdcloud-luban.yml; also runnable locally on a Linux
# build host with the usual OpenWrt build dependencies installed.
#
#   jdcloud-luban/build.sh [workdir]
#
# Sources cloned into <workdir> (default ./build-work):
#   openwrt  openwrt/openwrt @ openwrt-25.12
#   kwrt     kiddin9/Kwrt   @ 25.12   (patches/banner only)
# Artifacts land in <workdir>/artifacts/.
set -euo pipefail

LUBAN="$(cd "$(dirname "$0")" && pwd)"
WORK="${1:-$PWD/build-work}"
mkdir -p "$WORK/artifacts"
cd "$WORK"

[ -d openwrt ] || git clone --depth 1 -b openwrt-25.12 https://github.com/openwrt/openwrt.git openwrt
[ -d kwrt ] || git clone --depth 1 -b 25.12 https://github.com/kiddin9/Kwrt.git kwrt

echo "== openwrt: $(git -C openwrt rev-parse --short HEAD)"
echo "== kwrt:    $(git -C kwrt rev-parse --short HEAD)"
git -C openwrt rev-parse HEAD > artifacts/openwrt-commit.txt
git -C kwrt rev-parse HEAD > artifacts/kwrt-commit.txt

bash "$LUBAN/diy/apply-customizations.sh" "$WORK/openwrt" "$WORK/kwrt" "$LUBAN"

cd openwrt
cp "$LUBAN/config/jdcloud-luban.config" .config
make defconfig
# Fail early if the device or key packages fell out of the config.
for want in \
	CONFIG_TARGET_ramips_mt7621_DEVICE_jdcloud_luban=y \
	CONFIG_PACKAGE_luci-app-homeproxy=y \
	CONFIG_PACKAGE_luci-theme-argon=y \
	CONFIG_PACKAGE_luci-theme-maofan=y \
	CONFIG_PACKAGE_sing-box=y \
	CONFIG_PACKAGE_kmod-nft-offload=y \
	CONFIG_PACKAGE_kmod-nft-fullcone=y \
	CONFIG_PACKAGE_luci-app-upnp=y \
	CONFIG_PACKAGE_luci-app-timedreboot=y \
	CONFIG_PACKAGE_my-default-settings=y; do
	grep -qx "$want" .config || { echo "config missing $want"; grep -E 'jdcloud|homeproxy|argon|maofan|sing-box' .config; exit 1; }
done
for unwanted in CONFIG_PACKAGE_luci-theme-bootstrap=y CONFIG_PACKAGE_zerotier=y; do
	if grep -qx "$unwanted" .config; then echo "config must not contain $unwanted"; exit 1; fi
done
./scripts/diffconfig.sh > "$WORK/artifacts/jdcloud-luban.diffconfig" || true
cp .config "$WORK/artifacts/jdcloud-luban.config"

make download -j"$(nproc)" || make download -j1 V=s
echo "== compiling with $(nproc) jobs"
if ! make -j"$(($(nproc) + 1))"; then
	echo "parallel build failed, retrying single-thread verbose (tail shown)"
	make -j1 V=s > "$WORK/artifacts/build-failed.log" 2>&1 || {
		tail -100 "$WORK/artifacts/build-failed.log"; exit 1; }
fi

echo "== collecting artifacts"
ls -lh bin/targets/ramips/mt7621/
cp bin/targets/ramips/mt7621/*jdcloud_luban*squashfs-sysupgrade.bin "$WORK/artifacts/"
cp bin/targets/ramips/mt7621/*jdcloud_luban*initramfs-kernel.bin "$WORK/artifacts/"
cp bin/targets/ramips/mt7621/*.manifest "$WORK/artifacts/" 2>/dev/null || true
cp bin/targets/ramips/mt7621/profiles.json "$WORK/artifacts/" 2>/dev/null || true
ls -lh "$WORK/artifacts/"
