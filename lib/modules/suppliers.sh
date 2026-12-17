#!/bin/bash
# MINI POS v5.0 — Supplier master data. All business rules remain in Bash.
[[ "${_MINI_POS_SUPPLIERS_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_SUPPLIERS_LOADED=1

supplier__error() { printf 'suppliers: %s\n' "$1" >&2; }
supplier__require_db() {
    declare -F db_query >/dev/null 2>&1 || { supplier__error 'db_query() belum tersedia. Muat lib/bootstrap.sh terlebih dahulu.'; return 1; }
    declare -F db_escape >/dev/null 2>&1 || { supplier__error 'db_escape() belum tersedia di lib/core/db.sh.'; return 1; }
}
supplier__uint() {
    local value="${1-}"
    [[ "$value" =~ ^[0-9]+$ ]] || return 1
    value="${value#"${value%%[!0]*}"}"; [[ -n "$value" ]] || value=0
    (( ${#value} <= 19 )) || return 1
    printf '%s' "$value"
}
supplier__text() {
    local label="$1" value="${2-}" max="$3" required="${4:-0}"
    value="${value//$'\r'/ }"; value="${value//$'\n'/ }"
    [[ ! "$value" =~ [[:cntrl:]] ]] || { supplier__error "$label mengandung karakter kontrol."; return 1; }
    (( ${#value} <= max )) || { supplier__error "$label maksimal ${max} karakter."; return 1; }
    if [[ "$required" == 1 && -z "${value//[[:space:]]/}" ]]; then supplier__error "$label wajib diisi."; return 1; fi
    printf '%s' "$value"
}
supplier__sql_text() {
    local value="${1-}"
    if [[ -z "$value" ]]; then printf 'NULL'; else value="$(db_escape "$value")" || return 1; printf "'%s'" "$value"; fi
}
supplier__check_code() {
    local code="$1" exclude="${2:-0}" result
    result="$(db_query "SELECT COUNT(*) FROM suppliers WHERE supplier_code='${code}' AND id<>${exclude};")" || return 2
    [[ "$result" =~ ^[0-9]+$ ]] || return 2
    (( result == 0 ))
}

# supplier_list [active|inactive|all] [search]
supplier_list() {
    supplier__require_db || return 2
    (( $# <= 2 )) || { supplier__error 'supplier_list [active|inactive|all] [search]'; return 1; }
    local status="${1:-active}" search="${2-}" status_sql='' search_sql='' escaped result
    case "$status" in active) status_sql=' AND s.is_active=1' ;; inactive) status_sql=' AND s.is_active=0' ;; all) ;; *) supplier__error 'status harus active, inactive, atau all.'; return 1 ;; esac
    if [[ -n "$search" ]]; then
        search="$(supplier__text 'Pencarian' "$search" 120 0)" || return 1
        escaped="$(db_escape "$search")" || return 2
        search_sql=" AND (LOCATE('${escaped}',s.supplier_code)>0 OR LOCATE('${escaped}',s.name)>0 OR LOCATE('${escaped}',COALESCE(s.phone,''))>0)"
    fi
    result="$(db_query "SELECT COALESCE(JSON_ARRAYAGG(JSON_OBJECT(
      'id',s.id,'supplier_code',s.supplier_code,'name',s.name,'contact_person',s.contact_person,
      'phone',s.phone,'email',s.email,'address',s.address,'notes',s.notes,'is_active',s.is_active,
      'batch_count',(SELECT COUNT(*) FROM inventory_batches b WHERE b.supplier_id=s.id),
      'received_units',(SELECT COALESCE(SUM(b.quantity_received),0) FROM inventory_batches b WHERE b.supplier_id=s.id),
      'remaining_units',(SELECT COALESCE(SUM(b.quantity_remaining),0) FROM inventory_batches b WHERE b.supplier_id=s.id),
      'purchase_value',(SELECT COALESCE(ROUND(SUM(b.quantity_received*b.unit_cost),0),0) FROM inventory_batches b WHERE b.supplier_id=s.id),
      'created_at',s.created_at,'updated_at',s.updated_at
    )),JSON_ARRAY()) FROM (
      SELECT * FROM suppliers s WHERE 1=1${status_sql}${search_sql} ORDER BY s.name,s.id
    ) s;")" || { supplier__error 'gagal memuat daftar supplier.'; return 2; }
    printf '%s\n' "${result:-[]}"
}

# supplier_detail ID
supplier_detail() {
    supplier__require_db || return 2
    (( $# == 1 )) || { supplier__error 'supplier_detail <id>'; return 1; }
    local id result
    id="$(supplier__uint "$1")" || { supplier__error 'ID supplier tidak valid.'; return 1; }
    (( id > 0 )) || { supplier__error 'ID supplier harus lebih besar dari nol.'; return 1; }
    result="$(db_query "SELECT JSON_OBJECT('id',s.id,'supplier_code',s.supplier_code,'name',s.name,'contact_person',s.contact_person,
      'phone',s.phone,'email',s.email,'address',s.address,'notes',s.notes,'is_active',s.is_active,
      'batch_count',(SELECT COUNT(*) FROM inventory_batches b WHERE b.supplier_id=s.id),
      'received_units',(SELECT COALESCE(SUM(b.quantity_received),0) FROM inventory_batches b WHERE b.supplier_id=s.id),
      'remaining_units',(SELECT COALESCE(SUM(b.quantity_remaining),0) FROM inventory_batches b WHERE b.supplier_id=s.id),
      'purchase_value',(SELECT COALESCE(ROUND(SUM(b.quantity_received*b.unit_cost),0),0) FROM inventory_batches b WHERE b.supplier_id=s.id),
      'recent_receipts',COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('batch_id',r.id,'batch_code',r.batch_code,'product_code',r.product_code,'product_name',r.product_name,
        'quantity_received',r.quantity_received,'quantity_remaining',r.quantity_remaining,'unit_cost',CAST(r.unit_cost AS CHAR),
        'purchase_value',r.purchase_value,'received_at',r.received_at,'expires_on',r.expires_on)) FROM (
        SELECT b.id,b.batch_code,p.product_code,p.name AS product_name,b.quantity_received,b.quantity_remaining,b.unit_cost,
          ROUND(b.quantity_received*b.unit_cost,0) AS purchase_value,b.received_at,b.expires_on
        FROM inventory_batches b JOIN products p ON p.id=b.product_id WHERE b.supplier_id=${id} ORDER BY b.received_at DESC,b.id DESC LIMIT 10
      ) r),JSON_ARRAY()),'created_at',s.created_at,'updated_at',s.updated_at)
      FROM suppliers s WHERE s.id=${id} LIMIT 1;")" || { supplier__error 'gagal membaca detail supplier.'; return 2; }
    [[ -n "$result" ]] || { supplier__error 'supplier tidak ditemukan.'; return 3; }
    printf '%s\n' "$result"
}

# supplier_create NAME CONTACT PHONE EMAIL ADDRESS NOTES; SUP-YY-NNN is generated.
supplier_create() {
    supplier__require_db || return 2
    (( $# == 6 )) || { supplier__error 'supplier_create <nama> <kontak> <telepon> <email> <alamat> <catatan>'; return 1; }
    local name contact phone email address notes name_sql contact_sql phone_sql email_sql address_sql notes_sql result
    name="$(supplier__text 'Nama supplier' "$1" 120 1)" || return 1
    contact="$(supplier__text 'Nama kontak' "$2" 100 0)" || return 1
    phone="$(supplier__text 'Telepon' "$3" 40 0)" || return 1
    email="$(supplier__text 'Email' "$4" 120 0)" || return 1
    address="$(supplier__text 'Alamat' "$5" 255 0)" || return 1
    notes="$(supplier__text 'Catatan' "$6" 255 0)" || return 1
    [[ -z "$email" || "$email" =~ ^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$ ]] || { supplier__error 'Format email supplier tidak valid.'; return 1; }
    name_sql="$(db_escape "$name")" || return 2
    contact_sql="$(supplier__sql_text "$contact")" || return 2
    phone_sql="$(supplier__sql_text "$phone")" || return 2
    email_sql="$(supplier__sql_text "$email")" || return 2
    address_sql="$(supplier__sql_text "$address")" || return 2
    notes_sql="$(supplier__sql_text "$notes")" || return 2
    declare -F db_transaction >/dev/null 2>&1 || { supplier__error 'db_transaction() belum tersedia di lib/core/db.sh.'; return 2; }
    result="$(db_transaction "INSERT INTO suppliers(supplier_code,name,contact_person,phone,email,address,notes,is_active)
VALUES(CONCAT('TMP-SUP-',REPLACE(UUID(),'-','')),'${name_sql}',${contact_sql},${phone_sql},${email_sql},${address_sql},${notes_sql},1);
SET @mp_supplier_id=LAST_INSERT_ID();
UPDATE suppliers SET supplier_code=CONCAT('SUP-',DATE_FORMAT(created_at,'%y'),'-',
  CASE WHEN CHAR_LENGTH(CAST(id AS CHAR))<3 THEN LPAD(CAST(id AS CHAR),3,'0') ELSE CAST(id AS CHAR) END)
WHERE id=@mp_supplier_id;
SELECT JSON_OBJECT('id',id,'supplier_code',supplier_code,'name',name,'contact_person',contact_person,'phone',phone,'email',email,'address',address,'notes',notes,'is_active',is_active,'batch_count',0,'received_units',0,'remaining_units',0,'purchase_value',0,'recent_receipts',JSON_ARRAY(),'created_at',created_at,'updated_at',updated_at) FROM suppliers WHERE id=@mp_supplier_id LIMIT 1;")" || { supplier__error 'gagal menyimpan supplier atau menghasilkan kode otomatis.'; return 2; }
    jq -e 'type=="object" and (.id!=null) and (.supplier_code|startswith("SUP-"))' >/dev/null 2>&1 <<< "$result" || { supplier__error 'supplier tersimpan tetapi respons kode otomatis tidak valid.'; return 2; }
    printf '%s\n' "$result"
}

# supplier_update ID NAME CONTACT PHONE EMAIL ADDRESS NOTES; code is immutable.
supplier_update() {
    supplier__require_db || return 2
    (( $# == 7 )) || { supplier__error 'supplier_update <id> <nama> <kontak> <telepon> <email> <alamat> <catatan>'; return 1; }
    local id name contact phone email address notes name_sql contact_sql phone_sql email_sql address_sql notes_sql exists
    id="$(supplier__uint "$1")" || return 1; (( id > 0 )) || return 1
    name="$(supplier__text 'Nama supplier' "$2" 120 1)" || return 1
    contact="$(supplier__text 'Nama kontak' "$3" 100 0)" || return 1
    phone="$(supplier__text 'Telepon' "$4" 40 0)" || return 1
    email="$(supplier__text 'Email' "$5" 120 0)" || return 1
    address="$(supplier__text 'Alamat' "$6" 255 0)" || return 1
    notes="$(supplier__text 'Catatan' "$7" 255 0)" || return 1
    [[ -z "$email" || "$email" =~ ^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$ ]] || { supplier__error 'Format email supplier tidak valid.'; return 1; }
    exists="$(db_query "SELECT COUNT(*) FROM suppliers WHERE id=${id};")" || return 2
    [[ "$exists" == 1 ]] || { supplier__error 'supplier tidak ditemukan.'; return 3; }
    name_sql="$(db_escape "$name")" || return 2
    contact_sql="$(supplier__sql_text "$contact")" || return 2
    phone_sql="$(supplier__sql_text "$phone")" || return 2
    email_sql="$(supplier__sql_text "$email")" || return 2
    address_sql="$(supplier__sql_text "$address")" || return 2
    notes_sql="$(supplier__sql_text "$notes")" || return 2
    db_query "UPDATE suppliers SET name='${name_sql}',contact_person=${contact_sql},phone=${phone_sql},email=${email_sql},address=${address_sql},notes=${notes_sql} WHERE id=${id};" >/dev/null || { supplier__error 'gagal memperbarui supplier.'; return 2; }
    supplier_detail "$id"
}

# supplier_set_active ID 0|1. Deactivation is a soft delete so receipt history is preserved.
supplier_set_active() {
    supplier__require_db || return 2
    (( $# == 2 )) || { supplier__error 'supplier_set_active <id> <0|1>'; return 1; }
    local id active exists
    id="$(supplier__uint "$1")" || return 1; (( id > 0 )) || return 1
    case "$2" in 0|1) active="$2" ;; *) supplier__error 'status harus 0 atau 1.'; return 1 ;; esac
    exists="$(db_query "SELECT COUNT(*) FROM suppliers WHERE id=${id};")" || return 2
    [[ "$exists" == 1 ]] || { supplier__error 'supplier tidak ditemukan.'; return 3; }
    db_query "UPDATE suppliers SET is_active=${active},updated_at=CURRENT_TIMESTAMP WHERE id=${id};" >/dev/null || { supplier__error 'gagal memperbarui status supplier.'; return 2; }
    supplier_detail "$id"
}
