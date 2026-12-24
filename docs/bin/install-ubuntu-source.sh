#!/usr/bin/env bash
# Replace an existing local MINI MART source tree while preserving DB config,
# sessions, and the .git directory. A dated source backup is created first.
set -Eeuo pipefail

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TARGET_INPUT="${1:-}"

usage() {
    echo "Usage: bash bin/install-ubuntu-source.sh /home/USER/SistemKasir-Point-of-Sale"
    echo 'Run this script from an extracted MINI_MART_v6.7.1_UBUNTU_FINAL package.'
}

if [[ -z "$TARGET_INPUT" ]]; then
    usage >&2
    exit 2
fi

command -v rsync >/dev/null 2>&1 || { echo 'ERROR: rsync belum terpasang. Jalankan: sudo apt install rsync' >&2; exit 1; }
command -v tar >/dev/null 2>&1 || { echo 'ERROR: tar tidak ditemukan.' >&2; exit 1; }

mkdir -p "$TARGET_INPUT"
TARGET_DIR="$(cd -- "$TARGET_INPUT" && pwd -P)"
if [[ "$TARGET_DIR" == "$SOURCE_DIR" ]]; then
    echo 'ERROR: folder sumber ZIP dan folder target sama. Ekstrak ZIP ke folder sementara terlebih dahulu.' >&2
    exit 1
fi
if [[ ! -f "$TARGET_DIR/config/database.conf" ]]; then
    echo "ERROR: $TARGET_DIR/config/database.conf tidak ditemukan." >&2
    echo 'Pulihkan config/database.conf dari backup lama sebelum memasang source v6.7.1.' >&2
    exit 1
fi

umask 077
BACKUP_DIR="${HOME}/mini-pos-backups"
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
STAMP="$(date +%Y%m%d_%H%M%S)"
SOURCE_BACKUP="$BACKUP_DIR/source_before_v6_7_${STAMP}.tar.gz"

echo "Membuat backup source lama: $SOURCE_BACKUP"
tar --exclude='./.git' -czf "$SOURCE_BACKUP" -C "$TARGET_DIR" .
[[ -s "$SOURCE_BACKUP" ]] || { echo 'ERROR: backup source kosong; instalasi dibatalkan.' >&2; exit 1; }
chmod 600 "$SOURCE_BACKUP"

# Keep the user's private config, active sessions, and Git repository.
rsync -a --delete \
    --exclude='/.git/' \
    --exclude='/config/database.conf' \
    --exclude='/storage/sessions/***' \
    "$SOURCE_DIR/" "$TARGET_DIR/"

mkdir -p "$TARGET_DIR/storage/sessions"
chmod 700 "$TARGET_DIR/storage/sessions"
chmod 600 "$TARGET_DIR/config/database.conf"
chmod +x "$TARGET_DIR/bin/pos.sh" "$TARGET_DIR/bin/setup.sh" \
    "$TARGET_DIR/bin/expire-stock.sh" "$TARGET_DIR/bin/upgrade-db-v3.sh" "$TARGET_DIR/bin/upgrade-db-v5.sh" "$TARGET_DIR/bin/upgrade-db-v6.sh" \
    "$TARGET_DIR/bin/install-ubuntu-source.sh" "$TARGET_DIR/bin/deploy-web-ubuntu.sh" "$TARGET_DIR/cgi-bin/api.cgi"

echo
echo 'SOURCE MINI MART v6.7.1 BERHASIL DIPASANG.'
echo "Folder proyek : $TARGET_DIR"
echo "Backup source : $SOURCE_BACKUP"
echo 'config/database.conf, storage/sessions, dan .git dipertahankan.'
echo
echo 'Langkah berikutnya:'
echo "  cd '$TARGET_DIR'"
echo '  bash tests/smoke.sh'
echo '  bash bin/deploy-web-ubuntu.sh /var/www/mini-pos'
echo 'Database: v6.7.1 branding patch tidak mengubah schema atau logika CLI. Database v6.x yang sudah digunakan tidak perlu migrasi ulang.'
echo 'Jika database belum pernah dimigrasikan ke format kode v6.0, baca docs/UBUNTU_UPGRADE_V6.md dan jalankan helper hanya bila --check menyatakan perlu.'
