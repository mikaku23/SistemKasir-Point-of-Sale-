#!/usr/bin/env bash
# MINI POS v6.0 — automatically standardize product, supplier, invoice and batch codes.
# Keeps all existing rows and references. The --apply path is repeat-safe after partial DDL.
set -Eeuo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
DB_NAME='mini_pos'
MODE="${1:---help}"
BACKUP_DIR="${HOME}/mini-pos-backups"

usage() {
  cat <<'HELP'
MINI POS database upgrade helper — v6.0 automatic entity codes

Usage:
  bash bin/upgrade-db-v6.sh --check
  bash bin/upgrade-db-v6.sh --apply

--check inspects the current schema and code formats without changing data.
--apply first makes a complete SQL backup, then incrementally adds/backfills
batch_code and checkout_token, regenerates legacy display codes, and verifies
all unique indexes. It does not drop or recreate any table.

Code formats:
  Product  BRG-YY-NNN       Supplier SUP-YY-NNN
  Invoice  INV-YYMMDD-NNNN-RRR
  Batch    BATCH-NNNN-PPP-SSS-YYMMDD (SSS=000 when no supplier exists)

NNN/N​​NNN are minimum widths, never truncation. Batch PPP/SSS are the last
three digits of the related product/supplier IDs as specified by the project.
HELP
}
case "$MODE" in --check|--apply) ;; -h|--help) usage; exit 0 ;; *) usage >&2; exit 2 ;; esac
for command_name in mysql mysqldump; do
  command -v "$command_name" >/dev/null 2>&1 || { echo "ERROR: ${command_name} belum terpasang." >&2; exit 1; }
done
if [[ "$MODE" == '--apply' && "$EUID" -ne 0 ]]; then sudo -v; fi
SUDO=(); [[ "$EUID" -eq 0 ]] || SUDO=(sudo)
admin() { "${SUDO[@]}" mysql --no-defaults --protocol=SOCKET --ssl-mode=DISABLED "$@"; }
scalar() { admin --batch --skip-column-names --execute="$1" "$DB_NAME"; }

DB_EXISTS="$(admin --batch --skip-column-names --execute="SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='${DB_NAME}'")"
[[ "$DB_EXISTS" == 1 ]] || { echo "ERROR: database ${DB_NAME} tidak ditemukan." >&2; exit 1; }
BASE_COUNT="$(scalar "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_type='BASE TABLE' AND table_name IN ('users','suppliers','products','transactions','transaction_details','inventory_batches')")"
[[ "$BASE_COUNT" == 6 ]] || { echo "ERROR: prasyarat v5 tidak lengkap (${BASE_COUNT}/6 tabel). Jalankan migrasi v3/v5 terlebih dahulu." >&2; exit 1; }

