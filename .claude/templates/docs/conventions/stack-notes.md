---
description: This project's stack, the libraries chosen for each job, known pitfalls and commands; read before writing code against a library or platform
---

# Stack notes

Agents read the version of each library from the lockfile and check its APIs against that version's docs. This file holds what the docs cannot tell them: which libraries this project chose, how it uses them, and what went wrong before. Keep it short. Split a stack into its own `docs/conventions/<stack>.md` when its notes grow past a screen.

## Stack

<!-- One line per part, with where its version is pinned, for example:
- Web: Next.js (App Router), version in package-lock.json
- Auth: Better Auth with the Postgres adapter
- Payments: Stripe Checkout + SePay bank transfer webhooks -->

## Chosen libraries

<!-- One library per job, so agents do not add a second one, for example:
- Forms: react-hook-form + zod (not Formik)
- Dates: date-fns (not moment) -->

## Pitfalls

<!-- Mistakes agents or people made here, with the right way, for example:
- Webhook routes read the raw body; never parse JSON before verifying the signature.
- Do not use the deprecated X; use Y (changed in version N). -->

## Commands

<!-- Build, test, lint, migrate and codegen commands, for example: "npm run db:migrate". -->
