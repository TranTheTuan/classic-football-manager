# Skill Routing

Use this file only when choosing between installed ADF skills. For the order of
steps in a multi-step task, read `workflow-routing.md` after choosing the
primary skill.

## Routing Rules

- If the user names a skill, use that skill.
- Pick one primary skill per distinct intent. Mention secondary skills only as
  follow-up helpers.
- If two skills overlap, prefer the more specific domain skill over a generic
  workflow skill.
- If no row fits, compare the candidate skills' `when_to_use` lines in the
  skill listing.

## Planning, Requirements, and Delivery

| User intent | Primary skill |
|---|---|
| Start a new project from scratch | `/adf-bootstrap` |
| Debate architecture, stack, or feasibility; shape a new feature into a spec | `/adf-brainstorm` |
| Edge cases and test scenarios for a feature | `/adf-scenario` |
| Phased implementation plan; GO / CAUTION / STOP risk verdict before a risky change | `/adf-plan` |
| Implement a feature or plan | `/adf-cook` |
| Functional spec and use cases | `/adf-specs` |
| Test cases from use cases, CSV/JSON export | `/adf-test-cases` |
| Fix a concrete bug, error, or CI failure | no skill: fix it directly, following `development-rules.md` (prove the cause, a regression test that fails without the fix); the `debugger` agent for a non-obvious cause |
| Root-cause investigation without a fix yet | the `debugger` agent |
| Review a diff, commits, local changes or a GitHub PR; on a PR, fix findings until CI is green (`--fix`) or post the review (`--reply`) | `/adf-code-review` |
| Ship a finished branch: merge target, test, review, docs, commit, PR | `/adf-git ship` |
| GitHub issue to PR in one run | `/adf-cook` with the issue (or fix a bug directly), then `/adf-git ship` |
| Commit, push, PR, merge, release, or hotfix | `/adf-git` |
| GitHub Issues, Projects boards, labels, handoff status | `/adf-git issues` |
| Isolated git worktree | `claude --worktree` or the `EnterWorktree` tool; `git worktree list/remove/prune` to clean up; in a workspace, `/adf-workspace` (`member-worktrees.cjs`) |
| Status or handoff report, next steps | the `project-manager` agent; the user can also run `adf-brief` (plan status sync stays in cook's Finalize) |

## Frontend and UI

| User intent | Primary skill |
|---|---|
| Replicate a mockup or screenshot, or build a polished visual page | the `frontend-design@claude-plugins-official` plugin |
| Choose color, typography, or layout | ask directly; `/adf-design-system` when the project keeps tokens |
| Design tokens, component catalog, themes | `/adf-design-system` |
| Clickable HTML mockups from requirements | `/adf-design-mockup-create` |
| Review a UI design for UX or accessibility guidelines | the `ui-ux-designer` agent |

## Codebase Understanding

| User intent | Primary skill |
|---|---|
| Locate files, understand or summarize the codebase | the built-in `Explore` agent, or Grep |
| Set up or check a multi-repo workspace | `/adf-workspace` |

## Infrastructure and Security

| User intent | Primary skill |
|---|---|
| Deploy or environment work | `.claude/rules/deployment.md` and `docs/conventions/deployment.md` |
| Docker, Kubernetes, Helm, CI/CD, or cloud ops | `.claude/rules/stack-docs.md`, the vendor's plugin, or `/adf-docs-seeker` |
| Security review of pending changes | `/security-review` (built in) |
| Secret, dependency, or vulnerability scan | `/adf-quality-gates` (quick scan) |
| Quality gates before review or push | `/adf-quality-gates` |

## AI, MCP, and Browser Automation

| User intent | Primary skill |
|---|---|
| Test generic browser workflows (clean session) | `/adf-test` (Playwright) |
| Work in the user's own browser, only when they ask | Claude in Chrome, new tab |

## Testing, Docs, and Media

| User intent | Primary skill |
|---|---|
| Run tests, coverage, or TDD gates | `/adf-test` |
| Playwright, Vitest, k6, load, visual or accessibility tests, accessibility audit of a page | `/adf-test` (`adf-test/references/web-testing/web-testing.md`) |
| Project docs init/update/summarize | `/adf-docs` |
| Library/framework docs lookup | `/adf-docs-seeker` |
| Rendered diagrams (SVG/PNG) for docs, slides or posts | `/adf-tech-graph` |
| Mermaid block in Markdown | Write it directly; `adf-tech-graph/references/mermaidjs-v11/mermaidjs-v11.md` only for v11 syntax details or `mmdc` rendering |

## Stack and Platform Work

ADF ships no per-stack skills: a copied stack doc goes stale, and a loaded one stops Claude from checking the real docs. For code against any library, framework, platform or vendor API (React, Next.js, Tailwind, shadcn/ui, TanStack, Better Auth, Stripe, SePay, Shopify, Expo, PostgreSQL, MongoDB...), follow `.claude/rules/stack-docs.md` in this order:

1. Read the version from the lockfile or manifest.
2. Follow the project's `docs/conventions/<stack>.md` or `docs/conventions/stack-notes.md` when it exists.
3. Use the vendor's own skill or plugin when it is installed (for example `vercel:nextjs`, `vercel:shadcn`, `vercel:react-best-practices`).
4. Otherwise `/adf-docs-seeker` for the vendor's `llms.txt` or context7, matching that version.
5. Otherwise the official docs on the web.

The workflow skill stays the same: `/adf-cook` to build, a direct fix to repair, the `frontend-design@claude-plugins-official` plugin for polished UI.

| User intent | Primary skill |
|---|---|
| Library or framework docs for the pinned version | `/adf-docs-seeker` |
| Build features on a stack (web, mobile, backend, auth, payments, data) | `/adf-cook`, with `.claude/rules/stack-docs.md` |
