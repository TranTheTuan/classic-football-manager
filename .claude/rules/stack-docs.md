---
trigger: model_decision
description: "Use this file before writing or reviewing code against a library, framework, platform or vendor API, including payments, auth, webhooks and secrets."
---
# Stack and Library Code

Use this file before writing or reviewing code against a library, framework, platform or vendor API, including payments, auth, webhooks and secrets.

## Version first

1. Read the version from the project's lockfile or manifest (`package-lock.json`, `pnpm-lock.yaml`, `yarn.lock`, `package.json`, `requirements.txt`, `pyproject.toml`, `go.mod`, `Cargo.toml`, `Gemfile.lock`). Use that version, not the newest one and not what you remember.
2. Follow the project's own `docs/conventions/stack-notes.md` or `docs/conventions/<stack>.md` when it exists. It records the chosen libraries, the pitfalls and the commands for this project.

## Check the API against that version's docs

Check every API you are about to use against the official docs for that version:

1. The vendor's own skill or plugin, when one is installed (for example `vercel:nextjs`, `vercel:shadcn`).
2. Otherwise `/adf-docs-seeker`, or WebFetch on the vendor's `llms.txt` (for example `https://<docs-site>/llms.txt`).
3. Otherwise the official docs pages on the web.

Look at the changelog or migration notes for anything renamed, deprecated or newly recommended since your training data. Keep lookups targeted: fetch the pages for the APIs you use, not the whole site. When no docs can be reached, say which APIs you could not verify.

## Money, auth and webhooks

A mistake here costs money or exposes accounts, so check the vendor's current docs even when you are sure:

- Verify webhook signatures with the vendor's current scheme (for example Stripe `constructEvent`, SePay HMAC-SHA256 over `{timestamp}.{raw body}`), on the raw request body, with a constant-time compare and the vendor's timestamp tolerance.
- Make webhook handlers idempotent: store the vendor's event or transaction id and ignore repeats, because vendors retry.
- Check the paid amount, currency and order reference against your own record before marking an order paid. Flag overpayments and double payments for review instead of dropping them.
- Keep keys and secrets in environment variables, never in code or logs.
- For auth libraries, use the library's current session, CSRF and rate-limit setup instead of hand-written versions.
