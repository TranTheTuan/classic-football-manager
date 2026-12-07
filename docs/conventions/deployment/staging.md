---
adf-template: .claude/templates/docs/conventions/deployment/staging.md@30d3055af3d082e7
description: How staging deploys, is configured and is verified; read before deploying to or changing staging
environment: staging
url: "FILL: staging URL, or per-deploy"
last_verified: "FILL: date of the last verified deploy, or never"
---

# Staging

## Purpose and data

FILL: what staging is for and what data it holds (copy of production, seed data, test accounts).

## Access

FILL: who may deploy, and the login or role needed. No credentials here.

## Deploy

FILL: the pipeline or command, and what triggers it.

## Config and secrets

FILL: variable names and where each is set. Never values.

## Database and migrations

FILL: the database, how migrations run here, and how to reset it.

## Verify

FILL: the health check URL or command and what a good result looks like.

## Rollback

FILL: how to return to the previous release.

## Logs and monitoring

FILL: where to read logs, errors and alerts.

## Guardrails

FILL: limits that apply to this environment only.