has_column() { scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='$1' AND column_name='$2'"; }
has_index() { scalar "SELECT COUNT(DISTINCT index_name) FROM information_schema.statistics WHERE table_schema='${DB_NAME}' AND table_name='$1' AND index_name='$2'"; }
column_not_null() { scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='$1' AND column_name='$2' AND is_nullable='NO'"; }

read_schema_state() {
  BATCH_COL="$(has_column inventory_batches batch_code)"
  TOKEN_COL="$(has_column transactions checkout_token)"
  BATCH_INDEX="$(has_index inventory_batches uq_inventory_batches_batch_code)"
  TOKEN_INDEX="$(has_index transactions uq_transactions_checkout_token)"
  BATCH_NOT_NULL=0; TOKEN_NOT_NULL=0
  [[ "$BATCH_COL" == 1 ]] && BATCH_NOT_NULL="$(column_not_null inventory_batches batch_code)"
  [[ "$TOKEN_COL" == 1 ]] && TOKEN_NOT_NULL="$(column_not_null transactions checkout_token)"
  PRODUCT_BAD="$(scalar "SELECT COUNT(*) FROM products WHERE BINARY product_code <> BINARY CONCAT('BRG-',DATE_FORMAT(created_at,'%y'),'-',CASE WHEN CHAR_LENGTH(CAST(id AS CHAR))<3 THEN LPAD(CAST(id AS CHAR),3,'0') ELSE CAST(id AS CHAR) END) OR product_code IS NULL OR product_code=''")"
  SUPPLIER_BAD="$(scalar "SELECT COUNT(*) FROM suppliers WHERE BINARY supplier_code <> BINARY CONCAT('SUP-',DATE_FORMAT(created_at,'%y'),'-',CASE WHEN CHAR_LENGTH(CAST(id AS CHAR))<3 THEN LPAD(CAST(id AS CHAR),3,'0') ELSE CAST(id AS CHAR) END) OR supplier_code IS NULL OR supplier_code=''")"
  INVOICE_BAD="$(scalar "SELECT COUNT(*) FROM transactions WHERE invoice_number IS NULL OR BINARY invoice_number NOT REGEXP BINARY CONCAT('^INV-',DATE_FORMAT(created_at,'%y%m%d'),'-',CASE WHEN CHAR_LENGTH(CAST(id AS CHAR))<4 THEN LPAD(CAST(id AS CHAR),4,'0') ELSE CAST(id AS CHAR) END,'-[0-9]{3}$')")"
  SNAPSHOT_BAD="$(scalar "SELECT COUNT(*) FROM transaction_details td JOIN products p ON p.id=td.product_id WHERE BINARY td.product_code_snapshot<>BINARY p.product_code")"
  BATCH_BAD=1
  if [[ "$BATCH_COL" == 1 ]]; then
    BATCH_BAD="$(scalar "SELECT COUNT(*) FROM inventory_batches b WHERE BINARY b.batch_code <> BINARY CONCAT('BATCH-',CASE WHEN CHAR_LENGTH(CAST(b.id AS CHAR))<4 THEN LPAD(CAST(b.id AS CHAR),4,'0') ELSE CAST(b.id AS CHAR) END,'-',RIGHT(CONCAT('000',CAST(b.product_id AS CHAR)),3),'-',CASE WHEN b.supplier_id IS NULL THEN '000' ELSE RIGHT(CONCAT('000',CAST(b.supplier_id AS CHAR)),3) END,'-',DATE_FORMAT(b.received_at,'%y%m%d')) OR b.batch_code IS NULL OR b.batch_code=''")"
  fi
  TOKEN_NULLS=1
  if [[ "$TOKEN_COL" == 1 ]]; then TOKEN_NULLS="$(scalar "SELECT COUNT(*) FROM transactions WHERE checkout_token IS NULL OR checkout_token=''")"; fi
}

read_schema_state
printf 'Database                       : %s\n' "$DB_NAME"
printf 'Tabel dasar v5                 : %s/6\n' "$BASE_COUNT"
printf 'Kolom batch_code               : %s/1 (NOT NULL %s)\n' "$BATCH_COL" "$BATCH_NOT_NULL"
printf 'Kolom checkout_token           : %s/1 (NOT NULL %s)\n' "$TOKEN_COL" "$TOKEN_NOT_NULL"
printf 'Index unik kode batch          : %s/1\n' "$BATCH_INDEX"
printf 'Index unik token checkout      : %s/1\n' "$TOKEN_INDEX"
printf 'Kode barang belum sesuai       : %s\n' "$PRODUCT_BAD"
printf 'Kode supplier belum sesuai     : %s\n' "$SUPPLIER_BAD"
printf 'Invoice belum sesuai           : %s\n' "$INVOICE_BAD"
printf 'Snapshot kode barang lama      : %s\n' "$SNAPSHOT_BAD"
printf 'Kode batch belum sesuai        : %s\n' "$BATCH_BAD"
printf 'Token checkout kosong          : %s\n' "$TOKEN_NULLS"
printf 'Target aplikasi                : MINI POS %s\n' "$(tr -d '\r\n' < "$ROOT_DIR/VERSION")"

if [[ "$MODE" == '--check' ]]; then
  if [[ "$BATCH_COL$TOKEN_COL$BATCH_INDEX$TOKEN_INDEX$BATCH_NOT_NULL$TOKEN_NOT_NULL" == '111111' && "$PRODUCT_BAD$SUPPLIER_BAD$INVOICE_BAD$SNAPSHOT_BAD$BATCH_BAD$TOKEN_NULLS" == '000000' ]]; then
    echo 'STATUS: format kode otomatis v6.0 sudah lengkap.'
  else
    echo 'STATUS: database perlu pembaruan format kode otomatis v6.0.'
    echo 'Jalankan --apply untuk membuat backup dan memperbarui struktur/data kode.'
  fi
  exit 0
fi

umask 077
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP="$BACKUP_DIR/${DB_NAME}_before_v6_codes_${STAMP}.sql"
echo "Membuat backup database: ${BACKUP}"
"${SUDO[@]}" mysqldump --no-defaults --protocol=SOCKET --ssl-mode=DISABLED --single-transaction --routines --triggers --events "$DB_NAME" > "$BACKUP"
[[ -s "$BACKUP" ]] || { echo 'ERROR: backup kosong; migrasi dibatalkan.' >&2; exit 1; }
chmod 600 "$BACKUP"
echo 'Backup berhasil.'

# Add optional columns first; no data is removed.
if [[ "$BATCH_COL" == 0 ]]; then
  admin --database="$DB_NAME" --execute="ALTER TABLE inventory_batches ADD COLUMN batch_code VARCHAR(80) NULL COMMENT 'Generated: BATCH-ID-PRODUCT-SUPPLIER-YYMMDD' AFTER id;"
fi
if [[ "$TOKEN_COL" == 0 ]]; then
  admin --database="$DB_NAME" --execute="ALTER TABLE transactions ADD COLUMN checkout_token CHAR(36) NULL COMMENT 'Unique server-generated checkout verification token' AFTER invoice_number;"
fi

# Backfill token IDs for historical transactions before making the column NOT NULL.
admin --database="$DB_NAME" --execute="UPDATE transactions SET checkout_token=UUID() WHERE checkout_token IS NULL OR checkout_token='';"

# Temporarily move current values out of the final namespaces, avoiding collisions
# with old hand-entered codes that resemble the new format.
admin --database="$DB_NAME" --execute="UPDATE products SET product_code=CONCAT('V6B-',REPLACE(UUID(),'-',''));"
admin --database="$DB_NAME" --execute="UPDATE products SET product_code=CONCAT('BRG-',DATE_FORMAT(created_at,'%y'),'-',CASE WHEN CHAR_LENGTH(CAST(id AS CHAR))<3 THEN LPAD(CAST(id AS CHAR),3,'0') ELSE CAST(id AS CHAR) END);"
admin --database="$DB_NAME" --execute="UPDATE suppliers SET supplier_code=CONCAT('V6S-',REPLACE(UUID(),'-',''));"
admin --database="$DB_NAME" --execute="UPDATE suppliers SET supplier_code=CONCAT('SUP-',DATE_FORMAT(created_at,'%y'),'-',CASE WHEN CHAR_LENGTH(CAST(id AS CHAR))<3 THEN LPAD(CAST(id AS CHAR),3,'0') ELSE CAST(id AS CHAR) END);"
admin --database="$DB_NAME" --execute="UPDATE transactions SET invoice_number=CONCAT('V6I-',REPLACE(UUID(),'-',''));"
admin --database="$DB_NAME" --execute="UPDATE transactions SET invoice_number=CONCAT('INV-',DATE_FORMAT(created_at,'%y%m%d'),'-',CASE WHEN CHAR_LENGTH(CAST(id AS CHAR))<4 THEN LPAD(CAST(id AS CHAR),4,'0') ELSE CAST(id AS CHAR) END,'-',LPAD(MOD(CRC32(CONCAT('MINIPOS-V6:',id,':',DATE_FORMAT(created_at,'%Y%m%d%H%i%s'))),1000),3,'0'));"
admin --database="$DB_NAME" --execute="UPDATE transaction_details td JOIN products p ON p.id=td.product_id SET td.product_code_snapshot=p.product_code;"
admin --database="$DB_NAME" --execute="UPDATE stock_movements sm JOIN transactions t ON t.id=sm.transaction_id SET sm.notes=CONCAT('Penjualan ',t.invoice_number) WHERE sm.movement_type='SALE' AND sm.transaction_id IS NOT NULL AND sm.notes LIKE 'Penjualan %';"
admin --database="$DB_NAME" --execute="UPDATE inventory_batches SET batch_code=CONCAT('V6A-',REPLACE(UUID(),'-',''));"
admin --database="$DB_NAME" --execute="UPDATE inventory_batches b SET b.batch_code=CONCAT('BATCH-',CASE WHEN CHAR_LENGTH(CAST(b.id AS CHAR))<4 THEN LPAD(CAST(b.id AS CHAR),4,'0') ELSE CAST(b.id AS CHAR) END,'-',RIGHT(CONCAT('000',CAST(b.product_id AS CHAR)),3),'-',CASE WHEN b.supplier_id IS NULL THEN '000' ELSE RIGHT(CONCAT('000',CAST(b.supplier_id AS CHAR)),3) END,'-',DATE_FORMAT(b.received_at,'%y%m%d'));"

# Enforce non-null columns only after all existing rows are populated.
admin --database="$DB_NAME" --execute="ALTER TABLE inventory_batches MODIFY batch_code VARCHAR(80) NOT NULL COMMENT 'Generated: BATCH-ID-PRODUCT-SUPPLIER-YYMMDD';"
admin --database="$DB_NAME" --execute="ALTER TABLE transactions MODIFY checkout_token CHAR(36) NOT NULL COMMENT 'Unique server-generated checkout verification token';"

# Ensure unique indexes. Count DISTINCT index_name (composite index rows are not multiple indexes).
BATCH_INDEX="$(has_index inventory_batches uq_inventory_batches_batch_code)"
TOKEN_INDEX="$(has_index transactions uq_transactions_checkout_token)"
if [[ "$BATCH_INDEX" == 0 ]]; then admin --database="$DB_NAME" --execute="ALTER TABLE inventory_batches ADD UNIQUE KEY uq_inventory_batches_batch_code (batch_code);"; fi
if [[ "$TOKEN_INDEX" == 0 ]]; then admin --database="$DB_NAME" --execute="ALTER TABLE transactions ADD UNIQUE KEY uq_transactions_checkout_token (checkout_token);"; fi

read_schema_state
printf '\nVerifikasi akhir: batch_col=%s token_col=%s batch_nn=%s token_nn=%s index=%s/%s bad=%s/%s/%s/%s/%s token_nulls=%s\n' \
  "$BATCH_COL" "$TOKEN_COL" "$BATCH_NOT_NULL" "$TOKEN_NOT_NULL" "$BATCH_INDEX" "$TOKEN_INDEX" \
  "$PRODUCT_BAD" "$SUPPLIER_BAD" "$INVOICE_BAD" "$SNAPSHOT_BAD" "$BATCH_BAD" "$TOKEN_NULLS"
[[ "$BATCH_COL$TOKEN_COL$BATCH_INDEX$TOKEN_INDEX$BATCH_NOT_NULL$TOKEN_NOT_NULL" == '111111' && "$PRODUCT_BAD$SUPPLIER_BAD$INVOICE_BAD$SNAPSHOT_BAD$BATCH_BAD$TOKEN_NULLS" == '000000' ]] || {
  echo 'ERROR: verifikasi belum lengkap. Backup tersedia; jangan hapus data atau mengulang SQL manual.' >&2
  exit 4
}
echo 'STATUS: format kode otomatis v6.0 berhasil diterapkan dan diverifikasi.'
echo "Backup: ${BACKUP}"
