#!/bin/bash
# Shared formatting helpers. Presentation only; never used in calculations.
[[ "${_MINI_POS_FORMAT_LOADED:-0}" == "1" ]] && return 0
_MINI_POS_FORMAT_LOADED=1

# Display policy for optional identifiers in CLI output. A missing code/ID/name
# paired with a code is shown as 0, never as a dangling dash.
mini_pos_code_value() {
    local value="${1-}" lower
    value="${value//$'\r'/}"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    lower="${value,,}"
    if [[ -z "$value" || "$lower" == "null" || "$value" == "-" || "$value" == "—" ]]; then
        printf '0'
    else
        printf '%s' "$value"
    fi
}

mini_pos_code_pair() {
    printf '%s — %s' "$(mini_pos_code_value "${1-}")" "$(mini_pos_code_value "${2-}")"
}

# Format an integer or decimal Rupiah value using Indonesian separators.
# Examples: 20000 -> Rp20.000; 1250000 -> Rp1.250.000; 25421.5 -> Rp25.421,50.
mini_pos_format_idr() {
    local raw="${1:-0}" sign='' integer fraction grouped='' tail rounded
    [[ -n "$raw" ]] || raw=0
    if [[ "$raw" == -* ]]; then sign='-'; raw="${raw#-}"; fi
    [[ "$raw" =~ ^[0-9]+([.][0-9]+)?$ ]] || { printf '%s' '-'; return 0; }

    integer="${raw%%.*}"
    fraction=''
    [[ "$raw" == *.* ]] && fraction="${raw#*.}"
    while (( ${#integer} > 1 )) && [[ "${integer:0:1}" == 0 ]]; do integer="${integer:1}"; done

    if [[ -n "$fraction" && "$fraction" =~ [1-9] ]]; then
        rounded="$(LC_ALL=C awk -v n="$raw" 'BEGIN { printf "%.2f", n }')"
        integer="${rounded%.*}"
        fraction="${rounded#*.}"
    else
        fraction=''
    fi

    while (( ${#integer} > 3 )); do
        tail="${integer: -3}"
        integer="${integer:0:${#integer}-3}"
        grouped=".${tail}${grouped}"
    done
    grouped="${integer}${grouped}"
    if [[ -n "$fraction" && "$fraction" != 00 ]]; then
        printf '%sRp%s,%s' "$sign" "$grouped" "$fraction"
    else
        printf '%sRp%s' "$sign" "$grouped"
    fi
}
