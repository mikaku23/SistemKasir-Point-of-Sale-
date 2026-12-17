#!/bin/bash
# Isolated Core/Auth/Session tests. Uses a fake MySQL client; no real DB is touched.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }

TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

# Configuration must source safely under nounset and bound untrusted env values.
(
    set -euo pipefail
    MINI_POS_SESSION_TTL=000600
    MINI_POS_MAX_REQUEST_BYTES=001024
    source "$ROOT/lib/core/config.sh"
    [[ "$MINI_POS_SESSION_TTL" == 600 && "$MINI_POS_MAX_REQUEST_BYTES" == 1024 ]] || exit 1
) || fail 'Config must be safe with set -u and parse leading-zero values as decimal'
(
    set -euo pipefail
    MINI_POS_SESSION_TTL=9999999
    MINI_POS_MAX_REQUEST_BYTES=1
    source "$ROOT/lib/core/config.sh"
    [[ "$MINI_POS_SESSION_TTL" == 28800 && "$MINI_POS_MAX_REQUEST_BYTES" == 65536 ]] || exit 1
) || fail 'Config must fall back for out-of-range values'
pass 'Config is nounset-safe and enforces bounded decimal TTL/request size'

# Fake MySQL executable proves that one SQL batch is sent through one client
# process, with an option file first and no password in process arguments.
mkdir -p "$TEST_ROOT/bin"
printf '[client]\nuser=dummy\npassword=NOT-A-REAL-PASSWORD\n' > "$TEST_ROOT/db.cnf"
cat > "$TEST_ROOT/bin/fake-mysql" <<'FAKE'
#!/usr/bin/env bash
{ printf 'CALL\n'; printf '%s\n' "$@"; } >> "$MOCK_ARGS_LOG"
cat > "$MOCK_SQL_LOG"
printf '%s\n' "${MOCK_OUTPUT:-1}"
exit "${MOCK_EXIT:-0}"
FAKE
chmod +x "$TEST_ROOT/bin/fake-mysql"
export MOCK_ARGS_LOG="$TEST_ROOT/args.log" MOCK_SQL_LOG="$TEST_ROOT/sql.log" MOCK_EXIT=0 MOCK_OUTPUT=1
export MINI_POS_DB_CONFIG="$TEST_ROOT/db.cnf"
export MINI_POS_DB_CLIENT="$TEST_ROOT/bin/fake-mysql"
source "$ROOT/lib/core/config.sh"
source "$ROOT/lib/core/db.sh"
: > "$MOCK_ARGS_LOG"
MOCK_OUTPUT=ok db_transaction 'INSERT INTO demo VALUES (1);' >/dev/null || fail 'Mock transaction should return success'
[[ "$(grep -c '^CALL$' "$MOCK_ARGS_LOG")" -eq 1 ]] || fail 'A db_transaction must use exactly one client process'
# Git Bash requires a native Windows path for mysql.exe. The DB adapter
# intentionally converts the option-file path on MINGW/MSYS/Cygwin, so the
# mock test must expect the same platform-specific representation.
EXPECTED_DEFAULTS_PATH="$MINI_POS_DB_CONFIG"
case "$(uname -s 2>/dev/null || printf 'unknown')" in
    MINGW*|MSYS*|CYGWIN*)
        command -v cygpath >/dev/null 2>&1 || fail 'Git Bash test requires cygpath'
        EXPECTED_DEFAULTS_PATH="$(cygpath -w "$MINI_POS_DB_CONFIG")" || fail 'Could not convert option-file path for Windows'
        ;;
