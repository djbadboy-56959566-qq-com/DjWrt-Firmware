#!/bin/bash
# Build the JDCloud Luban firmware, one of two variants:
#   VARIANT=homeproxy (default)  HomeProxy menu; sing-box core is
#                                downloaded to RAM only when enabled.
#   VARIANT=pure                 No HomeProxy menu, no sing-box
#                                placeholder, no core download script.
# Both variants share the user package list and TF card overlay
# auto-expansion. Called by .github/workflows/jdcloud-luban.yml (which
# builds both variants back to back in one workdir, reusing the tree
# and caches); also runnable locally.
#
#   VARIANT=pure jdcloud-luban/build.sh [workdir]
#
# Sources cloned into <workdir> (default ./build-work):
#   openwrt  openwrt/openwrt @ openwrt-25.12
#   kwrt     kiddin9/Kwrt   @ 25.12   (patches/banner only)
# Artifacts land in <workdir>/artifacts/<variant>/ with the variant in
# the file name: ...jdcloud_luban-<variant>-squashfs-sysupgrade.bin
set -euo pipefail

VARIANT="${VARIANT:-homeproxy}"
case "$VARIANT" in
	homeproxy|pure) ;;
	*) echo "unknown VARIANT=$VARIANT (want homeproxy or pure)"; exit 1 ;;
esac

LUBAN="$(cd "$(dirname "$0")" && pwd)"
WORK="${1:-$PWD/build-work}"
mkdir -p "$WORK/artifacts/$VARIANT"
cd "$WORK"

# The Actions cache restores only dl/.ccache/staging_dir inside
# openwrt/, so the directory can exist without being a source tree.
# Clone when feeds.conf.default is missing, preserving cached dirs.
if [ ! -f openwrt/feeds.conf.default ]; then
	rm -rf .cache-preserve
	mkdir -p .cache-preserve
	for d in dl .ccache staging_dir; do
		[ -e "openwrt/$d" ] && mv "openwrt/$d" ".cache-preserve/$d"
	done
	rm -rf openwrt
	git clone --depth 1 -b openwrt-25.12 https://github.com/openwrt/openwrt.git openwrt
	for d in dl .ccache staging_dir; do
		if [ -e ".cache-preserve/$d" ]; then
			rm -rf "openwrt/$d"
			mv ".cache-preserve/$d" "openwrt/$d"
		fi
	done
	rmdir .cache-preserve 2>/dev/null || true
fi
if [ ! -f kwrt/devices/common/diy/package/base-files/files/etc/banner ]; then
	rm -rf kwrt
	git clone --depth 1 -b 25.12 https://github.com/kiddin9/Kwrt.git kwrt
fi

echo "== variant: $VARIANT"
echo "== openwrt: $(git -C openwrt rev-parse --short HEAD)"
echo "== kwrt:    $(git -C kwrt rev-parse --short HEAD)"
git -C openwrt rev-parse HEAD > artifacts/openwrt-commit.txt
git -C kwrt rev-parse HEAD > artifacts/kwrt-commit.txt

# Customizations patch the tree; apply once, reuse for the second variant.
if [ ! -f openwrt/.luban-customized ]; then
	bash "$LUBAN/diy/apply-customizations.sh" "$WORK/openwrt" "$WORK/kwrt" "$LUBAN"
	touch openwrt/.luban-customized
else
	echo "== customizations already applied, reusing tree"
fi

# Sync the files overlay for this variant. Pure must not ship the
# HomeProxy core fetch script or its init hook.
mkdir -p openwrt/files
cp -rf "$LUBAN/files/." openwrt/files/
chmod +x openwrt/files/usr/sbin/homeproxy-core-fetch \
	openwrt/files/etc/init.d/homeproxy-core \
	openwrt/files/usr/sbin/luban-tf-expand \
	openwrt/files/etc/init.d/luban-tf \
	openwrt/files/etc/hotplug.d/block/99-luban-tf \
	openwrt/files/usr/sbin/luban-gateway-adapt \
	openwrt/files/etc/init.d/luban-gateway \
	openwrt/files/etc/uci-defaults/99-zz-luban-settings
if [ "$VARIANT" = pure ]; then
	rm -f openwrt/files/usr/sbin/homeproxy-core-fetch \
		openwrt/files/etc/init.d/homeproxy-core
fi

