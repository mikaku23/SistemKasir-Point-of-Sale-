#!/bin/bash
# Shared MySQL/MariaDB client adapter for Linux and Git Bash on Windows.
#
# Public contract:
#   db_query "SQL"          -> raw result rows, without column headings
#   db_escape "value"       -> escaped contents for a single-quoted SQL literal
#   db_transaction "SQL"    -> executes a DML batch in one connection and commits
#   db_ping                 -> checks the configured database connection
#
# Required local file: config/database.conf (MySQL option-file format [client]).
[[ "${_MINI_POS_DB_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_DB_LOADED=1

if ! declare -F mini_pos_require_file >/dev/null 2>&1; then
    # shellcheck source=lib/core/config.sh
    source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/config.sh"
fi

DB_CLIENT="${MINI_POS_DB_CLIENT:-}"

_db_error() {
    printf 'database: %s\n' "$1" >&2
}

_db_resolve_client() {
    if [[ -n "${DB_CLIENT:-}" ]]; then
        command -v "$DB_CLIENT" >/dev/null 2>&1 || {
            _db_error "MySQL client '${DB_CLIENT}' tidak ditemukan di PATH."
            return 1
        }
        return 0
    fi

    if command -v mysql >/dev/null 2>&1; then
        DB_CLIENT="mysql"
    elif command -v mariadb >/dev/null 2>&1; then
        DB_CLIENT="mariadb"
    else
        _db_error 'MySQL/MariaDB client tidak ditemukan. Windows: tambahkan Laragon bin/mysql ke PATH; Ubuntu: install mysql-client atau mariadb-client.'
        return 1
    fi
}

_db_defaults_file_arg() {
    local file="${MINI_POS_DB_CONFIG:-}"
    local platform=''

    if [[ -z "$file" || ! -f "$file" || ! -r "$file" ]]; then
        _db_error "config database tidak ditemukan/dapat dibaca: ${file:-<belum ditentukan>}. Salin config/database.conf.example menjadi config/database.conf."
        return 1
    fi

    # mysql.exe needs a native Windows path. Do not convert paths merely because
    # cygpath happens to be installed on a Linux host.
    platform="$(uname -s 2>/dev/null || printf 'unknown')"
    case "$platform" in
        MINGW*|MSYS*|CYGWIN*)
            command -v cygpath >/dev/null 2>&1 || {
                _db_error 'cygpath tidak ditemukan pada Git Bash; tidak dapat mengonversi path database.conf.'
                return 1
            }
            file="$(cygpath -w "$file")" || {
                _db_error 'gagal mengubah path database.conf ke format Windows.'
                return 1
            }
            ;;
    esac

    # --defaults-extra-file must be the first MySQL client option.
    printf '%s' "--defaults-extra-file=$file"
}

_db_run() {
    local sql="${1-}"
    local defaults_arg

    _db_resolve_client || return 2
    defaults_arg="$(_db_defaults_file_arg)" || return 2

    # Keep credentials in the option file, never in command arguments or logs.
    # Do not use --force: in batch mode SQL errors must stop the script. Closing
    # this same connection then rolls back any uncommitted InnoDB transaction.
    printf '%s\n' "$sql" |
        "$DB_CLIENT" "$defaults_arg" \
            --batch \
            --skip-column-names \
            --raw \
            --default-character-set=utf8mb4 \
            --connect-timeout=8
}

db_query() {
    (( $# == 1 )) || {
        _db_error 'penggunaan: db_query "SQL"'
        return 1
    }
    _db_run "$1"
}

# Escape a value inserted inside a single-quoted MySQL/MariaDB string literal.
# Keep input validation at every module boundary. Bash variables cannot hold NUL.
# This follows MySQL's default backslash-escape mode; do not enable
# NO_BACKSLASH_ESCAPES for the application DB session.
db_escape() {
    (( $# == 1 )) || {
        _db_error 'penggunaan: db_escape VALUE'
        return 1
    }

    local value="$1"
    value="${value//\\/\\\\}"
    value="${value//\'/\\\'}"
    value="${value//$'\n'/\\n}"
    value="${value//$'\r'/\\r}"
    value="${value//$'\t'/\\t}"
    value="${value//$'\032'/\\Z}"
    printf '%s' "$value"
}

# Execute DML/temporary-table statements in ONE client process / ONE server
# session. Do not include DDL that causes an implicit commit in the body.
db_transaction() {
    (( $# == 1 )) || {
        _db_error 'penggunaan: db_transaction "SQL_BODY"'
        return 1
    }

    local script
    script=$'START TRANSACTION;\n'
    script+="$1"
    script+=$'\nCOMMIT;'
    _db_run "$script"
}

db_ping() {
    local result
    result="$(db_query 'SELECT 1;')" || return 1
    [[ "$result" == '1' ]]
}

# FEFO stock-out and checkout use connection-local temporary tables.
# Fail early with an actionable message instead of letting a cashier reach checkout.
db_check_temp_tables() {
    local result
    result="$(db_query 'CREATE TEMPORARY TABLE _mini_pos_privilege_check (id INT NOT NULL); DROP TEMPORARY TABLE _mini_pos_privilege_check; SELECT 1;')" || {
        _db_error "akun aplikasi belum memiliki CREATE TEMPORARY TABLES pada mini_pos.*. Berikan GRANT ke host yang sama dengan CURRENT_USER(); lihat docs/DATABASE_PRIVILEGES_FIX.md."
        return 1
    }
    [[ "$result" == '1' ]] || {
        _db_error 'uji CREATE/DROP TEMPORARY TABLES tidak mengembalikan hasil yang benar.'
        return 1
    }
}
