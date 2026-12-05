#!/bin/bash
# Tier 1 automated test suite for omarchy-multiuser.
# Runs entirely in a disposable temporary directory with zero host impact.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TMP_ROOT="$(mktemp -d /tmp/omarchy-multiuser-tier1.XXXXXX)"

cleanup() {
  rm -rf "$TMP_ROOT"
}
trap cleanup EXIT

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

step() {
  echo ""
  echo "=== $* ==="
}

step "1. Shell syntax checks (bash -n)"
for f in \
  "$REPO_DIR/greeter/greeter" \
  "$REPO_DIR/bin/omarchy-user" \
  "$REPO_DIR/bin/omarchy-update-guard" \
  "$REPO_DIR/bin/omarchy-cli-guard" \
  "$REPO_DIR/bin/omarchy-multiuser-rollin" \
  "$REPO_DIR/bin/omarchy-multiuser-rollout" \
  "$REPO_DIR/bin/omarchy-multiuser-verify" \
  "$REPO_DIR/env/omarchy-multiuser-env.sh" \
  "$REPO_DIR/packaging/PKGBUILD" \
  "$REPO_DIR/packaging/omarchy-multiuser.install" \
  "$REPO_DIR/tests/preview-greeter.sh" \
  "$REPO_DIR/tests/run-tier1.sh"
do
  bash -n "$f" || fail "syntax error in $f"
  echo "  OK: ${f#$REPO_DIR/}"
done

grep -q 'action === "append"' "$REPO_DIR/greeter/ui/MultiUserSplash.qml" || fail "MultiUserSplash.qml missing append key handler"
echo "  OK: MultiUserSplash.qml handles password append action"

if command -v omarchy >/dev/null 2>&1; then
  omarchy plugin validate "$REPO_DIR/plugin/layolayo.multiuser" || fail "plugin validation failed"
  echo "  OK: layolayo.multiuser plugin passed omarchy plugin validate"
fi

step "2. Prepare mock Omarchy root at $TMP_ROOT"
mkdir -p "$TMP_ROOT/etc/greetd" "$TMP_ROOT/home/matthew/.local/state/omarchy/done" "$TMP_ROOT/home/alice"
chmod 700 "$TMP_ROOT/home/matthew" "$TMP_ROOT/home/alice"
touch "$TMP_ROOT/home/matthew/.local/state/omarchy/done/finalize-user"

cat > "$TMP_ROOT/etc/passwd" <<'EOF'
root:x:0:0:root:/root:/bin/bash
nobody:x:65534:65534:Kernel Overflow User:/:/usr/bin/nologin
greeter:x:970:970:greetd greeter user:/var/lib/greetd:/usr/bin/nologin
matthew:x:1000:1000:Matthew:/home/matthew:/bin/bash
alice:x:1001:1001:Alice:/home/alice:/bin/bash
servicebot:x:1002:1002:Bot:/var/lib/bot:/usr/bin/false
EOF

cat > "$TMP_ROOT/etc/group" <<'EOF'
root:x:0:root
wheel:x:998:matthew
video:x:986:matthew,alice
EOF

cat > "$TMP_ROOT/etc/greetd/config.toml" <<'EOF'
# The login screen and autologin, written by omarchy-system-login: run it
# again to change them rather than editing this file.

[terminal]
vt = 1
text_mode = false

[general]
service = "omarchy-login"

[default_session]
command = "/usr/share/omarchy/default/splash/greeter matthew"
user = "greeter"

[initial_session]
command = "/usr/share/omarchy/default/splash/login-session"
user = "matthew"
EOF

cp "$TMP_ROOT/etc/greetd/config.toml" "$TMP_ROOT/stock-config.toml.expected"

step "3. Test greeter user enumeration and last-user selection"
users_out=$(OMARCHY_GREETER_PASSWD_FILE="$TMP_ROOT/etc/passwd" "$REPO_DIR/greeter/greeter" --list-users)
expected_users=$'matthew\nalice'
[[ "$users_out" == "$expected_users" ]] || fail "unexpected user list: '$users_out'"
echo "  OK: filtered human accounts -> matthew, alice (excluded root, nobody, greeter, servicebot)"

echo "alice" > "$TMP_ROOT/last-user"
env_out=$(OMARCHY_GREETER_PASSWD_FILE="$TMP_ROOT/etc/passwd" \
  OMARCHY_MULTIUSER_LAST_USER_FILE="$TMP_ROOT/last-user" \
  "$REPO_DIR/greeter/greeter" matthew --print-env)
grep -q '^OMARCHY_GREETER_USERS=matthew:alice$' <<< "$env_out" || fail "bad OMARCHY_GREETER_USERS: $env_out"
grep -q '^OMARCHY_GREETER_USER=alice$' <<< "$env_out" || fail "expected last-user alice to beat default arg matthew: $env_out"
echo "  OK: greeter exports OMARCHY_GREETER_USERS=matthew:alice and honours last-user=alice over fallback arg"

echo "matthew" > "$TMP_ROOT/next-user"
next_out=$(OMARCHY_GREETER_PASSWD_FILE="$TMP_ROOT/etc/passwd" \
  OMARCHY_MULTIUSER_NEXT_USER_FILE="$TMP_ROOT/next-user" \
  OMARCHY_MULTIUSER_LAST_USER_FILE="$TMP_ROOT/last-user" \
  "$REPO_DIR/greeter/greeter" --print-env)
grep -q '^OMARCHY_GREETER_USER=matthew$' <<< "$next_out" || fail "expected next-user matthew to beat last-user alice: $next_out"
[[ ! -s "$TMP_ROOT/next-user" ]] || fail "expected next-user to be cleared after consumption"
echo "  OK: next-user overrides last-user once and clears after read"

