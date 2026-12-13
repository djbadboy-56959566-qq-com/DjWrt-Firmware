#!/bin/sh
# Mock tests for luban-tf-expand decision logic (dry-run mode).
set -u
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/files/usr/sbin/luban-tf-expand"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail=0

run_case() {
	# $1 name, $2 block-info content, $3 overlay dev, $4 cmd, $5 expected
	printf '%s\n' "$2" > "$TMP/info"
	got="$(LUBAN_TF_DRY_RUN=1 LUBAN_TF_DEVICE=/dev/mmcblk0 \
		LUBAN_TF_BLOCK_INFO_FILE="$TMP/info" LUBAN_TF_OVERLAY_DEV="$3" \
		sh "$SCRIPT" "$4")"
	if [ "$got" = "$5" ]; then
		echo "ok: $1 -> $got"
	else
		echo "FAIL: $1 -> got '$got', want '$5'"
		fail=1
	fi
}

run_case "blank card auto-formats" \
	'/dev/mmcblk0: UUID="" LABEL="" TYPE=""' \
	'/dev/mtdblock5' check format-blank

run_case "prepared extroot card migrates" \
	'/dev/mmcblk0p1: UUID="aaaa-bbbb" LABEL="LUBAN_OVERLAY" TYPE="ext4"' \
	'/dev/mtdblock5' check prepared

run_case "card with FAT data waits for confirmation" \
	'/dev/mmcblk0p1: UUID="1234-5678" LABEL="PHOTOS" TYPE="vfat"' \
	'/dev/mtdblock5' check wait-confirm

run_case "card with data + explicit confirm formats" \
	'/dev/mmcblk0p1: UUID="1234-5678" LABEL="PHOTOS" TYPE="vfat"' \
	'/dev/mtdblock5' confirm-format format-confirmed

run_case "ext4 card without our label waits" \
	'/dev/mmcblk0p1: UUID="aaaa-bbbb" LABEL="data" TYPE="ext4"' \
	'/dev/mtdblock5' check wait-confirm

run_case "whole-disk filesystem waits" \
	'/dev/mmcblk0: UUID="1234-5678" LABEL="" TYPE="vfat"' \
	'/dev/mtdblock5' check wait-confirm

run_case "already on TF overlay does nothing" \
	'/dev/mmcblk0p1: UUID="aaaa-bbbb" LABEL="LUBAN_OVERLAY" TYPE="ext4"' \
	'/dev/mmcblk0p1' check already-extroot

sh -n "$SCRIPT" || fail=1
[ "$fail" -eq 0 ] && echo "luban-tf-expand tests: OK" || echo "luban-tf-expand tests: FAILED"
exit "$fail"
