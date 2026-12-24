#!/usr/bin/env bash
# Safely add supplier master data and supplier traceability to existing MINI MART v4.x DB.
set -Eeuo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
DB_NAME='mini_pos'
MODE="${1:---help}"
BACKUP_DIR="${HOME}/mini-pos-backups"

usage() {
  cat <<'HELP'
MINI MART database upgrade helper (v5.0 — Supplier)

Usage:
  bash bin/upgrade-db-v5.sh --check   Inspect supplier schema without changes.
  bash bin/upgrade-db-v5.sh --apply   Back up DB, then add missing supplier schema.

Existing inventory batches remain unchanged and receive supplier_id = NULL.
All NEW stock-in (IN) operations require an active supplier. Adjustment/opening
valuation batches may keep supplier_id NULL. Supplier deletion is soft-delete.
HELP
}
case "$MODE" in --check|--apply) ;; -h|--help) usage; exit 0 ;; *) usage >&2; exit 2 ;; esac
for command_name in mariadb mariadb-dump; do command -v "$command_name" >/dev/null 2>&1 || { echo "ERROR: $command_name belum terpasang." >&2; exit 1; }; done
if [[ "$MODE" == '--apply' && "$EUID" -ne 0 ]]; then sudo -v; fi
SUDO=(); [[ "$EUID" -eq 0 ]] || SUDO=(sudo)
admin() { "${SUDO[@]}" mariadb --no-defaults --protocol=SOCKET --disable-ssl "$@"; }
scalar() { admin --batch --skip-column-names --execute="$1" "$DB_NAME"; }
DB_EXISTS="$(admin --batch --skip-column-names --execute="SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='${DB_NAME}'")"
[[ "$DB_EXISTS" == 1 ]] || { echo "ERROR: database $DB_NAME tidak ditemukan." >&2; exit 1; }
BASE_COUNT="$(scalar "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_type='BASE TABLE' AND table_name IN ('users','products','transactions','transaction_details','stock_movements','inventory_batches','stock_movement_batch_details')")"
[[ "$BASE_COUNT" == 7 ]] || { echo "ERROR: prasyarat skema v3.0 tidak lengkap (${BASE_COUNT}/7 tabel). Jalankan upgrade-db-v3.sh terlebih dahulu." >&2; exit 1; }
SUPPLIER_TABLE="$(scalar "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='suppliers' AND table_type='BASE TABLE'")"
SUPPLIER_COL="$(scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='inventory_batches' AND column_name='supplier_id'")"
# information_schema.statistics has one row per indexed column; this composite index has two rows.
# Count distinct index names so a valid (supplier_id, received_at) index is reported as 1/1.
SUPPLIER_INDEX="$(scalar "SELECT COUNT(DISTINCT index_name) FROM information_schema.statistics WHERE table_schema='${DB_NAME}' AND table_name='inventory_batches' AND index_name='idx_inventory_batches_supplier'")"
SUPPLIER_FK="$(scalar "SELECT COUNT(*) FROM information_schema.referential_constraints WHERE constraint_schema='${DB_NAME}' AND table_name='inventory_batches' AND constraint_name='fk_inventory_batches_supplier'")"
COMPONENTS=$((SUPPLIER_TABLE + SUPPLIER_COL + SUPPLIER_INDEX + SUPPLIER_FK))
printf 'Database                 : %s\n' "$DB_NAME"
printf 'Tabel dasar v3           : %s/7\n' "$BASE_COUNT"
printf 'Tabel suppliers           : %s/1\n' "$SUPPLIER_TABLE"
printf 'Kolom inventory_batches   : %s/1\n' "$SUPPLIER_COL"
printf 'Index supplier batch      : %s/1\n' "$SUPPLIER_INDEX"
printf 'Foreign key supplier      : %s/1\n' "$SUPPLIER_FK"
printf 'Target aplikasi           : MINI MART %s\n' "$(tr -d '\r\n' < "$ROOT_DIR/VERSION")"
if [[ "$COMPONENTS" == 4 ]]; then echo 'STATUS: struktur supplier v5.0 sudah lengkap.'; exit 0; fi
if [[ "$MODE" == '--check' ]]; then echo 'STATUS: struktur supplier v5.0 belum lengkap.'; echo 'Jalankan --apply untuk backup dan menerapkan komponen yang belum ada.'; exit 0; fi