step "3b. Test non-admin omarchy-update guard"
cat > "$TMP_ROOT/mock-update" <<'EOF'
#!/bin/bash
echo "mock-update-ran:$*"
EOF
chmod +x "$TMP_ROOT/mock-update"

admin_out=$(OMARCHY_UPDATE_GUARD_FORCE_GROUPS="wheel video" OMARCHY_REAL_UPDATE_BIN="$TMP_ROOT/mock-update" \
  "$REPO_DIR/bin/omarchy-update-guard" --test-arg)
[[ "$admin_out" == "mock-update-ran:--test-arg" ]] || fail "admin update passthrough failed: $admin_out"
if OMARCHY_UPDATE_GUARD_FORCE_GROUPS="video audio" OMARCHY_REAL_UPDATE_BIN="$TMP_ROOT/mock-update" \
  "$REPO_DIR/bin/omarchy-update-guard" 2>/dev/null; then
  fail "standard user was unexpectedly allowed to run omarchy-update"
fi
echo "  OK: omarchy-update guard passes admins through and blocks standard users cleanly"

step "4. Test omarchy-user list in mock root"
list_out=$("$REPO_DIR/bin/omarchy-user" --root "$TMP_ROOT" list)
echo "$list_out"
grep -q 'matthew.*1000.*admin.*700.*yes' <<< "$list_out" || fail "unexpected matthew row"
grep -q 'alice.*1001.*standard.*700.*pending' <<< "$list_out" || fail "unexpected alice row"
echo "  OK: omarchy-user list accurately reports roles, home modes, and provisioning state"

step "5. Test roll-in --dry-run makes zero changes"
"$REPO_DIR/bin/omarchy-multiuser-rollin" --root "$TMP_ROOT" --dry-run >/dev/null
cmp -s "$TMP_ROOT/etc/greetd/config.toml" "$TMP_ROOT/stock-config.toml.expected" || fail "dry-run modified config.toml"
[[ ! -e "$TMP_ROOT/usr/share/omarchy-multiuser" ]] || fail "dry-run created greeter directory"
echo "  OK: dry-run left target root completely untouched"

step "6. Test roll-in and verify --installed"
"$REPO_DIR/bin/omarchy-multiuser-rollin" --root "$TMP_ROOT"
"$REPO_DIR/bin/omarchy-multiuser-verify" --root "$TMP_ROOT" --installed
orig_sha=$(cat "$TMP_ROOT/var/lib/omarchy-multiuser/backup/greetd-config.toml.sha256")

step "7. Test roll-in idempotency (second run preserves original stock backup)"
"$REPO_DIR/bin/omarchy-multiuser-rollin" --root "$TMP_ROOT" --default-user alice
second_sha=$(cat "$TMP_ROOT/var/lib/omarchy-multiuser/backup/greetd-config.toml.sha256")
[[ "$orig_sha" == "$second_sha" ]] || fail "second roll-in overwrote stock backup checksum"
grep -q 'greeter alice' "$TMP_ROOT/etc/greetd/config.toml" || fail "second roll-in did not apply --default-user alice"
"$REPO_DIR/bin/omarchy-multiuser-verify" --root "$TMP_ROOT" --installed
echo "  OK: second roll-in updated default user without clobbering original stock backup"

step "7b. Security hardening regression checks"
if "$REPO_DIR/bin/omarchy-multiuser-rollin" --root "$TMP_ROOT" --default-user 'bad"user' 2>/dev/null; then
  fail "rollin accepted malformed --default-user with quotes"
fi
echo "  OK: rollin rejects malformed --default-user values"

if grep -q 'for candidate in.*input' "$REPO_DIR/bin/omarchy-user"; then
  fail "omarchy-user must not grant permanent input group membership"
fi
echo "  OK: omarchy-user does not grant permanent input group"

if grep -q 'suspend-multiple-sessions' "$REPO_DIR/polkit/50-omarchy-multiuser.rules"; then
  fail "Polkit rule must not allow standard users to suspend multiple sessions"
fi
echo "  OK: Polkit rule restricts suspend to single-session only"

chmod 755 "$TMP_ROOT/home/alice"
if "$REPO_DIR/bin/omarchy-multiuser-verify" --root "$TMP_ROOT" --installed >/dev/null 2>&1; then
  fail "verify --installed did not flag loose 0755 home directory"
fi
chmod 700 "$TMP_ROOT/home/alice"
echo "  OK: verify --installed flags home directories looser than 0700"

if grep -q 'chown ' "$REPO_DIR/bin/omarchy-user"; then
  fail "omarchy-user should write inside user homes via runuser rather than root+chown"
fi
echo "  OK: omarchy-user performs all user-home writes via runuser (no root chown)"

step "8. Test roll-out and verify --stock + byte-for-byte restoration"
"$REPO_DIR/bin/omarchy-multiuser-rollout" --root "$TMP_ROOT"
"$REPO_DIR/bin/omarchy-multiuser-verify" --root "$TMP_ROOT" --stock
cmp -s "$TMP_ROOT/etc/greetd/config.toml" "$TMP_ROOT/stock-config.toml.expected" || fail "restored config.toml does not match stock byte-for-byte"
[[ ! -e "$TMP_ROOT/var/lib/omarchy-multiuser" ]] || fail "state directory was not cleaned up"
echo "  OK: stock greetd config restored byte-for-byte and all drop-ins removed"

echo ""
echo "ALL TIER 1 TESTS PASSED."
