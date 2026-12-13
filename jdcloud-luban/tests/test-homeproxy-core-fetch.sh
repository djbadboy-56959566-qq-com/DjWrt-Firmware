#!/bin/sh
# Mock tests for files/usr/sbin/homeproxy-core-fetch.
# Covers: disabled = no download; source order; sha256 mismatch falls
# through to the next source; enabled via server; cached core = no
# re-download. Run: sh jdcloud-luban/tests/test-homeproxy-core-fetch.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
FETCH="$HERE/../files/usr/sbin/homeproxy-core-fetch"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail=0
check() { # name condition...
	name="$1"; shift
	if "$@"; then echo "ok - $name"; else echo "FAIL - $name"; fail=1; fi
}

# Build a fake sing-box-tiny ipk with a dummy core binary.
mkdir -p "$TMP/pkg/usr/bin" "$TMP/ipk"
printf '#!/bin/sh\necho fake-sing-box\n' > "$TMP/pkg/usr/bin/sing-box"
chmod +x "$TMP/pkg/usr/bin/sing-box"
tar -czf "$TMP/ipk/data.tar.gz" -C "$TMP/pkg" ./usr/bin/sing-box
tar -czf "$TMP/ipk/control.tar.gz" -C "$TMP" --files-from /dev/null
echo 2.0 > "$TMP/ipk/debian-binary"
tar -czf "$TMP/good.ipk" -C "$TMP/ipk" ./debian-binary ./control.tar.gz ./data.tar.gz
GOOD_SHA="$(sha256sum "$TMP/good.ipk" | awk '{print $1}')"
echo "not an ipk" > "$TMP/bad.ipk"

# Fake uci: values from $TMP/uci/<key with / for .>
mkdir -p "$TMP/uci" "$TMP/bin"
cat > "$TMP/bin/uci" <<'EOF'
#!/bin/sh
# uci -q get <key>
key="$(echo "$3" | tr . /)"
[ -f "$HP_MOCK_UCI_DIR/$key" ] && cat "$HP_MOCK_UCI_DIR/$key"
EOF
# Fake curl: logs the URL, copies a fixture chosen by URL suffix.
cat > "$TMP/bin/curl" <<'EOF'
#!/bin/sh
out=""; url=""
while [ $# -gt 0 ]; do
	case "$1" in
		-o) out="$2"; shift 2 ;;
		-*) shift ;;
		*) url="$1"; shift ;;
	esac
done
echo "$url" >> "$HP_MOCK_CURL_LOG"
case "$url" in
	*good*) cp "$HP_MOCK_GOOD" "$out" ;;
	*bad*) cp "$HP_MOCK_BAD" "$out" ;;
	*) exit 22 ;;
esac
EOF
chmod +x "$TMP/bin/uci" "$TMP/bin/curl"

run_fetch() {
	HP_MOCK_UCI_DIR="$TMP/uci" HP_MOCK_CURL_LOG="$TMP/curl.log" \
	HP_MOCK_GOOD="$TMP/good.ipk" HP_MOCK_BAD="$TMP/bad.ipk" \
	HP_UCI_CMD="$TMP/bin/uci" HP_CURL_CMD="$TMP/bin/curl" \
	HP_CORE_DIR="$TMP/core" HP_LINK_PATH="$TMP/link/sing-box" \
	HP_CORE_SHA256="$GOOD_SHA" HP_MAX_ROUNDS=1 \
	HP_LOG_FILE="$TMP/fetch.log" HP_LOCK_DIR="$TMP/lock" \
	sh "$FETCH"
}

# 1. Disabled (default nil node): no download at all.
mkdir -p "$TMP/uci/homeproxy/config"
echo nil > "$TMP/uci/homeproxy/config/main_node"
: > "$TMP/curl.log"
run_fetch
check "disabled: curl never called" test ! -s "$TMP/curl.log"
check "disabled: no core" test ! -e "$TMP/core/sing-box"

# 2. Enabled, first source bad sha, second good: order + fallthrough.
mkdir -p "$TMP/uci/homeproxy/config"
echo node1 > "$TMP/uci/homeproxy/config/main_node"
: > "$TMP/curl.log"
HP_CORE_URLS="https://example.invalid/bad.ipk https://example.invalid/good.ipk" run_fetch
check "enabled: core extracted" test -x "$TMP/core/sing-box"
check "enabled: symlink points at RAM core" test "$(readlink "$TMP/link/sing-box")" = "$TMP/core/sing-box"
check "source order: bad first, good second" \
	test "$(head -1 "$TMP/curl.log")" = "https://example.invalid/bad.ipk"
check "source order: second tried after sha mismatch" \
	test "$(sed -n 2p "$TMP/curl.log")" = "https://example.invalid/good.ipk"

# 3. Cached core: enabling again does not re-download.
: > "$TMP/curl.log"
HP_CORE_URLS="https://example.invalid/good.ipk" run_fetch
check "cached: curl never called" test ! -s "$TMP/curl.log"

# 4. Enabled via server only.
rm -rf "$TMP/core" "$TMP/uci"
mkdir -p "$TMP/uci/homeproxy/server" "$TMP/uci/homeproxy/config"
echo nil > "$TMP/uci/homeproxy/config/main_node"
echo 1 > "$TMP/uci/homeproxy/server/enabled"
: > "$TMP/curl.log"
HP_CORE_URLS="https://example.invalid/good.ipk" run_fetch
check "server enabled: core downloaded" test -x "$TMP/core/sing-box"

# 5. All sources fail: non-zero, no core left behind.
rm -rf "$TMP/core"
: > "$TMP/curl.log"
if HP_CORE_URLS="https://example.invalid/bad.ipk https://example.invalid/nope.ipk" run_fetch; then
	echo "FAIL - all fail: exit code"; fail=1
else
	echo "ok - all fail: non-zero exit"
fi
check "all fail: no core" test ! -e "$TMP/core/sing-box"

exit "$fail"
