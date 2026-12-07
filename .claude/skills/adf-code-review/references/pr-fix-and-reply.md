# PR Fix Loop and Reply (`--fix`, `--reply`)

Load this in PR mode when `--fix` or `--reply` is present (`/adf-code-review <PR> [--fix] [--reply]`). Without either flag PR mode is review-only (`input-mode-resolution.md`).

- **Fix loop** (`--fix`): review, fix actionable findings, resolve conflicts, commit and push, watch PR checks to a terminal state, then re-review. Repeat until no actionable findings remain and required CI is green, or a true external blocker remains.
- **Reply** (`--reply`): after the review (or after the fix loop converges), post the final review to the PR with `gh pr review`.

Flags compose and their order does not matter. Strip them to get `PR_REF`.

## PR context

Fetch the metadata the loop needs: `gh pr view "$PR_REF" --json number,title,body,author,baseRefName,headRefName,headRefOid,mergeStateStatus,additions,deletions,changedFiles,statusCheckRollup` and `gh pr checks "$PR_REF"`. Read the diff as `input-mode-resolution.md` says (it covers large PRs). The PR number may be bare (`123`), `#123` or a URL; with none, use the current branch's PR (`gh pr view` with no argument).

## Fix loop mode (`--fix`)

When `--fix` is present, complete the review and then run this convergence loop. Do not stop at "code review clean" while merge conflicts or failing/pending checks remain.

### 1. Build the blocking set

Collect every blocker before fixing:
- Mandatory gate blockers: duplicate/prior-work conflicts, missing or generated standards that affect the PR, and strategic-necessity findings marked **Important**.
- Code review findings from this review: all **Critical** and **Important** findings, plus **Suggestion** findings that are concrete, low-risk, and tied to PR scope.
- Merge conflicts, stale branch state, or unknown mergeability from `gh pr view "$PR_REF" --json mergeStateStatus,baseRefName,headRefName,headRefOid`.
- CI failures, pending checks, and skipped required checks from `gh pr checks "$PR_REF"` and `statusCheckRollup`.

For failing checks, inspect the exact run/job with `gh run view <run-id> --json status,conclusion,jobs` and, when needed, `gh run view <run-id> --job <job-id> --log`. Copy the exact failing command and error into the blocker list.

If there are no actionable findings, no merge blockers, and all required PR checks are green, stop and report **Approve**.

### 2. Check out and verify the PR head

Before making fixes, ensure the worktree is on the PR head branch:
- Prefer `gh pr checkout "$PR_REF"` when the current user has write access to the PR head.
- If the PR comes from a fork or checkout fails, use `gh pr view "$PR_REF" --json headRepositoryOwner,headRepository,headRefName,headRefOid` plus `git fetch` to check out the head SHA read-only.
- After checkout, verify `git rev-parse HEAD` matches the PR `headRefOid` before editing.
- If the PR head cannot be checked out with write access, record a fork/no-write external blocker instead of committing to the wrong branch.

Before each `adf-git cp`, re-check that `git rev-parse --abbrev-ref HEAD` and `git rev-parse HEAD` still match the PR head branch/SHA or the expected local fix commit descendant.

### 3. Fix code and config blockers

Fix every blocker at its root cause, following `.claude/rules/development-rules.md` and `.claude/rules/primary-workflow.md`: prove the cause before changing behavior; for a behavior bug, add a regression test that fails without the fix (for lint, type, config or a merge conflict, the failing check is the test); re-run each failing check's exact command locally until it passes; review the diff. Hand a non-obvious cause to the `debugger` agent first. Work from the exact evidence:
- PR reference, base branch, head branch, head SHA, merge state
- changed files and affected owners/modules
- each mandatory gate result and review finding: severity, file path/PR link when available, expected behavior, actual behavior, why it matters
- each failing check: workflow, run id, job id, failing step, command, and exact error
- conflict files if merge/rebase reports conflicts
- constraints: preserve PR scope, avoid unrelated refactors, keep public contracts backward compatible unless the finding requires a contract change

If a blocker is external state such as missing credentials, service outage, unavailable approval, or a secret value not present anywhere accessible, record it as an external blocker instead of weakening tests or hiding the failure.

### 4. Resolve conflicts

If the PR is not mergeable because the branch is stale or conflicted:
- `git fetch origin`
- inspect base/head from PR metadata
- merge `origin/<baseRefName>` into the PR head; never rebase a pushed branch (it needs a force push, which the flow forbids)
- when the head is `release/*`, use `node .claude/skills/adf-git/scripts/git-flow.cjs back-merge` instead of a plain merge; it handles version and CHANGELOG conflicts
- resolve every conflict in real files, run relevant tests, then commit

Never mark the loop complete while `mergeStateStatus` still indicates conflicts.

### 5. Commit, push, and watch CI

After fixes verify locally, activate:

