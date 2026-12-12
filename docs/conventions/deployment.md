---
adf-template: .claude/templates/docs/conventions/deployment.md@1dd29fa19fa7ffed
description: Environments, how each deploys, secrets and migration policy. Read before any deploy or infrastructure change, then only the target environment's file in deployment/
---

# Deployment

Read this file, then only the target environment's file. A line or value that starts with the word FILL and a colon is not filled in yet. Delete the files of environments this project does not have. Add one file per real environment with the headings of `deployment/staging.md`, named as the tooling names it, lowercased (wrangler `[env.staging]`, GitHub `environment: production`, a kustomize overlay, helm `values-staging.yaml`). In a monorepo or workspace name files `<component>-<env>.md` and add a Component column.

## Environments

| Environment | File | URL | Trigger | Deploys via | Approves |
|---|---|---|---|---|---|
| local | [local.md](deployment/local.md) | http://localhost (Chrome run) | manual | `flutter run -d chrome` | nobody |
| staging | [staging.md](deployment/staging.md) | FILL: URL | FILL: branch, tag or manual | FILL: CI job or command | FILL: who |
| production | [production.md](deployment/production.md) | FILL: URL | FILL: branch, tag or manual | FILL: CI job | FILL: who |

## Promotion

FILL: how a change moves from one environment to the next. Branches and releases: `git-workflow.md` (when the project has one).

## Build

FILL: the one build command every environment shares.

## Secrets

Names and store only, never values. Every variable the code reads is listed in `.env.example` and set in each remote environment. The Supabase URL and publishable (anon) key reach the app only through `--dart-define` (`SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`); row level security protects every table. The service role key and database password are never in the app or the repo; they live in the Supabase dashboard. FILL: where the CI/build secrets live once a pipeline exists.

## Migrations

Database migrations are the files in `supabase/migrations/` (one timestamped SQL file per change, never edited after it ran on a remote project). They run with `supabase db push` against a linked project, after `supabase/local/run-tests.sh` passes. FILL: the pipeline step, once staging and production Supabase projects exist. Migrations are additive and backward-compatible, so the previous release still runs against the new schema.

Agent guardrails: `.claude/rules/deployment.md`
