# Update Workflow — /adf-specs update

Sync SRS and use cases with current codebase state.

## Steps

### 1. Detect Project Type

```bash
sh .claude/skills/common/detect-project-type.sh
```

### 2. Read Current Documents

- Read `docs/requirements/srs.md`
- List all use case files in `docs/requirements/usecases/`
- If neither exists, warn: "No BA documents found. Run `/adf-specs init` first."

### 3. Analyze Codebase Changes

Compare current code against documented state:
- Check for new routes/endpoints not in SRS
- Check for new models/entities not in data models
- Check for new feature modules without use cases
- Use `git diff` or file analysis to identify changes

### 4. Update the SRS and Use Cases

Spawn a `general-purpose` subagent with `model: opus` (or do it yourself when subagents are unavailable) with:

```
Sync SRS and use cases with current codebase.

Project type: {detected-type}
Current SRS: {srs-content}
Existing use cases: {list-with-modules}
Codebase changes detected: {changes-summary}

Instructions:
0. Follow the Conventions section of .claude/skills/adf-specs/SKILL.md (section filtering, IDs, output quality)
1. Update docs/requirements/srs.md:
   - Continue the SRS's existing ID series (FR-, BR-, NFR- and UC numbers): take the next free number in the series the area already uses; never start a parallel series (such as BR-<FEATURE>-01) or renumber an existing ID
   - Keep the SRS revision history or change log, and add one row listing every requirement added or amended
   - Add sections for new modules/features found in code
   - Update data models if new entities detected
   - Update API contracts if new endpoints found
   - Remove or flag sections for deleted features

2. Use case maintenance:
   - Create use cases for new features without coverage
   - Flag orphaned use cases (UC references features no longer in code)
   - Do NOT auto-delete — flag for user review

3. Ensure cross-references remain consistent

Work context: {project-root}
```

### 5. Output Summary

Report:
- Changes detected in codebase
- SRS sections added/updated/flagged
- Use cases added/flagged as orphaned
- Recommendation for any manual review needed

## Important
- Never auto-delete use cases — flag as potentially orphaned instead
- Preserve user-edited content in existing documents
