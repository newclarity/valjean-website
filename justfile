# Recipes for valjean.app. Run `just` to list them.

default:
    @just --list

# Run the site locally at http://localhost:1313/.
serve:
    hugo server

# Store your Cloudflare API token in the macOS keychain (prompts for it). Run once.
# The token needs Zone → DNS → Edit and Zone → Zone → Read for valjean.app.
cf-token:
    security add-generic-password -U -a "$USER" -s cloudflare-api-token -w

# Show valjean.app's DNS records.
dns-list:
    scripts/cfdns.sh list

# Delete valjean.app's apex A, AAAA and CNAME records and every www record.
dns-clear:
    scripts/cfdns.sh clear

# Point valjean.app at GitHub Pages. Safe to run again: existing records are skipped.
# The records stay DNS-only (not proxied) so GitHub can issue the HTTPS certificate.
dns:
    scripts/cfdns.sh pages

# Build main and publish it to GitHub Pages, then follow the run until it finishes.
deploy:
    gh workflow run pages.yml --repo newclarity/valjean-website --ref main
    sleep 5
    gh run watch --repo newclarity/valjean-website --exit-status $(gh run list --repo newclarity/valjean-website --workflow pages.yml --limit 1 --json databaseId --jq '.[0].databaseId')
