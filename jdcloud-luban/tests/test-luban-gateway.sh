#!/bin/sh
# Mock tests for luban-gateway-adapt decision logic (dry-run mode).
set -u
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/files/usr/sbin/luban-gateway-adapt"
fail=0

run_case() {
	# $1 name, $2 wan_up, $3 lan_ip, $4 proto, $5 current, $6 reachable, $7 expected
	got="$(LUBAN_GW_DRY_RUN=1 LUBAN_GW_WAN_UP="$2" LUBAN_GW_LAN_IP="$3" \
		LUBAN_GW_LAN_PROTO="$4" LUBAN_GW_CURRENT="$5" \
		LUBAN_GW_REACHABLE="$6" sh "$SCRIPT")"
	if [ "$got" = "$7" ]; then
		echo "ok: $1 -> $got"
	else
		echo "FAIL: $1 -> got '$got', want '$7'"
		fail=1
	fi
}

run_case "AP wiring, .1 upstream" \
	0 192.168.2.80 static "" "192.168.2.1" "set:192.168.2.1"
run_case "AP wiring, only .254 upstream" \
	0 192.168.2.80 static "" "192.168.2.254" "set:192.168.2.254"
run_case "AP wiring, .1 preferred over .254" \
	0 10.0.0.50 static "" "10.0.0.254 10.0.0.1" "set:10.0.0.1"
run_case "WAN up (main router) untouched" \
	1 192.168.2.80 static "" "192.168.2.1" "wan-up"
run_case "own subnet .1 (main router) skipped" \
	0 192.168.1.1 static "" "192.168.1.254" "skip"
run_case "DHCP LAN skipped" \
	0 192.168.2.80 dhcp "" "192.168.2.1" "skip"
run_case "existing reachable gateway kept" \
	0 192.168.2.80 static "192.168.2.1" "192.168.2.1" "keep:192.168.2.1"
run_case "stale gateway replaced" \
	0 192.168.2.80 static "192.168.2.99" "192.168.2.1" "set:192.168.2.1"
run_case "no upstream reachable" \
	0 192.168.2.80 static "" "192.168.9.1" "none"

sh -n "$SCRIPT" || fail=1
[ "$fail" -eq 0 ] && echo "luban-gateway tests: OK" || echo "luban-gateway tests: FAILED"
exit "$fail"
