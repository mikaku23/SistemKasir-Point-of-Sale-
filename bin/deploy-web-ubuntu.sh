#!/usr/bin/env bash
# Safely deploy the local MINI MART source tree to an Apache CGI document root.
set -Eeuo pipefail

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
WEB_ROOT_INPUT="${1:-/var/www/mini-pos}"
DEPLOY_USER="${SUDO_USER:-${USER:-haliq}}"

usage() {
  echo "Usage: bash bin/deploy-web-ubuntu.sh [/var/www/mini-pos]"
  echo "Run this from the source project directory after installing v6.7.1."
}

if [[ "$WEB_ROOT_INPUT" == "-h" || "$WEB_ROOT_INPUT" == "--help" ]]; then usage; exit 0; fi
command -v rsync >/dev/null 2>&1 || { echo 'ERROR: rsync tidak ditemukan; pasang dengan sudo apt install rsync.' >&2; exit 1; }
command -v tar >/dev/null 2>&1 || { echo 'ERROR: tar tidak ditemukan.' >&2; exit 1; }
[[ -f "$SOURCE_DIR/config/database.conf" ]] || {
  echo 'ERROR: config/database.conf pada source tidak ditemukan. Pastikan konfigurasi lokal tersedia.' >&2
  exit 1
}

sudo -v
sudo mkdir -p "$WEB_ROOT_INPUT"
WEB_ROOT="$(cd -- "$WEB_ROOT_INPUT" && pwd -P)"
[[ "$WEB_ROOT" != "$SOURCE_DIR" ]] || { echo 'ERROR: target deployment tidak boleh sama dengan source.' >&2; exit 1; }

umask 077
BACKUP_DIR="$HOME/mini-pos-backups"
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP="$BACKUP_DIR/web_before_v6_7_${STAMP}.tar.gz"

echo "Membuat backup Web GUI sebelumnya: $BACKUP"
sudo tar --exclude='./.git' -czf "$BACKUP" -C "$WEB_ROOT" .
sudo chown "$DEPLOY_USER":"$DEPLOY_USER" "$BACKUP"
chmod 600 "$BACKUP"
[[ -s "$BACKUP" ]] || { echo 'ERROR: backup deployment kosong; dibatalkan.' >&2; exit 1; }

echo "Menyalin MINI MART Web GUI v6.7.1 ke: $WEB_ROOT"
sudo rsync -a --delete \
  --exclude='/.git/' \
  --exclude='/config/database.conf' \
  --exclude='/storage/sessions/***' \
  "$SOURCE_DIR/" "$WEB_ROOT/"

# Keep the deployed database credentials if present; initialize only when absent.
if ! sudo test -f "$WEB_ROOT/config/database.conf"; then
  sudo install -D -o root -g www-data -m 640 \
    "$SOURCE_DIR/config/database.conf" "$WEB_ROOT/config/database.conf"
fi

sudo chown -R "$DEPLOY_USER":www-data "$WEB_ROOT"
sudo find "$WEB_ROOT" -type d -exec chmod 750 {} \;
sudo find "$WEB_ROOT" -type f -exec chmod 640 {} \;
sudo chmod 750 "$WEB_ROOT/cgi-bin/api.cgi"
sudo chmod 750 "$WEB_ROOT/bin/pos.sh" "$WEB_ROOT/bin/setup.sh" \
  "$WEB_ROOT/bin/expire-stock.sh" "$WEB_ROOT/bin/upgrade-db-v3.sh" "$WEB_ROOT/bin/upgrade-db-v5.sh" "$WEB_ROOT/bin/upgrade-db-v6.sh" \
  "$WEB_ROOT/bin/install-ubuntu-source.sh" "$WEB_ROOT/bin/deploy-web-ubuntu.sh"
sudo chmod 640 "$WEB_ROOT/config/database.conf"
sudo install -d -o www-data -g www-data -m 700 "$WEB_ROOT/storage/sessions"

echo 'Memeriksa konfigurasi Apache...'
sudo apachectl configtest
sudo systemctl reload apache2

echo
echo 'DEPLOY WEB GUI MINI MART v6.7.1 BERHASIL.'
echo "Document root : $WEB_ROOT"
echo "Backup        : $BACKUP"
echo 'Konfigurasi database dan sesi yang sudah ada dipertahankan.'
echo 'v6.7.1 branding patch tidak mengubah database maupun logika CLI. Database v6.x yang sudah digunakan tidak perlu dimigrasikan ulang.'
echo 'Buka ulang browser dengan hard refresh (Ctrl+Shift+R).'
