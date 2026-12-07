# Skill Pipelines

Use this reference to chain skills around GitHub as the handoff ledger.

## Intake To Plan

```text
adf-git (issues) -> Explore -> researcher -> adf-plan
```

1. `adf-git` (issues): create or update issue with outcome, constraints, labels, project fields.
2. `Explore` agent: locate repo files and risks; comment findings back to issue.
3. `researcher` agent or `/adf-docs-seeker`: research unstable APIs or external dependencies; attach report link.
4. `adf-plan`: create implementation plan; link plan path in issue.

## Plan To Code

```text
adf-git (issues) -> adf-cook -> adf-test -> adf-code-review -> adf-git
```

1. Move issue/project status to In Progress.
2. `adf-cook`: implement scoped work.
3. `adf-test`: run test suite; comment evidence.
4. `adf-code-review`: review changed code; create follow-up issues for non-blocking items.
5. `adf-git cp`: commit/push branch; link commit to issue.

## Bugfix

```text
adf-git (issues) -> fix at the root cause (debugger agent when unclear) -> adf-test -> adf-code-review <PR> --fix
```

Use when GitHub issue/CI/PR reports breakage. Keep the root cause, failing command, and fixed verification in the issue comments.

## Release

```text
adf-git (issues) -> adf-git ship [beta|official] -> adf-code-review <PR> --fix --reply -> adf-git (issues)
```

1. Ensure issue has release scope and acceptance criteria.
2. Run ship mode requested by user.
3. Review PR and fix actionable findings.
4. Add final issue comment with PR URL, checks, remaining follow-ups.

## Human Handoff

```text
adf-git (issues) -> adf-brief
```

Use when another human or session needs continuation:

- `adf-brief`: summarize branch/worktree/unfinished work.
- `project-manager` agent: reconcile local plan status if plans exist.
- `adf-git` (issues): write canonical handoff comment and update Project `Next Action`.

## Automation Ideas

- Auto-label new issues with `status:triage`.
- Move issue to Ready when required fields/checklist exist.
- Mark Blocked when label `agent:human-needed` appears.
- Comment on stale In Progress items with last PR/check evidence.
- Generate weekly status issue from project items and CI runs.
- Open follow-up issue when PR review marks deferred work.
