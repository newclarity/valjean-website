# Recipes for valjean.app. Run `just` to list them.

default:
    @just --list

# Run the site locally at http://localhost:1313/.
serve:
    hugo server

# Show valjean.app's DNS records.
dns-list:
    cf dns records list --zone valjean.app

# Point valjean.app at GitHub Pages. Run once: running it again adds duplicate records.
# The records stay DNS-only (not proxied) so GitHub can issue the HTTPS certificate.
dns:
    #!/usr/bin/env bash
    set -euo pipefail
    for ip in 185.199.108.153 185.199.109.153 185.199.110.153 185.199.111.153; do
      cf dns records create --zone valjean.app --body "{\"type\":\"A\",\"name\":\"valjean.app\",\"content\":\"$ip\",\"proxied\":false,\"ttl\":1}"
    done
    for n in 0 1 2 3; do
      cf dns records create --zone valjean.app --body "{\"type\":\"AAAA\",\"name\":\"valjean.app\",\"content\":\"2606:50c0:800$n::153\",\"proxied\":false,\"ttl\":1}"
    done
    cf dns records create --zone valjean.app --body '{"type":"CNAME","name":"www","content":"newclarity.github.io","proxied":false,"ttl":1}'

# Build main and publish it to GitHub Pages, then follow the run until it finishes.
deploy:
    gh workflow run pages.yml --repo newclarity/valjean-website --ref main
    sleep 5
    gh run watch --repo newclarity/valjean-website --exit-status $(gh run list --repo newclarity/valjean-website --workflow pages.yml --limit 1 --json databaseId --jq '.[0].databaseId')
