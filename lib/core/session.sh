#!/bin/bash
[[ "${_MINI_POS_SESSION_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_SESSION_LOADED=1

SESSION_USER_ID=''
SESSION_USERNAME=''
SESSION_CSRF_TOKEN=''
SESSION_EXPIRES_AT=''

# Git Bash/MSYS uses NTFS ACLs; POSIX mode bits reported by stat/chmod are
# not authoritative there. Production Linux must enforce exact 0700/0600.
session__is_windows_shell() {
    case "${OSTYPE:-}" in
        msys*|mingw*|cygwin*) return 0 ;;
    esac
    local os_name
    os_name="$(uname -s 2>/dev/null || true)"
    case "$os_name" in
        MINGW*|MSYS*|CYGWIN*) return 0 ;;
        *) return 1 ;;
    esac
}

session__ensure_dir() {
    [[ -n "${MINI_POS_SESSION_DIR:-}" ]] || return 1
    [[ ! -L "$MINI_POS_SESSION_DIR" ]] || {
        printf 'session: direktori session tidak boleh berupa symbolic link.\n' >&2
        return 1
    }
    (umask 077; mkdir -p -- "$MINI_POS_SESSION_DIR") || return 1
    if session__is_windows_shell; then
        # Best effort only: Windows access is governed by NTFS ACLs, not POSIX bits.
        chmod 700 -- "$MINI_POS_SESSION_DIR" 2>/dev/null || true
    else
        chmod 700 -- "$MINI_POS_SESSION_DIR" 2>/dev/null || return 1
        local dir_mode
        dir_mode="$(stat -c '%a' "$MINI_POS_SESSION_DIR" 2>/dev/null)" || return 1
        [[ "$dir_mode" == 700 ]] || {
            printf 'session: direktori session harus memiliki mode 700 (saat ini %s).\n' "$dir_mode" >&2
            return 1
        }
    fi
    [[ -d "$MINI_POS_SESSION_DIR" && -w "$MINI_POS_SESSION_DIR" ]] 
}

session_create() {
    (( $# == 2 )) || return 1
    local user_id="$1" username="$2" sid csrf now expires file
    [[ "$user_id" =~ ^[0-9]+$ && "$username" =~ ^[A-Za-z0-9_.-]{3,50}$ ]] || return 1
    command -v openssl >/dev/null 2>&1 || return 1
    session__ensure_dir || return 1
    sid="$(openssl rand -hex 32)" || return 1
    csrf="$(openssl rand -hex 32)" || return 1
    now="$(date +%s)" || return 1
    expires=$((now + MINI_POS_SESSION_TTL))
    file="${MINI_POS_SESSION_DIR}/${sid}.session"
    (umask 077; printf 'user_id=%s\nusername=%s\ncsrf_token=%s\nexpires_at=%s\n' \
        "$user_id" "$username" "$csrf" "$expires" > "$file") || return 1
    if session__is_windows_shell; then
        # Keep umask 077 and rely on the user's private NTFS ACL.
        chmod 600 -- "$file" 2>/dev/null || true
    else
        chmod 600 -- "$file" 2>/dev/null || { rm -f -- "$file"; return 1; }
        local file_mode
        file_mode="$(stat -c '%a' "$file" 2>/dev/null)" || { rm -f -- "$file"; return 1; }
        [[ "$file_mode" == 600 ]] || { rm -f -- "$file"; return 1; }
    fi
    printf '%s' "$sid"
}

session_load() {
    local sid="${1-}" file key value now
    [[ "$sid" =~ ^[a-f0-9]{64}$ ]] || return 1
    file="${MINI_POS_SESSION_DIR}/${sid}.session"
    [[ -f "$file" && ! -L "$file" && -r "$file" ]] || return 1
    SESSION_USER_ID=''; SESSION_USERNAME=''; SESSION_CSRF_TOKEN=''; SESSION_EXPIRES_AT=''
    while IFS='=' read -r key value; do
        case "$key" in
            user_id) SESSION_USER_ID="$value" ;;
            username) SESSION_USERNAME="$value" ;;
            csrf_token) SESSION_CSRF_TOKEN="$value" ;;
            expires_at) SESSION_EXPIRES_AT="$value" ;;
        esac
    done < "$file"
    [[ "$SESSION_USER_ID" =~ ^[0-9]+$ &&
       "$SESSION_USERNAME" =~ ^[A-Za-z0-9_.-]{3,50}$ &&
       "$SESSION_CSRF_TOKEN" =~ ^[a-f0-9]{64}$ &&
       "$SESSION_EXPIRES_AT" =~ ^[0-9]+$ ]] || {
        rm -f -- "$file"
        return 1
    }
    now="$(date +%s)" || return 1
    if (( SESSION_EXPIRES_AT <= now )); then
        rm -f -- "$file"
        SESSION_USER_ID=''; SESSION_USERNAME=''; SESSION_CSRF_TOKEN=''; SESSION_EXPIRES_AT=''
        return 1
    fi
    if session__is_windows_shell; then
        chmod 600 -- "$file" 2>/dev/null || true
    else
        chmod 600 -- "$file" 2>/dev/null || return 1
        [[ "$(stat -c '%a' "$file" 2>/dev/null)" == 600 ]] || return 1
    fi
}

session_destroy() {
    local sid="${1-}"
    [[ "$sid" =~ ^[a-f0-9]{64}$ ]] || return 1
    rm -f -- "${MINI_POS_SESSION_DIR}/${sid}.session"
}
