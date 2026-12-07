# PR Review Gates

Use in the PR mode of `adf-code-review`. They run on top of the normal review and can produce findings even when the code itself is correct. The findings format at the end is what `--fix` and `--reply` consume (`pr-fix-and-reply.md`).

### 1. Understand the PR
- Read the PR title, description, and linked issues
- Understand the intent and scope of the changes
- Compare stated scope vs `additions`/`deletions`/`changedFiles` — a wide gap is itself a signal (see anti-slop reference)
- Extract 3-7 concrete search terms from title/body/changed API names/routes/files. Use them for duplicate and prior-work checks.

### 2. Run mandatory gates

Run these gates before final verdict. They can produce findings even when the code itself is correct.

**Duplicate / prior implementation gate**
- Check whether the same outcome was already implemented, merged, opened, or rejected by someone else.
- Search GitHub PRs/issues and git history with the extracted terms:
  - `gh pr list --state all --search "<terms>" --json number,title,state,mergedAt,author,headRefName,url`
  - `gh issue list --state all --search "<terms>" --json number,title,state,closedAt,url`
  - `git log --all --grep="<terms>" --oneline --decorate -20`
- Exclude the current PR from duplicate results before judging overlap.
- Grep the codebase for touched symbols, routes, command names, config keys, or UI labels that may indicate existing implementation.
- If a merged PR already satisfies the outcome, mark an **Important** duplicate finding and request closing or retargeting the PR.
- If an open PR overlaps materially, mark **Important** unless this PR is clearly the chosen successor and explains why.
- If there is partial prior art, review whether the PR extends it instead of creating a parallel implementation.

**Project standards gate**
- Prefer existing project docs in this order: `CLAUDE.md`, `AGENTS.md`, `docs/conventions/code-standards.md`, `docs/architecture/system-architecture.md`, `docs/requirements/prd.md`, `docs/requirements/roadmap.md`, then nearby package/module docs.
- If no standards doc exists, scan the codebase for naming, structure, package manager, test commands, error handling, file-size limits, i18n, security, and architecture patterns. Without `--fix`, report the missing doc and write nothing. With `--fix`, create `docs/conventions/code-standards.md` with a concise baseline before continuing, and commit it only if it is in scope or required to unblock the review.
- Check the PR against the discovered or generated standards. Do not rely on generic best practices when project standards are available.
- If standards conflict or are stale, cite the conflict and use current code plus repo docs as evidence.

**Strategic necessity gate**
- Review as the project owner/creator/senior maintainer, not only as a code reviewer.
- Ask whether the PR creates clear value: user outcome, roadmap alignment, revenue/profit potential, security improvement, price-positioning leverage, maintainer toil reduction, reliability, or compliance.
- Do not require every PR to make money; bug fixes, security fixes, support-cost reductions, and cleanup with measurable maintenance value count.
- If the PR is correct but unnecessary, duplicates roadmap work, expands scope away from the product direction, or adds maintenance burden without clear value, mark an **Important** product-risk finding.
- If value depends on a business call the code cannot answer, list it as an unresolved question at the end.

### 3. Analyze the diff
- Read every changed file carefully
- For modified files, read the full file (not just the diff) to understand surrounding context
- Check if the changes align with the stated PR purpose

### 4. Check for issues

**Correctness**
- Logic errors, off-by-one, nil/null dereference
- Missing error handling or swallowed errors
- Race conditions in concurrent code
- Edge cases not handled

**Security**
- Injection (SQL, XSS, command, SSRF, path traversal)
- Hardcoded secrets or credentials
- Missing input validation at system boundaries
- Authentication/authorization gaps

**Breaking changes**
- API contract changes (request/response shapes, status codes)
- Database schema changes without migrations
- Config format changes without backwards compatibility
- Removed or renamed exports/public interfaces

**Code quality (anti-slop — terse checklist)**
LLM-assisted PRs commonly introduce code that *runs fine* but pollutes the codebase. Scan the diff for these high-signal patterns:

- New file in dumping-ground dirs (`utils/`, `helpers/`, `lib/common/`, `*manager.ts`) without a clear domain anchor
- Parallel reimplementation of a utility that already exists in the repo (grep for prior art)
- New abstraction (interface + factory + builder) with only one caller — premature
- New config flag for behavior that should be hardcoded
- Defensive paranoia — try/catch around code that cannot throw; null checks on typed-non-null params
- Catch-and-swallow — `catch (e) { console.log(e) }` or `catch { return null }`
- Over-comment — comments paraphrasing code (`// increment counter` next to `counter++`)
- One-line wrappers that add indirection with no value
- Re-implementing stdlib (`chunk`, `range`, `groupBy`) when language or existing dep covers it
- `any` widening, `@ts-ignore`, `// eslint-disable` introduced to silence (not fix) warnings
- Phantom test coverage — tests that exercise lines without meaningful assertions
- Unused imports / exports / parameters / variables introduced
- File grows past the project's size limit (commonly 200 lines) without splitting
- Diff size doesn't match scope ("fix typo" with +800/−60)
- Touches files unrelated to stated purpose
- Commit messages with generic LLM phrasing ("improve code quality and enhance maintainability")

**Load the full taxonomy** in `anti-ai-slop.md` when ANY of:
- diff adds >300 lines, OR
- ≥2 inline anti-slop flags above fire, OR
- PR creates >2 new files in `utils/`/`helpers/`/`lib/common/`, OR
- you cannot confidently judge whether a pattern is genuine YAGNI vs slop

The reference covers: structural slop, micro slop, process slop, how to phrase the finding without becoming an AI-witch-hunt, when NOT to flag, and stack-specific appendix (Go, React/TS, Tailwind).

**Project-specific compliance**
- Use the standards loaded or generated by the Project standards gate
- Check the diff against project conventions for: architecture patterns, ID scoping, SQL store rules, i18n catalogs, UI/CSS conventions, package manager, file-size limits
- See `project-rules-example.md` for a worked example of project-specific compliance rules (Go gateway, React/Tailwind UI)

**Testing**
- Are new code paths covered by tests?
- Do existing tests still pass with these changes?
- Are edge cases tested?
- Watch for phantom coverage (assertions that always pass)

### 5. Summarize findings

Present your review as:

**Summary**: 1-2 sentence overview of what the PR does.

**Risk level**: Low / Medium / High — based on scope, complexity, and breakage potential.

**Mandatory gates**:
- Duplicate / prior implementation: clear | overlap found | duplicate found
- Project standards: docs found | generated baseline | missing/conflicted
- Strategic necessity: clear value | questionable | not justified

**Findings**: List issues found, categorized by severity:
- **Critical**: Must fix before merge (bugs, security, data loss)
- **Important**: Should fix (logic issues, missing validation, *structural* AI slop)
- **Suggestion**: Nice to have (style, minor improvements, *micro* AI slop)

> One severity scale: Critical, Important, Suggestion. A finding reported on a High/Medium/Low scale (for example by the `code-reviewer` agent) maps Critical to Critical and High to Important, both blocking (`--fix` collects Critical and Important), and Medium and Low to Suggestion.

> Anti-slop severity rule: **structural** slop (new dumping-ground file, parallel reimpl, abstraction with one caller, schema change without migration, large file growth) → **Important**. **Micro** slop (over-comments, defensive paranoia, one-line wrappers) → **Suggestion**. This keeps `--fix` from churning the diff with cosmetic rewrites the original author won't recognize.

**Verdict**: One of:
- **Approve** — No critical or important issues found
- **Request changes** — Critical or important issues need addressing
- **Comment** — Minor suggestions only, safe to merge as-is