```
adf-git cp
```

This stages, commits, and pushes the fixes to the PR head branch. Do not run `adf-git cp` if verification failed, secrets are detected, or the working tree contains unrelated user changes.

Then watch all PR checks:
- Start with `gh pr checks "$PR_REF"`.
- If any check is pending, watch or poll until every check is terminal, bounded by the repository's normal CI duration. If there is no known duration, use a 30-minute ceiling for the same head SHA.
- If any check fails, inspect logs, add the failure to the blocking set, and loop back to Step 1.
- If rerunning is appropriate for a clearly transient infrastructure failure, use `gh run rerun <run-id> --failed`, then watch the rerun. Do not rerun to hide deterministic failures.
- If required checks remain queued, pending, or skipped at the timeout without new log evidence, classify them as external CI blockers with run/job links and stop the loop.

All required CI must be green before an **Approve** verdict in `--fix` mode.

### 6. Re-review

After a push and green checks, run `/adf-code-review <PR_REF> --fix` again (carrying `--reply` if it was originally set) and repeat the loop.

Stop successfully only when all of these are true:
- no actionable review findings remain
- no merge conflicts remain
- all required PR checks are green

Stop blocked only when one of these is true:
- an external blocker remains that cannot be solved from the repo or available credentials
- the same blocker survives 3 consecutive fix attempts, which means the approach is not converging

If `--reply` is present, post only the final re-review when the loop stops. Include iterations, commits pushed, final verdict, CI state, conflicts state, remaining findings, and unresolved blockers/questions.

Final output for `--fix` mode:
- number of review/fix/CI iterations
- final verdict
- commits pushed
- current PR head SHA
- merge/conflict state
- CI state with failed run/job links if any
- remaining findings, if any
- blockers or unresolved questions at the end

## Reply mode (`--reply`)

When `--reply` is present, post the review back to GitHub as a formal review after the review (review-only) or after the fix loop converges (`--fix`).

### 1. Pre-flight checks

Run these checks. On any failure, **fall back to printing the review locally** and warn the user — never fail the whole skill:

```bash
command -v gh >/dev/null 2>&1 || { echo "gh CLI not installed — printing review locally"; exit 0; }
gh auth status >/dev/null 2>&1 || { echo "gh not authenticated — printing review locally"; exit 0; }
```

### 2. Build the review body

Construct the full markdown body containing the summary, mandatory gate results, risk level, findings (by severity), and verdict. Append a single-line footer for traceability:

```
*Posted by /adf-code-review at <ISO-8601 UTC timestamp>*
```

Use `date -u +"%Y-%m-%dT%H:%M:%SZ"` for the timestamp.

**Length cap**: GitHub limits comment bodies to ~65,536 chars. If the body exceeds 60,000 chars, truncate the *Findings* section and append `[truncated — N findings omitted; see local output]` so the reviewer knows to consult the full chat output.

### 3. Map verdict to gh flag

| Verdict | gh command |
|---|---|
| Approve | `gh pr review "$PR_REF" --approve --body-file -` |
| Request changes | `gh pr review "$PR_REF" --request-changes --body-file -` |
| Comment | `gh pr review "$PR_REF" --comment --body-file -` |

Pipe the body via stdin to avoid shell-quoting issues with backticks and code blocks.

### 4. Self-PR fallback

GitHub blocks approving your own PR. If `gh pr review --approve` exits non-zero with a self-review error (HTTP 422, message matching "Can not approve your own pull request"), retry as a neutral formal review:

```bash
gh pr review "$PR_REF" --comment --body-file -
```

The review still lands in the timeline; the verdict text inside the body still reads "Approve". Note the downgrade in the chat output.

### 5. Composition with `--fix`

In `--fix --reply` mode, post **only the final re-review** when the loop converges. Iteration history lives in the commit log; the PR conversation stays clean.

If the loop terminates due to a blocker (non-converging, a fix that cannot be made, CI unresolvable), still post the final review — but the verdict will reflect remaining findings (likely **Request changes** or **Comment**), and the body should include the blocker so the human reviewer knows where to take over.

### 6. Idempotency

V1 does not dedupe. Re-running `/adf-code-review 123 --reply` posts a fresh review each time. The traceability footer (step 2) is the seed for future dedup work but is not consumed here.

## Final output (`--fix` or `--reply`)

After all modes complete, report to the chat:

- Verdict (Approve / Request changes / Comment)
- Duplicate/prior implementation result
- Project standards result
- Strategic necessity result
- Iteration count if `--fix` ran
- Commits pushed if `--fix` ran
- Whether `--reply` succeeded, fell back, or printed-locally
- Remaining findings or blockers
- Unresolved questions, if any
- When the PR is still open and CI is pending or more review is expected, one line on watching it (Claude Code): `/adf-loop-setup install pr-maintenance` once, then `/loop` in a session of its own
