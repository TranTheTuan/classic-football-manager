---
adf-template: .claude/templates/docs/conventions/deployment.md@1dd29fa19fa7ffed
description: Environments, how each deploys, secrets and migration policy. Read before any deploy or infrastructure change, then only the target environment's file in deployment/
---

# Deployment

Read this file, then only the target environment's file. A line or value that starts with the word FILL and a colon is not filled in yet. Delete the files of environments this project does not have. Add one file per real environment with the headings of `deployment/staging.md`, named as the tooling names it, lowercased (wrangler `[env.staging]`, GitHub `environment: production`, a kustomize overlay, helm `values-staging.yaml`). In a monorepo or workspace name files `<component>-<env>.md` and add a Component column.

## Environments

| Environment | File | URL | Trigger | Deploys via | Approves |
|---|---|---|---|---|---|
| local | [local.md](deployment/local.md) | FILL: URL | manual | FILL: command | nobody |
| staging | [staging.md](deployment/staging.md) | FILL: URL | FILL: branch, tag or manual | FILL: CI job or command | FILL: who |
| production | [production.md](deployment/production.md) | FILL: URL | FILL: branch, tag or manual | FILL: CI job | FILL: who |

## Promotion

FILL: how a change moves from one environment to the next. Branches and releases: `git-workflow.md` (when the project has one).

## Build

FILL: the one build command every environment shares.

## Secrets

Names and store only, never values. Every variable the code reads is listed in `.env.example` and set in each remote environment. FILL: where secrets live (platform dashboard, vault, CI secrets).

## Migrations

FILL: the migration command and the pipeline step that runs it. Migrations are additive and backward-compatible, so the previous release still runs against the new schema.

Agent guardrails: `.claude/rules/deployment.md`
