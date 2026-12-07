---
name: adf-git
description: "Git and GitHub work under the project's git workflow: commits, pushes, PRs, shipping a finished branch, merges, releases, hotfixes, CI setup, secret checks, and GitHub Issues and Projects."
user-invocable: true
when_to_use: "Invoke for commits, PRs, shipping a finished branch, merges, releases, hotfixes, any branch or tag decision, or GitHub Issues and Projects work."
category: dev-tools
keywords: [git, commits, staging, PR, ship, merge, merge-pr, release, hotfix, back-merge, ci, github, issues, projects, handoff]
argument-hint: "cm|cp|pr|ship|merge|merge-pr|release cut|release ship|release status|hotfix|back-merge|setup-ci|refresh-settings|issues [args]"
metadata:
  author: adf
  version: "3.0.0"
---

# Git Operations

The process is the project's, not this skill's: `docs/conventions/git-workflow.md` says how the team works, the `git` section of `.claude/config/adf-config.json` holds the values, and `node .claude/skills/adf-git/scripts/git-flow.cjs` (below: `git-flow`) applies them. Run `git-flow --help` for every command.

## Before any commit, branch, PR, merge or release step

1. Read `docs/conventions/git-workflow.md` (it may add project-specific duties).
2. Run `git-flow status`: the flow, the active release, and where this branch's PR goes and how it merges. Never restate or guess these rules.
3. When a hook asks or denies, stop and report its reason. Do not reach the same result another way.

In a workspace (`adf-workspace.json` at the project root), follow `references/workspace-commits.md` instead of the single-repo steps.

## Operations

With no argument, ask with `AskUserQuestion` (header "Git Operation") which of these to run.

| Operation | What to do |
|---|---|
| `cm` | Stage by name and commit (rules below) |
| `cp` | `cm`, then push. A new `feat/`, `fix/` or `hotfix/` branch gets its PR at once |
| `pr [to] [from]` | `git-flow check-pr --base <to> --head <from>`, then `gh pr create --draft` against the target `git-flow status` prints, as soon as the branch has a commit; mark it ready (`gh pr ready`) when done. Title in commit format with no version number; body: summary bullets and a test plan. Compare remote branches (`origin/<base>...origin/<head>`), not the working tree |
| `ship` | Merge the target, test, review, docs, commit, push, open the PR: `references/workflow-ship.md` |
| `merge [to] [from]` | Only into your own branches, from `origin/<from>`. Refuse when `<to>` is the main branch or a `release/*`: that goes through a PR, and main reaches a release by `back-merge` |
| `merge-pr <PRs>` | Review with `/adf-code-review <PR> --fix --reply`, label, merge with the flow's strategy once checks pass, watch CI: `references/workflow-merge-pr.md` |
| `release cut <x.y.z>` | `git-flow cut-release <x.y.z>` (or `--next minor\|patch`; `--dry-run` first) |
| `release ship` | `git-flow changelog --write` on the release, commit and push, `check-pr`, release PR into main, merge when green (merge commit in a release train), confirm the tag CI made |
| `release status` | `git-flow status` |
| `hotfix <issue>` | Branch from `origin/<main>`, fix, `git-flow bump-version --branch`, commit both, PR into main, squash when green, then `back-merge` |
| `back-merge` | On the release: `git pull --ff-only`, `git-flow back-merge` (version files keep the release's version, CHANGELOG keeps both sides), push |
| `setup-ci` | `git-flow setup-ci` (`--check` reports drift): `references/project-customization.md` |
| `refresh-settings` | `git-flow refresh-settings`: after a change to the `git` settings, rewrites the settings block of the project's `git-workflow.md` (an edited block is left alone); no install needed |
| `issues [task]` | GitHub Issues, Projects boards, labels and handoff status: `references/ghpm/ghpm.md` |

Command details, error codes and edge cases (half-cut releases, `--next`, version files): `references/release-and-hotfix.md`.

Run mechanical commit, push and PR steps through the `git-manager` subagent to keep verbose output out of the main context. `merge-pr` and `release ship` run in the main session: they review and edit code and need the user's go-ahead. `ship` also runs in the main session because it delegates tests, review and docs to subagents; it asks only at the stops listed in `references/workflow-ship.md`.

## Starting a branch

`git fetch origin`, then `git checkout -b feat/<name> "origin/$(git-flow pr-target --head feat/<name>)"` (in a release train that is the active release; `hotfix/*` starts from main). `feat/`, `fix/`, `hotfix/` and `release/` are fixed prefixes; `chore/`, `docs/` and `refactor/` follow the feature rules.

## Commits

- **Stage by name.** `git add -- <path> ...` for the files this change owns; never `git add -A`, `git add .`, `git add :/` or `git commit -a`. Leave unrelated changes alone; they belong to whoever made them.
- **Split** when types mix (feat and fix, code and docs), scopes are unrelated, config or deps mix with code, or more than about 10 unrelated files move.
- **Message:** conventional shape, no AI attribution (ADF policy); types, scopes, length and ids from the project's `git-workflow.md` Commits section; the hook checks shape, types, 72 characters, period, AI attribution.
- **Secrets.** In Claude Code the `commit-guard` hook asks on real credential formats; if it asks, unstage the file (`git restore --staged <file>`) and move the value to an untracked `.env`. Outside Claude Code (Codex, Antigravity, other agents), hooks do not run: before each commit, unless the user installed the native pre-commit hook, run
  `git diff --cached | grep -iE "(AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----|(mongodb|postgres|mysql|redis)://[^ :/]+:[^ @]+@|[A-Za-z_-]*(key|token|secret|passw(or)?d|pwd)[\"']?[ ]*[:=][ ]*[\"']?[A-Za-z0-9_/+=.-]{16,})"`
  and stop on a match. Never commit `.env` files, keys or credential files.

## Pushes

- A direct push to the main branch carries only `chore` commits on `git.directPush.paths` (`git-flow check-push --range origin/<main>..HEAD`); everything else goes through a PR.
- Never force-push the main branch or a `release/*`, and never delete them by hand. Force-push your own feature branch only when the user asks, with `--force-with-lease`.
- Rejected as non-fast-forward: on your own branch, `git pull --rebase` and push again; on a shared or pushed release branch, merge instead.

## Output
```
✓ staged: N files (+X/-Y lines)
✓ security: passed
✓ commit: HASH type(scope): description
✓ pushed: yes/no
✓ PR: #N -> <target> (draft|ready)
```

## Native hooks (offer once)
ADF's hooks are Claude Code hooks; other tools skip them. When the project has no ADF `pre-push` or `pre-commit` hook, offer once: `git-flow install-git-hooks` (add `--chain` to keep an existing hook). Only the user runs it. `outdated` means a hook calls a script that is gone, so it checks nothing: show the printed fix and write nothing.

## References

| Task | Reference |
|------|-----------|
| Releases, hotfixes, back-merge, versions, tags, error codes | `references/release-and-hotfix.md` |
| Ship a finished branch | `references/workflow-ship.md` (`ship-auto-detect.md`, `ship-pr-template.md`) |
| Merge PRs | `references/workflow-merge-pr.md` |
| Commit across workspace members | `references/workspace-commits.md` |
| Per-project settings, CI setup | `references/project-customization.md` |
| Traps seen in practice | `references/operational-traps.md` |
| GitHub Issues, Projects boards, labels, handoff status | `references/ghpm/ghpm.md` |

## Workflow Position

**Typically follows:** `/adf-code-review` (`/adf-git ship` after review passes), `/adf-cook` (commit and PR the change)
