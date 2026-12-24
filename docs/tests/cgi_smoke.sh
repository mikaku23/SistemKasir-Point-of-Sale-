#!/bin/bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
response="$(REQUEST_METHOD=GET QUERY_STRING=action=auth.me "$ROOT/cgi-bin/api.cgi")"

grep -q '^Status: 401 Unauthorized' <<< "$response" || {
    printf 'FAIL: CGI auth.me without a session must return 401.\n' >&2
    exit 1
}
grep -q '^Content-Type: application/json; charset=utf-8' <<< "$response" || {
    printf 'FAIL: CGI response must declare JSON content type.\n' >&2
    exit 1
}
body="${response#*$'\r\n\r\n'}"
jq -e '.ok == false and .message == "Silakan login terlebih dahulu."' >/dev/null <<< "$body" || {
    printf 'FAIL: CGI must return the expected unauthenticated JSON envelope.\n' >&2
    exit 1
}
printf 'PASS: CGI entry point loads the router and rejects unauthenticated requests.\n'
