#!/usr/bin/env bash
# Safely upgrade an existing MINI MART database to the schema required by v3.0.
# Uses local MariaDB administrator access over Unix socket, as on Ubuntu.
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
DB_NAME="mini_pos"
MIGRATION_V1="$ROOT_DIR/database/migrations/20261202_add_costing_and_operating_expenses.sql"
MIGRATION_V2="$ROOT_DIR/database/migrations/20261217_add_batches_tax_promotions.sql"
BACKUP_DIR="${HOME}/mini-pos-backups"
MODE="${1:---help}"

usage() {
    cat <<'EOF'
MINI MART database upgrade helper (v3.0)

Usage:
  bash bin/upgrade-db-v3.sh --check   Inspect database only; do not modify it.
  bash bin/upgrade-db-v3.sh --apply   Back up database, then apply missing migrations.

The helper detects the existing schema and applies, in order:
  1) v1 costing + operating expenses (if completely absent)
  2) v2 batches + tax + promotions (if completely absent)

It never imports schema.sql or seed.sql into an existing database. If a migration
is only partially present, the helper stops and does not attempt an unsafe rerun.
EOF
}

case "$MODE" in
    --check|--apply) ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac

for command_name in mariadb mariadb-dump; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        printf 'ERROR: perintah %s tidak ditemukan. Pasang mariadb-client terlebih dahulu.\n' "$command_name" >&2
        exit 1
    fi
done

if [[ "$MODE" == "--apply" ]]; then
    if [[ "$EUID" -ne 0 ]]; then
        command -v sudo >/dev/null 2>&1 || { echo 'ERROR: sudo tidak ditemukan.' >&2; exit 1; }
        sudo -v
    fi
fi

SUDO=()
if [[ "$EUID" -ne 0 ]]; then
    SUDO=(sudo)
fi

admin() {
    "${SUDO[@]}" mariadb --no-defaults --protocol=SOCKET --disable-ssl "$@"
}

scalar() {
    admin --batch --skip-column-names --execute="$1" "$DB_NAME"
}

# Ensure the DB and original base tables exist before any migration decision.
DB_EXISTS="$(admin --batch --skip-column-names --execute="SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='${DB_NAME}'")"
if [[ "$DB_EXISTS" != "1" ]]; then
    echo "ERROR: database ${DB_NAME} tidak ditemukan. Tidak ada perubahan dilakukan." >&2
    exit 1
fi

BASE_COUNT="$(scalar "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_type='BASE TABLE' AND table_name IN ('users','products','transactions','transaction_details','stock_movements')")"
if [[ "$BASE_COUNT" != "5" ]]; then
    printf 'ERROR: tabel dasar MINI MART tidak lengkap (%s/5). Tidak ada migrasi dijalankan.\n' "$BASE_COUNT" >&2
    exit 1
fi

V1_COUNT="$(scalar "SELECT
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='products' AND column_name='average_cost') +
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='transaction_details' AND column_name='unit_cost_snapshot') +
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='transaction_details' AND column_name='cost_subtotal') +
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='stock_movements' AND column_name='unit_cost_snapshot') +
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='stock_movements' AND column_name='cost_total') +
 (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='operating_expenses' AND table_type='BASE TABLE')")"

V2_COUNT="$(scalar "SELECT
 (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name IN ('tax_settings','product_promotions','inventory_batches','stock_movement_batch_details') AND table_type='BASE TABLE') +
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='transactions' AND column_name IN ('subtotal','discount_total','tax_setting_id','tax_percent_snapshot','tax_amount')) +
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='transaction_details' AND column_name IN ('original_unit_price','promo_id','promo_percent_snapshot','discount_subtotal')) +
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='stock_movements' AND column_name='movement_type' AND column_type LIKE '%EXPIRED%') +
 (SELECT COUNT(*) FROM information_schema.referential_constraints WHERE constraint_schema='${DB_NAME}' AND constraint_name IN ('fk_promotions_product','fk_inventory_batches_product','fk_inventory_batches_user','fk_movement_batch_detail_movement','fk_movement_batch_detail_batch','fk_transactions_tax_setting','fk_transaction_details_promo'))")"

