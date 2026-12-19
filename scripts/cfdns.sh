#!/usr/bin/env bash
# Manages valjean.app's DNS records on Cloudflare with curl and jq.
#
#   cfdns.sh list    show every record in the zone
#   cfdns.sh clear   delete the apex A, AAAA and CNAME records and every www record
#   cfdns.sh pages   add the GitHub Pages records (skips any that already exist)
#
# The API token comes from $CLOUDFLARE_API_TOKEN, or else from the macOS
# keychain item "cloudflare-api-token" (`just cf-token` stores it). It needs
# Zone → DNS → Edit and Zone → Zone → Read for valjean.app.
set -euo pipefail

ZONE_NAME=valjean.app
API=https://api.cloudflare.com/client/v4
PAGES_A=(185.199.108.153 185.199.109.153 185.199.110.153 185.199.111.153)
PAGES_AAAA=(2606:50c0:8000::153 2606:50c0:8001::153 2606:50c0:8002::153 2606:50c0:8003::153)
PAGES_HOST=newclarity.github.io

command -v jq >/dev/null || { echo "jq is required (macOS 15 and later include it; otherwise: brew install jq)." >&2; exit 1; }

token=${CLOUDFLARE_API_TOKEN:-}
if [[ -z $token ]] && command -v security >/dev/null; then
  token=$(security find-generic-password -s cloudflare-api-token -w 2>/dev/null || true)
fi
[[ -n $token ]] || { echo "No Cloudflare API token. Set CLOUDFLARE_API_TOKEN or run: just cf-token" >&2; exit 1; }

# cf METHOD PATH [JSON]: calls the API and prints the response; exits on an error.
cf() {
  local args=(-sS -X "$1" "$API$2" -H "Authorization: Bearer $token" -H "Content-Type: application/json")
  [[ $# -ge 3 ]] && args+=(--data "$3")
  local out
  out=$(curl "${args[@]}")
  if [[ $(jq -r '.success' <<<"$out" 2>/dev/null) != true ]]; then
    echo "Cloudflare API error on $1 $2:" >&2
    jq -r '.errors[]? | "  \(.code): \(.message)"' <<<"$out" >&2 2>/dev/null || echo "$out" >&2
    exit 1
  fi
  printf '%s\n' "$out"
}

zone=$(cf GET "/zones?name=$ZONE_NAME" | jq -r '.result[0].id // empty')
[[ -n $zone ]] || { echo "$ZONE_NAME is not a zone in the Cloudflare account this token belongs to." >&2; exit 1; }

records() { cf GET "/zones/$zone/dns_records?per_page=500"; }

case ${1:-} in
  list)
    records | jq -r '.result[] | [.type, .name, .content, (if .proxied then "proxied" else "dns-only" end)] | @tsv' | column -t
    ;;
  clear)
    targets=$(records | jq -r --arg apex "$ZONE_NAME" --arg www "www.$ZONE_NAME" '
      .result[]
      | select((.name == $apex and (.type == "A" or .type == "AAAA" or .type == "CNAME")) or .name == $www)
      | [.id, .type, .name, .content] | @tsv')
    if [[ -z $targets ]]; then echo "No A, AAAA, apex CNAME or www records to delete."; exit 0; fi
    while IFS=$'\t' read -r id type name content; do
      cf DELETE "/zones/$zone/dns_records/$id" >/dev/null
      echo "deleted $type $name $content"
    done <<<"$targets"
    ;;
  pages)
    existing=$(records | jq -r '.result[] | [.type, .name, .content] | @tsv')
    add() {
      if grep -qxF "$1"$'\t'"$2"$'\t'"$3" <<<"$existing"; then echo "exists  $1 $2 $3"; return; fi
      cf POST "/zones/$zone/dns_records" \
        "$(jq -nc --arg t "$1" --arg n "$2" --arg c "$3" '{type: $t, name: $n, content: $c, proxied: false, ttl: 1}')" >/dev/null
      echo "added   $1 $2 $3"
    }
    for ip in "${PAGES_A[@]}"; do add A "$ZONE_NAME" "$ip"; done
    for ip in "${PAGES_AAAA[@]}"; do add AAAA "$ZONE_NAME" "$ip"; done
    add CNAME "www.$ZONE_NAME" "$PAGES_HOST"
    ;;
  *)
    echo "usage: $0 list|clear|pages" >&2
    exit 2
    ;;
esac
