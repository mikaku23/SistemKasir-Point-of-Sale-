#!/bin/bash
# MINI MART scheduled expiry sweep. Safe to call manually or from cron.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/bootstrap.sh"

if ! db_ping; then
    printf 'Database MINI MART tidak dapat dihubungi. Periksa config/database.conf.\n' >&2
    exit 1
fi

ADMIN_ID="$(db_query 'SELECT id FROM users WHERE is_active=1 ORDER BY id LIMIT 1;')"
if [[ ! "$ADMIN_ID" =~ ^[1-9][0-9]*$ ]]; then
    printf 'Tidak ada akun Admin aktif untuk mencatat audit batch expired.\n' >&2
    exit 1
fi

EXPIRED_COUNT="$(inventory_expire_due "$ADMIN_ID")" || {
    printf 'Pembersihan batch expired gagal. Tidak semua batch berhasil direkonsiliasi.\n' >&2
    exit 1
}
printf 'Pemeriksaan expired selesai. Barang dengan batch kedaluwarsa yang diproses: %s.\n' "$EXPIRED_COUNT"
