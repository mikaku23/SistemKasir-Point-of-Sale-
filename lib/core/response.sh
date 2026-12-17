#!/bin/bash
[[ "${_MINI_POS_RESPONSE_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_RESPONSE_LOADED=1

response_success() {
    local message="${1:-Berhasil}" data="${2:-null}"
    if ! command -v jq >/dev/null 2>&1; then
        printf '%s' '{"ok":false,"message":"Dependency jq tidak tersedia.","data":null}'
        return 0
    fi
    jq -cn --arg message "$message" --argjson data "$data" \
        '{ok:true,message:$message,data:$data}' 2>/dev/null ||
        printf '%s' '{"ok":false,"message":"Gagal membentuk respons JSON.","data":null}'
}

response_error() {
    local message="${1:-Terjadi kesalahan}" data="${2:-null}"
    if ! command -v jq >/dev/null 2>&1; then
        printf '%s' '{"ok":false,"message":"Dependency jq tidak tersedia.","data":null}'
        return 0
    fi
    jq -cn --arg message "$message" --argjson data "$data" \
        '{ok:false,message:$message,data:$data}' 2>/dev/null ||
        printf '%s' '{"ok":false,"message":"Terjadi kesalahan.","data":null}'
}