esac
[[ "$(sed -n '2p' "$MOCK_ARGS_LOG")" == "--defaults-extra-file=$EXPECTED_DEFAULTS_PATH" ]] || fail 'Option file must be the first MySQL client argument (using the native path for this platform)'
! grep -q -- '--force' "$MOCK_ARGS_LOG" || fail 'MySQL --force must not be used'
! grep -q 'NOT-A-REAL-PASSWORD' "$MOCK_ARGS_LOG" || fail 'Database password must not be passed in process arguments'
grep -q '^START TRANSACTION;$' "$MOCK_SQL_LOG" || fail 'Transaction batch must start explicitly'
grep -q '^INSERT INTO demo VALUES (1);$' "$MOCK_SQL_LOG" || fail 'Transaction body missing from same client batch'
grep -q '^COMMIT;$' "$MOCK_SQL_LOG" || fail 'Transaction batch must commit after body'
pass 'DB adapter submits one atomic batch and keeps credentials in option file'
MOCK_EXIT=41
if db_transaction 'INSERT INTO demo VALUES (2);' >/dev/null 2>&1; then fail 'DB adapter must surface client SQL failure'; else DB_RC=$?; fi
[[ "$DB_RC" == 41 ]] || fail 'DB failure should preserve client exit status'
MOCK_EXIT=0
MOCK_OUTPUT=1
db_ping || fail 'db_ping must succeed only when SELECT 1 returns one'
[[ "$(db_escape "O'Reilly\\path")" == "O\\'Reilly\\\\path" ]] || fail 'db_escape must escape quote and backslash'
pass 'DB adapter propagates client failures, pings, and escapes SQL literals'

# Authentication tests use a local password hash and a mocked DB query.
source "$ROOT/lib/core/response.sh"
TEST_PASSWORD='Valid-Password-123'
TEST_HASH="$(printf '%s' "$TEST_PASSWORD" | openssl passwd -6 -salt 0123456789abcdef -stdin)"
TEST_DB_MODE=verify
TEST_DB_FAIL=0
TEST_ADMIN_CREATE_RESULT=1
TEST_ADMIN_SQL_LOG="$TEST_ROOT/admin-setup.sql"
db_escape() {
    local value="${1-}"
    value="${value//\\/\\\\}"
    value="${value//\'/\\\'}"
    printf '%s' "$value"
}
db_query() {
    (( TEST_DB_FAIL == 0 )) || return 1
    printf '1\tadmin\t%s\n' "$TEST_HASH"
}
db_transaction() {
    printf '%s\n' "${1-}" > "$TEST_ADMIN_SQL_LOG"
    (( TEST_DB_FAIL == 0 )) || return 1
    printf '%s\n' "$TEST_ADMIN_CREATE_RESULT"
}
source "$ROOT/lib/core/auth.sh"
verified="$(auth_verify admin "$TEST_PASSWORD")" || fail 'Correct Admin password must verify'
jq -e '.id == 1 and .username == "admin"' >/dev/null <<< "$verified" || fail 'auth_verify JSON contract'
expect_bad_password=0
if auth_verify admin 'Wrong-Password-123' >/dev/null 2>&1; then expect_bad_password=1; fi
[[ "$expect_bad_password" == 0 ]] || fail 'Incorrect password must be rejected'
TEST_DB_FAIL=1
if auth_verify admin "$TEST_PASSWORD" >/dev/null 2>&1; then fail 'Database error must not authenticate'; fi
TEST_DB_FAIL=0
created="$(auth_create_admin admin 'Another-Password-123')" || fail 'First Admin setup should succeed in fake DB'
jq -e '.ok == true and .data.username == "admin"' >/dev/null <<< "$created" || fail 'Admin setup response JSON'
TEST_ADMIN_SQL="$(cat "$TEST_ADMIN_SQL_LOG")"
[[ "$TEST_ADMIN_SQL" == *'GET_LOCK('* && "$TEST_ADMIN_SQL" == *'NOT EXISTS (SELECT id FROM users LIMIT 1)'* && "$TEST_ADMIN_SQL" == *'RELEASE_LOCK('* ]] || fail 'Admin setup must lock and enforce only first account'
[[ "$TEST_ADMIN_SQL" != *'Another-Password-123'* ]] || fail 'Plaintext password must never enter SQL batch'
TEST_ADMIN_CREATE_RESULT=0
if auth_create_admin admin 'Another-Password-123' >/dev/null 2>&1; then fail 'Admin setup must reject a second account'; fi
pass 'Auth verifies password hashes and serializes the single-Admin setup safely'

# Session tests inspect permissions, expiry, and symlink rejection.
export MINI_POS_SESSION_DIR="$TEST_ROOT/sessions"
export MINI_POS_SESSION_TTL=28800
source "$ROOT/lib/core/session.sh"
sid="$(session_create 1 admin)" || fail 'Session creation'
[[ "$sid" =~ ^[a-f0-9]{64}$ ]] || fail 'Session ID must be random 256-bit hex'
case "${OSTYPE:-}" in
    msys*|mingw*|cygwin*)
        [[ -d "$MINI_POS_SESSION_DIR" && -f "$MINI_POS_SESSION_DIR/$sid.session" ]] || fail 'Windows session directory/files must exist'
        printf 'SKIP: NTFS ACL menggantikan pemeriksaan mode POSIX 700/600 pada Git Bash.\n'
        ;;
    *)
        [[ "$(stat -c '%a' "$MINI_POS_SESSION_DIR")" == 700 ]] || fail 'Session directory must be mode 700'
        [[ "$(stat -c '%a' "$MINI_POS_SESSION_DIR/$sid.session")" == 600 ]] || fail 'Session file must be mode 600'
        ;;
esac
session_load "$sid" || fail 'Valid session should load'
[[ "$SESSION_USER_ID" == 1 && "$SESSION_USERNAME" == admin && "${#SESSION_CSRF_TOKEN}" == 64 ]] || fail 'Loaded session fields invalid'
session_destroy "$sid" || fail 'Session destroy'
if session_load "$sid" >/dev/null 2>&1; then fail 'Destroyed session must not load'; fi
expired_id="$(printf 'a%.0s' {1..64})"
printf 'user_id=1\nusername=admin\ncsrf_token=%064d\nexpires_at=1\n' 0 > "$MINI_POS_SESSION_DIR/$expired_id.session"
if session_load "$expired_id" >/dev/null 2>&1; then fail 'Expired session must not load'; fi
[[ ! -e "$MINI_POS_SESSION_DIR/$expired_id.session" ]] || fail 'Expired session file must be removed'
link_id="$(printf 'b%.0s' {1..64})"
if ln -s "$MINI_POS_SESSION_DIR/nonexistent" "$MINI_POS_SESSION_DIR/$link_id.session" 2>/dev/null; then
    if session_load "$link_id" >/dev/null 2>&1; then fail 'Symlink session file must not load'; fi
else
    case "${OSTYPE:-}" in
        msys*|mingw*|cygwin*) printf 'SKIP: Symlink test tidak tersedia pada Windows tanpa dukungan symlink.\n' ;;
        *) fail 'Unable to create symlink for session security test' ;;
    esac
fi
pass 'Session uses random IDs, private permissions where POSIX applies, expiry cleanup, and symlink rejection' 

printf 'PASS: seluruh pengujian terisolasi Core/Auth/Session selesai.\n'
