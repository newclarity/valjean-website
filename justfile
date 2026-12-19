# Recipes for valjean.app. Run `just` to list them.

default:
    @just --list

# Run the site locally at http://localhost:1313/.
serve:
    hugo server

# Point valjean.app at GitHub Pages in Route 53: creates the hosted zone if needed,
# UPSERTs the apex A/AAAA and www records, and prints the nameservers to set at the
# registrar. Safe to run again. Uses your default AWS profile (or AWS_PROFILE).
dns:
    scripts/r53dns.sh pages

# Show valjean.app's Route 53 records.
dns-list:
    scripts/r53dns.sh list

# Ask Route 53 and the public DNS what valjean.app resolves to.
dns-check:
    scripts/r53dns.sh check

# Build main and publish it to GitHub Pages, then follow the run until it finishes.
deploy:
    gh workflow run pages.yml --repo newclarity/valjean-website --ref main
    sleep 5
    gh run watch --repo newclarity/valjean-website --exit-status $(gh run list --repo newclarity/valjean-website --workflow pages.yml --limit 1 --json databaseId --jq '.[0].databaseId')

# Get HTTPS working: check DNS, re-save the Pages custom domain so GitHub requests
# a certificate, then wait for it, enforce HTTPS and deploy (see https-wait).
https: dns-check
    gh api -X PUT repos/newclarity/valjean-website/pages -F cname=null
    gh api -X PUT repos/newclarity/valjean-website/pages -f cname=valjean.app
    just https-wait

# Check the Pages certificate every minute until GitHub approves it, then turn on
# Enforce HTTPS and deploy. Stops early if the certificate request fails.
https-wait:
    #!/usr/bin/env bash
    set -euo pipefail
    while true; do
      state=$(gh api repos/newclarity/valjean-website/pages --jq '.https_certificate.state // "none"')
      echo "$(date '+%H:%M:%S') certificate: $state"
      case $state in
        approved) break ;;
        errored|bad_authz|authorization_revoked)
          echo "The certificate request failed. Run 'just https' to request it again." >&2
          exit 1 ;;
      esac
      sleep 60
    done
    gh api -X PUT repos/newclarity/valjean-website/pages -F https_enforced=true
    echo "Enforce HTTPS is on."
    just deploy
