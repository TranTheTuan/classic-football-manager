---
name: adf-docs-seeker
description: "Finds current library and framework docs through llms.txt (context7.com), for the version the project pins, and analyses GitHub repositories."
user-invocable: true
context: fork
agent: Explore
when_to_use: "Invoke when current library or framework docs are needed."
category: dev-tools
keywords: [docs, llms-txt, api, library, context7]
argument-hint: "[library-name] [topic]"
metadata:
  author: adf
  version: "3.2.0"
---

# Documentation Discovery via Scripts

## Overview

**Script-first** documentation discovery using llms.txt standard.

Execute scripts to handle entire workflow - no manual URL construction needed.

## Version First

Before fetching, read the library's version from the project's lockfile or manifest (`package-lock.json`, `pnpm-lock.yaml`, `package.json`, `requirements.txt`, `pyproject.toml`, `go.mod`). Prefer docs for that version: the vendor's own `https://<docs-site>/llms.txt` when it exists, then context7, then the official docs pages. Check the changelog or migration notes for APIs renamed or deprecated since that version. Say which version the answer is for.

## Primary Workflow

**Always execute scripts in this order** (a query can be a sentence, "docs for <library>", or a bare name such as `zod` or `vercel/next.js`):

```bash
# 1. DETECT query type (topic-specific vs general)
node .claude/skills/adf-docs-seeker/scripts/detect-topic.js "<user query>"

# 2. FETCH documentation using script output; pass the lockfile version when you know it
node .claude/skills/adf-docs-seeker/scripts/fetch-docs.js "<user query>" [--version <version>]

# 3. ANALYZE results (if multiple URLs returned)
cat llms.txt | node .claude/skills/adf-docs-seeker/scripts/analyze-llms-txt.js -
```

Scripts handle URL construction, fallback chains, and error handling automatically.

## Scripts

**`detect-topic.js`** - Classify query type
- Identifies topic-specific vs general queries
- Extracts library name + topic keyword
- Returns JSON: `{topic, library, isTopicSpecific}`
- Zero-token execution

**`fetch-docs.js`** - Retrieve documentation
- Constructs context7.com URLs automatically
- Falls back to context7's library search, and with `--version` fetches that version's docs, else the newest of the same major (the `version` field says which)
- A result found by search names the library it matched (`library`). Check it is the package in the lockfile (same language, same package); a namesake such as a Ruby `pg` for a Node project means: use the vendor's `llms.txt` or the web instead
- Handles fallback: topic → general → error
- Outputs llms.txt content or error message
- Zero-token execution

**`analyze-llms-txt.js`** - Process llms.txt
- Categorizes URLs (critical/important/supplementary)
- Recommends agent distribution (1 agent, 3 agents, 7 agents, phased)
- Returns JSON with strategy
- Zero-token execution

## Workflow References

**[Topic-Specific Search](./workflows/topic-search.md)** - Fastest path (10-15s)

**[General Library Search](./workflows/library-search.md)** - Comprehensive coverage (30-60s)

**[Repository Analysis](./workflows/repo-analysis.md)** - Fallback strategy

## References

**[context7-patterns.md](./references/context7-patterns.md)** - URL patterns, known repositories

**[errors.md](./references/errors.md)** - Error handling, fallback strategies

**[advanced.md](./references/advanced.md)** - Edge cases, versioning, multi-language

## Execution Principles

1. **Scripts first** - Execute scripts instead of manual URL construction
2. **Zero-token overhead** - Scripts run without context loading
3. **Automatic fallback** - Scripts handle topic → general → error chains
4. **Progressive disclosure** - Load workflows/references only when needed
5. **Agent distribution** - Scripts recommend parallel agent strategy

## Quick Start

**Topic query:** "How do I use date picker in shadcn?"
```bash
node .claude/skills/adf-docs-seeker/scripts/detect-topic.js "<query>"  # → {topic, library, isTopicSpecific}
node .claude/skills/adf-docs-seeker/scripts/fetch-docs.js "<query>"    # → 2-3 URLs
# Read URLs with WebFetch
```

**General query:** "Documentation for Next.js"
```bash
node .claude/skills/adf-docs-seeker/scripts/detect-topic.js "<query>"         # → {isTopicSpecific: false}
node .claude/skills/adf-docs-seeker/scripts/fetch-docs.js "<query>"           # → 8+ URLs
cat llms.txt | node .claude/skills/adf-docs-seeker/scripts/analyze-llms-txt.js -  # → {totalUrls, distribution}
# Deploy agents per recommendation
```

## Environment

Scripts load `.env`: `process.env` > `.claude/skills/adf-docs-seeker/.env` > `.claude/skills/.env` > `.claude/.env`

See `.env.example` for configuration options.
