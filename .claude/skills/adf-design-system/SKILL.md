---
name: adf-design-system
description: "Manages design systems: W3C design tokens (DTCG), component catalog, and themes (create, update, sync, validate, export)."
when_to_use: "Invoke to create, sync, validate, or export tokens, catalog, or themes."
user-invocable: true
argument-hint: "create|update|sync|validate|export|discover"
category: frontend
keywords: [design-system, tokens, components, themes, ui]
metadata:
  author: adf
  version: "1.0.0"
---

# Design System Management

Create and maintain design systems with W3C Design Tokens (DTCG), component catalogs, and multi-theme configurations.

## Default (No Arguments)

If invoked without arguments, use `AskUserQuestion` to present available operations:

| Operation | Description |
|-----------|-------------|
| `create` | Initialize design system — scaffold tokens, catalog, themes |
| `update` | Add or modify tokens, components, or themes |
| `sync` | Sync tokens from Figma variables (requires Figma MCP) |
| `validate` | Check W3C DTCG compliance and detect issues |
| `export` | Convert tokens.json to target format (CSS vars, Tailwind, etc.) |
| `discover` | Scan codebase for existing design patterns → suggest tokens |

Present as options via `AskUserQuestion` with header "Design System", question "What would you like to do?".

## Routing

Parse `$ARGUMENTS` first word:

| Action | Load Reference | Workflow |
|--------|----------------|----------|
| `create` | All 3 references | Interactive discovery → scaffold `docs/design/design-system/` |
| `update` | `references/token-schema.md` | Read existing tokens → modify → validate → write |
| `sync` | `references/token-schema.md` | Check Figma MCP → `get_variable_defs` → merge tokens.json |
| `validate` | `references/token-schema.md` | **Run `.claude/skills/adf-design-system/scripts/validate-tokens.py`** (command below) → report results |
| `export` | `references/token-schema.md` | **Run `.claude/skills/adf-design-system/scripts/export-tokens.py`** (command below) → output converted tokens |
| `discover` | `references/component-catalog.md` + `references/token-schema.md` | Scan codebase → suggest tokens + components |
| empty | — | `AskUserQuestion` (see Default) |

## Subcommands

| Subcommand | Reference | Purpose |
|------------|-----------|---------|
| Token schema & validation | `references/token-schema.md` | W3C DTCG spec, types, naming, validation rules |
| Component catalog | `references/component-catalog.md` | Lightweight catalog template and discovery |
| Theme configuration | `references/theme-config.md` | Multi-theme structure (base + light/dark overrides) |

## Output Structure

All output files go to `docs/design/design-system/`:

```
docs/design/design-system/
├── design-principles.md     # Visual principles, do's/don'ts, rationale (prose)
├── tokens.json              # W3C DTCG source of truth (base tokens)
├── component-catalog.md     # Component inventory (name, description, status, path)
└── themes/
    ├── light.json           # Light theme token overrides
    └── dark.json            # Dark theme token overrides
```

## Create Workflow

1. Ask user about project type, audience, brand colors, typography preferences via `AskUserQuestion`
2. Recommend a palette, font pairing and spacing scale that fit the audience and brand; check text and UI colors against WCAG 2.1 AA contrast (4.5:1 body text, 3:1 large text and UI parts)
3. Scaffold `docs/design/design-system/` directory
4. Write `tokens.json` with base tokens (color, dimension, fontFamily, fontWeight, shadow)
5. Write `themes/light.json` and `themes/dark.json` with semantic overrides
6. Run `discover` to scan codebase → populate `component-catalog.md`
7. Run `validate` to confirm schema compliance

## Figma Sync (Optional)

For `sync` action — requires Figma MCP plugin:

1. Check if Figma MCP is available (test with `get_variable_defs`)
2. If available: extract variables → map to W3C DTCG types → merge into `tokens.json`
3. If unavailable: notify user, suggest manual token definition via `create` or `update`
4. Never block on Figma — all actions work without it

## Validation & Security

Load `references/token-schema.md` for full rules. Key checks:

- **Schema:** Required fields per token type (`$type`, `$value`)
- **Naming:** kebab-case, dot-separated groups (`color.primary.500`)
- **Security:** Reject values containing `url()`, `expression()`, `@import`, `<script>`, `javascript:`
- **Consistency:** Same keys must exist across base and all theme files
- **Duplicates:** No duplicate token names within same group

## Export

Read `tokens.json` → convert to requested format:

| Target | Output |
|--------|--------|
| CSS Custom Properties | `:root { --color-primary-500: #xxx; }` |
| Tailwind Config | `theme.extend` object (use `JSON.stringify` for safety) |
| JSON (flat) | Flattened key-value pairs |

Export is extensible — add formats as needed without changing core skill.

## Scripts

Deterministic operations use Python scripts (stdlib only, no pip deps):

### Validate
```bash
.claude/skills/.venv/bin/python3 .claude/skills/adf-design-system/scripts/validate-tokens.py [tokens-dir]
# Default tokens-dir: docs/design/design-system/
# Exit 0 = valid, Exit 1 = errors found
```

### Export
```bash
.claude/skills/.venv/bin/python3 .claude/skills/adf-design-system/scripts/export-tokens.py [tokens-dir] --format css|tailwind|json-flat [--theme light|dark] [--output file]
```