V1_EXPECTED=6
V2_EXPECTED=21

printf 'Database            : %s\n' "$DB_NAME"
printf 'Tabel dasar         : %s/5\n' "$BASE_COUNT"
printf 'Komponen costing v1 : %s/%s\n' "$V1_COUNT" "$V1_EXPECTED"
printf 'Komponen batch v2   : %s/%s\n' "$V2_COUNT" "$V2_EXPECTED"
printf 'Target aplikasi     : MINI MART %s\n' "$(tr -d '\r\n' < "$ROOT_DIR/VERSION" 2>/dev/null || echo '3.0.0')"

if [[ "$V1_COUNT" != "0" && "$V1_COUNT" != "$V1_EXPECTED" ]]; then
    echo 'ERROR: struktur migrasi v1 terdeteksi sebagian. Helper berhenti untuk mencegah ALTER TABLE berulang.' >&2
    echo 'Periksa kolom average_cost, unit_cost_snapshot, cost_subtotal, cost_total, dan tabel operating_expenses.' >&2
    exit 3
fi

if [[ "$V1_COUNT" == "0" && "$V2_COUNT" != "0" ]]; then
    echo 'ERROR: komponen v2 ditemukan tetapi prasyarat costing v1 tidak lengkap. Periksa database secara manual.' >&2
    exit 3
fi

if [[ "$V2_COUNT" != "0" && "$V2_COUNT" != "$V2_EXPECTED" ]]; then
    echo 'ERROR: struktur migrasi v2 terdeteksi sebagian. Helper berhenti untuk mencegah migrasi ALTER berulang.' >&2
    echo 'Jangan jalankan file migrasi v2 secara manual sebelum kondisi parsial ini diperiksa.' >&2
    exit 3
fi

NEED_V1=0
NEED_V2=0
[[ "$V1_COUNT" == "$V1_EXPECTED" ]] || NEED_V1=1
[[ "$V2_COUNT" == "$V2_EXPECTED" ]] || NEED_V2=1

if [[ "$NEED_V1" == "0" && "$NEED_V2" == "0" ]]; then
    echo 'STATUS: database sudah memiliki struktur v2 yang dibutuhkan MINI MART v3.0.'
    echo 'Tidak ada migrasi yang perlu dijalankan.'
    exit 0
fi

if [[ "$MODE" == "--check" ]]; then
    echo 'STATUS: database belum lengkap untuk MINI MART v3.0.'
    [[ "$NEED_V1" == "0" ]] || echo 'Perlu: migrasi v1 costing + operating expenses.'
    [[ "$NEED_V2" == "0" ]] || echo 'Perlu: migrasi v2 batch + pajak + promosi.'
    echo 'Jalankan dengan --apply untuk membuat backup dan menerapkan migrasi yang hilang.'
    exit 0
fi

[[ -f "$MIGRATION_V1" ]] || { echo "ERROR: file migrasi tidak ditemukan: $MIGRATION_V1" >&2; exit 1; }
[[ -f "$MIGRATION_V2" ]] || { echo "ERROR: file migrasi tidak ditemukan: $MIGRATION_V2" >&2; exit 1; }

umask 077
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_FILE="$BACKUP_DIR/${DB_NAME}_before_v3_upgrade_${STAMP}.sql"

echo
echo "Membuat backup database: $BACKUP_FILE"
"${SUDO[@]}" mariadb-dump --no-defaults --protocol=SOCKET --disable-ssl \
    --single-transaction --routines --triggers --events "$DB_NAME" > "$BACKUP_FILE"
if [[ ! -s "$BACKUP_FILE" ]]; then
    echo 'ERROR: backup kosong. Migrasi dibatalkan.' >&2
    exit 1
fi
chmod 600 "$BACKUP_FILE"
echo 'Backup berhasil dibuat.'

if [[ "$NEED_V1" == "1" ]]; then
    echo