umask 077; mkdir -p "$BACKUP_DIR"; chmod 700 "$BACKUP_DIR"
STAMP="$(date +%Y%m%d_%H%M%S)"; BACKUP="$BACKUP_DIR/${DB_NAME}_before_v5_supplier_${STAMP}.sql"
echo "Membuat backup database: $BACKUP"
"${SUDO[@]}" mariadb-dump --no-defaults --protocol=SOCKET --disable-ssl --single-transaction --routines --triggers --events "$DB_NAME" > "$BACKUP"
[[ -s "$BACKUP" ]] || { echo 'ERROR: backup kosong; migrasi dibatalkan.' >&2; exit 1; }
chmod 600 "$BACKUP"; echo 'Backup berhasil.'

if [[ "$SUPPLIER_TABLE" == 0 ]]; then
  admin --database="$DB_NAME" --execute="CREATE TABLE suppliers (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    supplier_code VARCHAR(40) NOT NULL,
    name VARCHAR(120) NOT NULL,
    contact_person VARCHAR(100) NULL,
    phone VARCHAR(40) NULL,
    email VARCHAR(120) NULL,
    address VARCHAR(255) NULL,
    notes VARCHAR(255) NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id), UNIQUE KEY uq_suppliers_code (supplier_code),
    KEY idx_suppliers_name (name), KEY idx_suppliers_active (is_active, name)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;"
fi
if [[ "$SUPPLIER_COL" == 0 ]]; then
  admin --database="$DB_NAME" --execute='ALTER TABLE inventory_batches ADD COLUMN supplier_id BIGINT UNSIGNED NULL COMMENT "NULL for legacy/opening/adjustment batches" AFTER received_by;'
fi
if [[ "$SUPPLIER_INDEX" == 0 ]]; then
  admin --database="$DB_NAME" --execute='ALTER TABLE inventory_batches ADD KEY idx_inventory_batches_supplier (supplier_id, received_at);'
fi
if [[ "$SUPPLIER_FK" == 0 ]]; then
  admin --database="$DB_NAME" --execute='ALTER TABLE inventory_batches ADD CONSTRAINT fk_inventory_batches_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers(id) ON UPDATE CASCADE ON DELETE RESTRICT;'
fi

# If table was created from migration SQL, it also includes the batch column and FK.
SUPPLIER_TABLE_AFTER="$(scalar "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='suppliers' AND table_type='BASE TABLE'")"
SUPPLIER_COL_AFTER="$(scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='inventory_batches' AND column_name='supplier_id'")"
SUPPLIER_INDEX_AFTER="$(scalar "SELECT COUNT(DISTINCT index_name) FROM information_schema.statistics WHERE table_schema='${DB_NAME}' AND table_name='inventory_batches' AND index_name='idx_inventory_batches_supplier'")"
SUPPLIER_FK_AFTER="$(scalar "SELECT COUNT(*) FROM information_schema.referential_constraints WHERE constraint_schema='${DB_NAME}' AND table_name='inventory_batches' AND constraint_name='fk_inventory_batches_supplier'")"
[[ "$SUPPLIER_TABLE_AFTER$SUPPLIER_COL_AFTER$SUPPLIER_INDEX_AFTER$SUPPLIER_FK_AFTER" == '1111' ]] || { echo 'ERROR: verifikasi supplier tidak lengkap. Jangan ulangi migrasi secara manual.' >&2; exit 4; }
echo 'Migrasi supplier berhasil diverifikasi.'
echo "Backup: $BACKUP"
echo 'Batch historis tetap NULL supplier_id; tidak ada supplier yang ditebak.'
echo 'Stok masuk baru (IN) sekarang wajib memilih supplier aktif.'
