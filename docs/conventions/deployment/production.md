---
adf-template: .claude/templates/docs/conventions/deployment/production.md@0a475ce3595476cb
description: How production deploys, is configured and is verified; read before deploying to or changing production
environment: production
url: "FILL: production URL"
last_verified: "FILL: date of the last verified deploy, or never"
---

# Production

## Purpose and data

FILL: what runs here and what data it holds.

## Access

FILL: who may deploy, who approves, and the login or role needed. No credentials here.

## Deploy

FILL: the pipeline or command, and what triggers it.

## Config and secrets

FILL: variable names and where each is set. Never values.

## Database and migrations

FILL: the database, how migrations run here, and the backup taken before a risky one.

## Verify

FILL: the health check URL or command and what a good result looks like.

## Rollback

FILL: how to return to the previous release, and what cannot be undone (data migrations).

## Logs and monitoring

FILL: where to read logs, errors and alerts.

## Guardrails

FILL: limits that apply to production only (freeze windows, required approvals).

General guardrails: `.claude/rules/deployment.md`
