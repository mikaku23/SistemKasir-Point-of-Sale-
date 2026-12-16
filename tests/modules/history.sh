
#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/lib/bootstrap.sh"

pass() {
    printf 'PASS: %s\n' "$1"
}

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

# Memeriksa fungsi History.
declare -F history_list >/dev/null || fail "history_list tidak tersedia"
declare -F history_detail >/dev/null || fail "history_detail tidak tersedia"
pass "Fungsi History berhasil dimuat"

# Memeriksa daftar transaksi.
result="$(history_list)" || fail "history_list gagal dijalankan"

jq -e 'type == "array"' <<< "$result" >/dev/null \
    || fail "Hasil history_list bukan JSON array"

pass "Daftar transaksi menghasilkan JSON valid"

# Memeriksa detail transaksi yang tidak ditemukan.
result="$(history_detail 999999)" \
    || fail "history_detail gagal dijalankan"

[[ "$result" == "{}" ]] \
    || fail "Detail transaksi tidak ditemukan seharusnya {}"

pass "ID transaksi tidak ditemukan ditangani dengan benar"

# Memeriksa tanggal tidak valid.
if history_list 2026-02-31 2026-02-31 >/dev/null 2>&1; then
    fail "Tanggal tidak valid seharusnya ditolak"
fi

pass "Tanggal kalender tidak valid ditolak"

# Memeriksa rentang tanggal terbalik.
if history_list 2026-12-20 2026-12-15 >/dev/null 2>&1; then
    fail "Rentang tanggal terbalik seharusnya ditolak"
fi

pass "Rentang tanggal terbalik ditolak"

printf '\nSemua pengujian History berhasil.\n'
