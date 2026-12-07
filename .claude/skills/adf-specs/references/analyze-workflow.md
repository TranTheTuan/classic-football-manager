# Analyze Workflow — /adf-specs analyze "feature description"

Analyze a new feature requirement and update SRS + use cases.

## Arguments

Everything after `analyze` in `$ARGUMENTS` is the feature description.
Example: `/adf-specs analyze "add two-factor authentication to login flow"`

## Steps

### 1. Detect Project Type

```bash
sh .claude/skills/common/detect-project-type.sh
```

### 2. Read Current State

Read existing documents:
- `docs/requirements/srs.md` — current SRS
- `docs/requirements/usecases/` — list existing modules and use cases via Glob

If SRS doesn't exist, warn: "No SRS found. Run `/adf-specs init` first, or I'll create it now."

### 3. Update the SRS and Use Cases

Spawn a `general-purpose` subagent with `model: opus` (or do it yourself when subagents are unavailable) with:

```
Analyze new feature and update requirements documentation.

Feature description: {feature-description}
Project type: {detected-type}
Current SRS: {srs-summary-or-note-if-missing}
Existing modules: {list-of-modules-from-usecases-dir}

Instructions:
0. Follow the Conventions section of .claude/skills/adf-specs/SKILL.md (section filtering, IDs, output quality)
1. Determine which module this feature belongs to: an existing module when the feature extends its entities or flows, a new one only for a separate area
2. Read templates:
   - SRS: .claude/skills/adf-specs/references/templates/srs-template.md
   - UC: .claude/skills/adf-specs/references/templates/use-case-template.md

3. Update docs/requirements/srs.md:
   - Continue the SRS's existing ID series (FR-, BR-, NFR- and UC numbers): take the next free number in the series the area already uses; never start a parallel series (such as BR-<FEATURE>-01) or renumber an existing ID
   - Keep the SRS revision history or change log, and add one row listing every requirement added or amended
   - Add/update feature spec section for the relevant module
   - Add new business rules if applicable
   - Update data models if new entities needed
   - Add API contracts if new endpoints (api-backend/fullstack-web)
   - Add screen descriptions if new screens (web-frontend/fullstack-web/mobile)

4. Create new use case files in docs/requirements/usecases/{module}/:
   - Determine next available UC number for the module
   - Follow template structure
   - Cross-reference with SRS

5. If creating a new module:
   - Create docs/requirements/usecases/{module}/ directory
   - Add module section to SRS

Work context: {project-root}
```

### 4. Output Summary

Report:
- Module affected (new or existing)
- Use cases created/updated
- SRS sections modified
- New business rules added

## Important
- Do not remove existing use cases — only add or update
- Preserve existing SRS content when adding new sections
