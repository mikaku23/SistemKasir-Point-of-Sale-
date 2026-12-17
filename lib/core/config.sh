#!/bin/bash
# MINI POS shared configuration. This file is safe to source repeatedly.
[[ "${_MINI_POS_CONFIG_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_CONFIG_LOADED=1

# Resolve the project root from this file, not from the caller's current directory.
# lib/core/config.sh -> project root is two directories above this file.
if [[ -z "${MINI_POS_ROOT:-}" ]]; then
    MINI_POS_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

MINI_POS_DB_CONFIG="${MINI_POS_DB_CONFIG:-${MINI_POS_ROOT}/config/database.conf}"
MINI_POS_SESSION_DIR="${MINI_POS_SESSION_DIR:-${MINI_POS_ROOT}/storage/sessions}"

# Only accept bounded decimal values from the environment. Keep the raw values
# separate so sourcing this file is safe under `set -u`; force base-10 parsing
# so values with leading zeroes are not treated as octal by Bash arithmetic.
_MINI_POS_SESSION_TTL_RAW="${MINI_POS_SESSION_TTL:-28800}"
if [[ "$_MINI_POS_SESSION_TTL_RAW" =~ ^[0-9]{1,7}$ ]] &&
   (( 10#$_MINI_POS_SESSION_TTL_RAW >= 300 && 10#$_MINI_POS_SESSION_TTL_RAW <= 604800 )); then
    MINI_POS_SESSION_TTL=$((10#$_MINI_POS_SESSION_TTL_RAW))
else
    MINI_POS_SESSION_TTL=28800
fi

_MINI_POS_MAX_REQUEST_BYTES_RAW="${MINI_POS_MAX_REQUEST_BYTES:-65536}"
if [[ "$_MINI_POS_MAX_REQUEST_BYTES_RAW" =~ ^[0-9]{1,7}$ ]] &&
   (( 10#$_MINI_POS_MAX_REQUEST_BYTES_RAW >= 1024 && 10#$_MINI_POS_MAX_REQUEST_BYTES_RAW <= 1048576 )); then
    MINI_POS_MAX_REQUEST_BYTES=$((10#$_MINI_POS_MAX_REQUEST_BYTES_RAW))
else
    MINI_POS_MAX_REQUEST_BYTES=65536
fi
unset _MINI_POS_SESSION_TTL_RAW _MINI_POS_MAX_REQUEST_BYTES_RAW

mini_pos_require_file() {
    local path="${1-}"
    [[ -f "$path" && -r "$path" ]]
}
