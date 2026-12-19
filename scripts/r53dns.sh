#!/usr/bin/env bash
# Manages valjean.app's DNS in Route 53 with the AWS CLI.
#
#   r53dns.sh pages   create the hosted zone if it doesn't exist, UPSERT the
#                     GitHub Pages records, and print the zone's nameservers
#   r53dns.sh list    show every record in the zone
#   r53dns.sh check   ask the zone's own nameservers, and the public DNS, for valjean.app
#
# Uses your default AWS profile; set AWS_PROFILE to use another.
set -euo pipefail

ZONE_NAME=valjean.app
PAGES_HOST=newclarity.github.io
export AWS_PAGER=""

zone_id() {
  aws route53 list-hosted-zones-by-name --dns-name "$ZONE_NAME" --max-items 1 \
    --query "HostedZones[?Name=='$ZONE_NAME.'].Id | [0]" --output text | sed 's|^/hostedzone/||; s|^None$||'
}

nameservers() {
  aws route53 get-hosted-zone --id "$1" --query 'DelegationSet.NameServers' --output text | tr '\t' '\n'
}

require_zone() {
  zone=$(zone_id)
  [[ -n $zone ]] || { echo "No Route 53 hosted zone for $ZONE_NAME yet. Run: just dns" >&2; exit 1; }
}

case ${1:-} in
  pages)
    zone=$(zone_id)
    if [[ -z $zone ]]; then
      zone=$(aws route53 create-hosted-zone --name "$ZONE_NAME" \
        --caller-reference "valjean-website-$(date +%s)" \
        --hosted-zone-config '{"Comment": "valjean.app website (GitHub Pages)", "PrivateZone": false}' \
        --query 'HostedZone.Id' --output text | sed 's|^/hostedzone/||')
      echo "Created hosted zone $ZONE_NAME ($zone)."
    else
      echo "Hosted zone $ZONE_NAME exists ($zone)."
    fi
    batch=$(mktemp)
    trap 'rm -f "$batch"' EXIT
    cat >"$batch" <<JSON
{
  "Comment": "GitHub Pages for $ZONE_NAME",
  "Changes": [
    {"Action": "UPSERT", "ResourceRecordSet": {"Name": "$ZONE_NAME.", "Type": "A", "TTL": 300,
      "ResourceRecords": [{"Value": "185.199.108.153"}, {"Value": "185.199.109.153"},
                          {"Value": "185.199.110.153"}, {"Value": "185.199.111.153"}]}},
    {"Action": "UPSERT", "ResourceRecordSet": {"Name": "$ZONE_NAME.", "Type": "AAAA", "TTL": 300,
      "ResourceRecords": [{"Value": "2606:50c0:8000::153"}, {"Value": "2606:50c0:8001::153"},
                          {"Value": "2606:50c0:8002::153"}, {"Value": "2606:50c0:8003::153"}]}},
    {"Action": "UPSERT", "ResourceRecordSet": {"Name": "www.$ZONE_NAME.", "Type": "CNAME", "TTL": 300,
      "ResourceRecords": [{"Value": "$PAGES_HOST"}]}}
  ]
}
JSON
    change=$(aws route53 change-resource-record-sets --hosted-zone-id "$zone" \
      --change-batch "file://$batch" --query 'ChangeInfo.Id' --output text)
    echo "Upserted apex A, apex AAAA and www CNAME ($change). Waiting for Route 53 to apply it..."
    aws route53 wait resource-record-sets-changed --id "$change"
    echo "Done. Set these four nameservers at the registrar (Custom DNS):"
    nameservers "$zone" | sed 's/^/  /'
    ;;
  list)
    require_zone
    aws route53 list-resource-record-sets --hosted-zone-id "$zone" \
      --query 'ResourceRecordSets[].[Type, Name, join(`, `, ResourceRecords[].Value || `[]`)]' --output text
    ;;
  check)
    require_zone
    ns=$(nameservers "$zone" | head -1)
    echo "From Route 53 ($ns):"
    dig +short "@$ns" "$ZONE_NAME" A | sed 's/^/  A     /'
    dig +short "@$ns" "$ZONE_NAME" AAAA | sed 's/^/  AAAA  /'
    dig +short "@$ns" "www.$ZONE_NAME" CNAME | sed 's/^/  www   /'
    echo "Public delegation (should list the zone's awsdns nameservers):"
    dig +short NS "$ZONE_NAME" | sed 's/^/  /'
    ;;
  *)
    echo "usage: $0 pages|list|check" >&2
    exit 2
    ;;
esac
