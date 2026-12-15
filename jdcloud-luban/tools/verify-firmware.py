#!/usr/bin/env python3
"""Verify a jdcloud_luban sysupgrade image before release.

Usage: verify-firmware.py <image> [homeproxy|pure]

Checks: size < 16000k, fwtool metadata supported_devices contains
jdcloud,luban, squashfs contains Argon+Maofan themes, TF overlay
auto-expansion script + mkfs.ext4/fdisk, Dropbear SSH, and does NOT
contain Bootstrap or ZeroTier. homeproxy variant must contain the
HomeProxy menu + core-fetch script (executable) and only the sing-box
placeholder; pure variant must contain none of those.
Requires unsquashfs (squashfs-tools) for the squashfs checks.
"""
import json
import os
import re
import subprocess
import sys
import tempfile

LIMIT = 16000 * 1024


def fail(msg):
    print(f"FAIL: {msg}")
    return 1


def main(path, variant="homeproxy"):
    rc = 0
    data = open(path, "rb").read()
    print(f"image: {path} {len(data)} bytes (limit {LIMIT})")
    if len(data) >= LIMIT:
        rc |= fail("image too big")

    # fwtool metadata: JSON object before the FWx0 trailer, with a nested
    # "version" object, so a flat regex cannot capture it.
    meta = None
    i = data.find(b'"metadata_version"')
    if i >= 0:
        start = data.rfind(b"{", 0, i)
        end = data.find(b"\nFWx0", i)
        if start >= 0 and end > start:
            try:
                meta = json.loads(data[start:end])
            except Exception as e:  # noqa: BLE001
                rc |= fail(f"metadata parse: {e}")
    if meta is None:
        rc |= fail("fwtool metadata not found")
    else:
        try:
            print("metadata:", json.dumps(meta, ensure_ascii=False))
            devs = meta.get("supported_devices") or meta.get("new_supported_devices") or []
            if not any("jdcloud,luban" in d for d in devs):
                rc |= fail(f"supported_devices lacks jdcloud,luban: {devs}")
        except Exception as e:  # noqa: BLE001
            rc |= fail(f"metadata parse: {e}")

    off = data.find(b"hsqs")
    if off < 0:
        return rc | fail("squashfs magic not found")
    with tempfile.TemporaryDirectory() as td:
        sq = os.path.join(td, "rootfs.squashfs")
        open(sq, "wb").write(data[off:])
        listing = subprocess.run(
            ["unsquashfs", "-ll", sq], capture_output=True, text=True
        ).stdout
        if not listing:
            return rc | fail("unsquashfs produced no listing")

        def present(p):
            return p in listing

        hp = variant == "homeproxy"
        checks = [
            ("Argon theme", present("luci-static/argon"), True),
            ("Maofan theme", present("luci-static/maofan"), True),
            ("Bootstrap absent", present("luci-static/bootstrap"), False),
            ("ZeroTier absent", "zerotier" in listing.lower(), False),
            ("HomeProxy menu", present("menu.d/luci-app-homeproxy.json"), hp),
            ("core fetch script", present("usr/sbin/homeproxy-core-fetch"), hp),
            ("core fetch init", present("etc/init.d/homeproxy-core"), hp),
            ("sing-box placeholder", bool(re.search(r"usr/bin/sing-box$", listing, re.M)), hp),
            ("TF expand script", present("usr/sbin/luban-tf-expand"), True),
            ("TF expand init", present("etc/init.d/luban-tf"), True),
            ("TF hotplug", present("hotplug.d/block/99-luban-tf"), True),
            ("adaptive gateway script", present("usr/sbin/luban-gateway-adapt"), True),
            ("adaptive gateway init", present("etc/init.d/luban-gateway"), True),
            ("mkfs.ext4", present("sbin/mkfs.ext4"), True),
            ("fdisk", present("sbin/fdisk") or present("bin/fdisk"), True),
            ("Dropbear SSH", present("usr/sbin/dropbear"), True),
        ]
        for name, got, want in checks:
            print(f"{'ok' if got == want else 'FAIL'}: {name} present={got}")
            if got != want:
                rc |= 1

        # Content checks for the 2026-12-15 customization round:
        # hostname/DNS defaults, Maofan brand follows hostname,
        # dead targets feed gone, package manager no auto update,
        # HomeProxy resource-update fallback (download variant).
        rootfs = os.path.join(td, "rootfs")
        subprocess.run(["unsquashfs", "-f", "-d", rootfs, sq],
                       capture_output=True, text=True)

        def read(rel):
            try:
                with open(os.path.join(rootfs, rel), errors="replace") as f:
                    return f.read()
            except OSError:
                return ""

        defaults = read("etc/uci-defaults/99-zz-luban-settings")
        distfeeds = read("etc/opkg/distfeeds.conf")
        maofan_header = read(
            "usr/share/ucode/luci/template/themes/maofan/header.ut")
        maofan_sysauth = read(
            "usr/share/ucode/luci/template/themes/maofan/sysauth.ut")
        pkg_mgr = read(
            "www/luci-static/resources/view/package-manager.js")
        hp_resources = read("etc/homeproxy/scripts/update_resources.sh")
        content_checks = [
            ("default hostname Luban-Kwrt",
             "hostname='Luban-Kwrt'" in defaults),
            ("default DNS 223.5.5.5", "223.5.5.5" in defaults),
            ("default DNS 119.29.29.29", "119.29.29.29" in defaults),
            ("Maofan header brand reads hostname",
             "uci.get('system', '@system[0]', 'hostname')" in maofan_header
             and "brand_title')" not in maofan_header),
            ("Maofan sysauth brand reads hostname",
             "uci.get('system', '@system[0]', 'hostname')" in maofan_sysauth
             and "brand_title')" not in maofan_sysauth),
            ("dead targets feed absent",
             "targets/ramips/mt7621" not in distfeeds and distfeeds != ""),
            # LuCI minifies JS and strips comments, so check the
            # auto-update return expression is gone instead.
            ("package manager no auto update",
             pkg_mgr != "" and "return needUpdate" not in pkg_mgr),
            ("adaptive gateway enabled in defaults",
             "luban-gateway enable" in defaults),
        ]
        if hp:
            content_checks.append(
                ("HomeProxy resource jsDelivr fallback",
                 "falling back to direct branch download" in hp_resources
                 and "gh-proxy.com/https://raw.githubusercontent.com"
                 in hp_resources))
        for name, ok in content_checks:
            print(f"{'ok' if ok else 'FAIL'}: {name}")
            rc |= 0 if ok else 1

        # Executable bits + placeholder vs real core.
        for line in listing.splitlines():
            if ("usr/sbin/homeproxy-core-fetch" in line or "etc/init.d/homeproxy-core" in line
                    or "usr/sbin/luban-tf-expand" in line or "etc/init.d/luban-tf" in line
                    or "usr/sbin/luban-gateway-adapt" in line
                    or "etc/init.d/luban-gateway" in line):
                mode = line.split()[0]
                ok = "x" in mode
                print(f"{'ok' if ok else 'FAIL'}: executable {line.strip()}")
                rc |= 0 if ok else 1
            if re.search(r"usr/bin/sing-box$", line):
                size = int(line.split()[2]) if line.split()[2].isdigit() else 0
                ok = size < 100_000
                print(f"{'ok' if ok else 'FAIL'}: /usr/bin/sing-box is placeholder ({size} bytes)")
                rc |= 0 if ok else 1
    print("verify:", "OK" if rc == 0 else "FAILED")
    return rc


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "homeproxy"))