cd openwrt
cp "$LUBAN/config/jdcloud-luban.config" .config
if [ "$VARIANT" = pure ]; then
	sed -i \
		-e 's/^CONFIG_PACKAGE_luci-app-homeproxy=y/CONFIG_PACKAGE_luci-app-homeproxy=n/' \
		-e 's/^CONFIG_PACKAGE_sing-box=y/CONFIG_PACKAGE_sing-box=n/' \
		.config
fi
make defconfig
# Fail early if the device or key packages fell out of the config.
WANT="
CONFIG_TARGET_ramips_mt7621_DEVICE_jdcloud_luban=y
CONFIG_PACKAGE_luci-theme-argon=y
CONFIG_PACKAGE_luci-theme-maofan=y
CONFIG_PACKAGE_kmod-nft-offload=y
CONFIG_PACKAGE_kmod-nft-fullcone=y
CONFIG_PACKAGE_luci-app-upnp=y
CONFIG_PACKAGE_luci-app-timedreboot=y
CONFIG_PACKAGE_luci-app-fan=y
CONFIG_PACKAGE_luci-app-filemanager=y
CONFIG_PACKAGE_luci-app-mwan3=y
CONFIG_PACKAGE_luci-app-wizard=y
CONFIG_PACKAGE_bash=y
CONFIG_PACKAGE_uhttpd=y
CONFIG_PACKAGE_dropbear=y
CONFIG_PACKAGE_e2fsprogs=y
CONFIG_PACKAGE_fdisk=y
CONFIG_PACKAGE_block-mount=y
CONFIG_PACKAGE_kmod-fs-ext4=y
CONFIG_PACKAGE_my-default-settings=y
"
if [ "$VARIANT" = homeproxy ]; then
	WANT="$WANT
CONFIG_PACKAGE_luci-app-homeproxy=y
CONFIG_PACKAGE_sing-box=y
"
fi
for want in $WANT; do
	grep -qx "$want" .config || { echo "config missing $want"; grep -E 'jdcloud|homeproxy|argon|maofan|sing-box|e2fsprogs|fdisk|dropbear|luci-app-fan|filemanager|wizard|mwan3|bash|uhttpd|block-mount|kmod-fs-ext4|upnp|timedreboot|my-default' .config; exit 1; }
done
for unwanted in CONFIG_PACKAGE_luci-theme-bootstrap=y CONFIG_PACKAGE_zerotier=y; do
	if grep -qx "$unwanted" .config; then echo "config must not contain $unwanted"; exit 1; fi
done
if [ "$VARIANT" = pure ]; then
	for unwanted in CONFIG_PACKAGE_luci-app-homeproxy=y CONFIG_PACKAGE_sing-box=y; do
		if grep -qx "$unwanted" .config; then echo "pure config must not contain $unwanted"; exit 1; fi
	done
fi
./scripts/diffconfig.sh > "$WORK/artifacts/$VARIANT/jdcloud-luban-$VARIANT.diffconfig" || true
cp .config "$WORK/artifacts/$VARIANT/jdcloud-luban-$VARIANT.config"

make download -j"$(nproc)" || make download -j1 V=s
rm -f bin/targets/ramips/mt7621/*jdcloud_luban*.bin
echo "== compiling $VARIANT with $(nproc) jobs"
if ! make -j"$(($(nproc) + 1))"; then
	echo "parallel build failed, retrying single-thread verbose (tail shown)"
	make -j1 V=s > "$WORK/artifacts/$VARIANT/build-failed.log" 2>&1 || {
		tail -100 "$WORK/artifacts/$VARIANT/build-failed.log"; exit 1; }
fi

echo "== collecting $VARIANT artifacts"
ls -lh bin/targets/ramips/mt7621/
for f in bin/targets/ramips/mt7621/*jdcloud_luban*squashfs-sysupgrade.bin; do
	cp "$f" "$WORK/artifacts/$VARIANT/$(basename "$f" | sed "s/jdcloud_luban/jdcloud_luban-$VARIANT/")"
done
for f in bin/targets/ramips/mt7621/*jdcloud_luban*initramfs-kernel.bin; do
	cp "$f" "$WORK/artifacts/$VARIANT/$(basename "$f" | sed "s/jdcloud_luban/jdcloud_luban-$VARIANT/")"
done
cp bin/targets/ramips/mt7621/*.manifest "$WORK/artifacts/$VARIANT/jdcloud-luban-$VARIANT.manifest" 2>/dev/null || true
cp bin/targets/ramips/mt7621/profiles.json "$WORK/artifacts/$VARIANT/" 2>/dev/null || true
ls -lh "$WORK/artifacts/$VARIANT/"