echo 'Menerapkan migrasi v1: costing + operating expenses...'
    admin < "$MIGRATION_V1"
    V1_AFTER="$(scalar "SELECT
     (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='products' AND column_name='average_cost') +
     (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='transaction_details' AND column_name='unit_cost_snapshot') +
     (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='transaction_details' AND column_name='cost_subtotal') +
     (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='stock_movements' AND column_name='unit_cost_snapshot') +
     (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='stock_movements' AND column_name='cost_total') +
     (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='operating_expenses' AND table_type='BASE TABLE')")"
    [[ "$V1_AFTER" == "$V1_EXPECTED" ]] || { echo 'ERROR: verifikasi migrasi v1 gagal. Jangan jalankan ulang; periksa database dan backup.' >&2; exit 4; }
    echo 'Migrasi v1 berhasil diverifikasi.'
fi

# Re-check v2 before executing the non-idempotent ALTER statements.
V2_AFTER_PRE="$(scalar "SELECT
 (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name IN ('tax_settings','product_promotions','inventory_batches','stock_movement_batch_details') AND table_type='BASE TABLE') +
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='transactions' AND column_name IN ('subtotal','discount_total','tax_setting_id','tax_percent_snapshot','tax_amount')) +
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='transaction_details' AND column_name IN ('original_unit_price','promo_id','promo_percent_snapshot','discount_subtotal')) +
 (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='stock_movements' AND column_name='movement_type' AND column_type LIKE '%EXPIRED%') +
 (SELECT COUNT(*) FROM information_schema.referential_constraints WHERE constraint_schema='${DB_NAME}' AND constraint_name IN ('fk_promotions_product','fk_inventory_batches_product','fk_inventory_batches_user','fk_movement_batch_detail_movement','fk_movement_batch_detail_batch','fk_transactions_tax_setting','fk_transaction_details_promo'))")"

if [[ "$V2_AFTER_PRE" == "0" ]]; then
    echo
echo 'Menerapkan migrasi v2: batch + pajak + promosi...'
    admin < "$MIGRATION_V2"
    V2_AFTER="$(scalar "SELECT
     (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name IN ('tax_settings','product_promotions','inventory_batches','stock_movement_batch_details') AND table_type='BASE TABLE') +
     (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='transactions' AND column_name IN ('subtotal','discount_total','tax_setting_id','tax_percent_snapshot','tax_amount')) +
     (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='transaction_details' AND column_name IN ('original_unit_price','promo_id','promo_percent_snapshot','discount_subtotal')) +
     (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='stock_movements' AND column_name='movement_type' AND column_type LIKE '%EXPIRED%') +
     (SELECT COUNT(*) FROM information_schema.referential_constraints WHERE constraint_schema='${DB_NAME}' AND constraint_name IN ('fk_promotions_product','fk_inventory_batches_product','fk_inventory_batches_user','fk_movement_batch_detail_movement','fk_movement_batch_detail_batch','fk_transactions_tax_setting','fk_transaction_details_promo'))")"
    [[ "$V2_AFTER" == "$V2_EXPECTED" ]] || { echo 'ERROR: verifikasi migrasi v2 gagal. Jangan jalankan ulang; periksa database dan backup.' >&2; exit 4; }
    echo 'Migrasi v2 berhasil diverifikasi.'
elif [[ "$V2_AFTER_PRE" == "$V2_EXPECTED" ]]; then
    echo 'Migrasi v2 sudah lengkap; dilewati.'
else
    echo 'ERROR: struktur v2 berubah menjadi kondisi parsial. Helper berhenti; jangan rerun migrasi.' >&2
    exit 4
fi

echo
echo '=== Produk dengan stok positif yang perlu pemeriksaan batch/HPP ==='
admin --table --execute="SELECT id, product_code, name, stock, average_cost FROM products WHERE stock > 0 AND average_cost IS NULL ORDER BY id" "$DB_NAME"
echo
echo 'SELESAI: struktur database untuk MINI MART v3.0 telah diverifikasi.'
echo "Backup: $BACKUP_FILE"
echo 'Catatan: valuasi stok lama harus dilakukan lewat menu Pengelolaan Stok → Valuasi saldo stok lama. Jangan menebak modal atau tanggal kedaluwarsa.'
