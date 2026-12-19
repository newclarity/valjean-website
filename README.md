# valjean-website

The source of [valjean.app](https://valjean.app), the website for [Valjean: WordPress to Hugo](https://github.com/newclarity/valjean): one landing page with install steps, a quick start and the Valjean Pro waitlist. Built with [Hugo](https://gohugo.io/) and a small hand-written theme (no third-party theme, no Node), deployed to GitHub Pages by GitHub Actions.

## Run it locally

Install Hugo **0.172.1** (the version pinned in `.github/workflows/pages.yml`), then:

```sh
hugo server
```

Open http://localhost:1313/.

## Layout

- `layouts/index.html` – the landing page. `layouts/partials/waitlist.html` – the Pro waitlist form. `layouts/partials/code.html` – a command block with a copy button.
- `data/pro.toml` – the Pro features offered on the waitlist form.
- `assets/css/site.css` – all styles. `assets/js/site.js` – copy buttons and the waitlist form.
- `static/` – fonts (IBM Plex, OFL) and favicon.
- `hugo.toml` – site settings, including the switches below.

## Switches in `hugo.toml`

| Param | What it does |
| --- | --- |
| `palette` | Color scheme: `navy` or `purple`. |
| `loopsFormId` | Loops form ID for the Pro waitlist. Empty: the form says the waitlist isn't open yet. |
| `loopsListId` | ID of the public Loops mailing list "Valjean Pro Interest List" that signups join. Empty: no list. |
| `loopsUserGroup` | Loops `userGroup` set on new contacts: the site they signed up on (`valjean.app`). The mailing list records what they signed up for. |
| `loopsInterestsProperty` | API name of a text contact property in Loops (default `interests`) that receives the ticked features, as `valjean-pro: page-builders,acf`. Empty: not sent. |
| `loopsNotesProperty` | API name of a text contact property (default `notes`) for the "Anything else?" note, also prefixed with `valjean-pro: `. Empty: not sent. |
| `cfAnalyticsToken` | Cloudflare Web Analytics token. Empty: no analytics script loads. |

## Branches and deploy

Trunk-based, no pull requests. Day-to-day work goes on `dev`, which runs no workflows. When it's ready, merge `dev` into `main` and push: every push to `main` builds the site and publishes it to GitHub Pages (README-only and `docs/` changes skip the deploy).

In the repo's **Settings → Pages**, set **Source** to **GitHub Actions** and **Custom domain** to `valjean.app`, then tick **Enforce HTTPS** once the certificate is issued. DNS is in Route 53 and the domain's registrar points at it with Custom DNS nameservers. `just dns` (see `scripts/r53dns.sh`) creates the hosted zone if needed and points the apex `valjean.app` at GitHub Pages with `A` records `185.199.108.153`, `185.199.109.153`, `185.199.110.153` and `185.199.111.153` (and `AAAA` records `2606:50c0:8000::153` through `2606:50c0:8003::153`), and `www` with a `CNAME` to `newclarity.github.io`.

`just deploy` runs the deploy workflow by hand and follows it until it finishes. `just https` re-saves the custom domain so GitHub requests a certificate, waits for it (checking every minute), turns on Enforce HTTPS and deploys; `just https-wait` does the same without re-saving the domain.

A pre-push hook in `.githooks/` builds the site before every push, so a broken template shows up locally instead of in Actions. Turn it on once per clone:

```sh
git config core.hooksPath .githooks
```

`git push --no-verify` skips it once.
