---
name: adf-brainstorm
description: "Brainstorms before code: a decision report with 2-3 options and a recommendation, or a feature spec for a new feature or vague requirement."
when_to_use: "Invoke when an architecture, stack, feasibility or refactor choice, or a new or vague feature, needs thinking through before planning."
user-invocable: true
license: MIT
argument-hint: "[--html] [--wiki] [topic, problem or feature]"
category: utilities
keywords: [brainstorm, architecture, trade-offs, tech-stack, feasibility, features, requirements, spec, socratic]
metadata:
  author: adf
  version: "3.0.0"
---

# Brainstorm

Think a decision or a feature through with the user, with honest feasibility and trade-offs, and write it down so `/adf-plan` can build on it. Do not implement anything and do not invoke implementation skills; the only transition is to `/adf-plan`.

## Pick the output

| Request | Output |
|---|---|
| Architecture, tech stack, feasibility, performance or scaling strategy, refactor approach | **Decision report**: 2-3 options with trade-offs and a recommendation |
| A new feature, product or UX decision, or a vague requirement | **Feature spec**: requirements, design and testing approach |

When a request has both, write the spec and put the technical decision in it as a section. Say which output you chose in the first reply.

## Size the process to the decision

A small, reversible decision gets a short answer: the findings, the requirements in a few lines, the options and the recommendation, in one reply. Spend more rounds only where the decision is costly to reverse, crosses modules, or the requirements are still vague. Do not run phases for their own sake: in ADF's A/B rounds, forcing the full process on small decisions added about a quarter more cost without a better outcome.

## Flags

| Flag | Effect |
|------|--------|
| `--html` | After the markdown report or spec is written, also write a self-contained editorial HTML version (same directory and stem) per `references/editorial-magazine-html.md`. |
| `--wiki` | After the local files exist, publish them per `references/wiki-publish.md`; skip with a stated reason when `agentwiki` is unavailable. |

Strip flags from the topic. Record requested modes in the report metadata. Forward `--html`/`--wiki` to `/adf-plan` only when the user asks for the plan in that mode.

## Hard gates

Read `references/hard-gates.md` at the start and follow it: (1) no implementation before approval, (2) scout first, (3) exact requirements, (4) scope check, (5) present before ask.

## Unattended runs

When nobody can answer, follow the Modes section of `CLAUDE.md` (decide, never wait); here, record each chosen option under `## Decisions` in the report or spec.

## Principles

- YAGNI, KISS, DRY: the simplest option that meets the requirements wins unless you can name what it fails.
- Brutal honesty: if an idea is unrealistic, over-engineered or likely to cause trouble, say so and why.
- Challenge assumptions; the best answer is often not the one first proposed.
- Each question must eliminate an implementation path; prefer multiple choice grounded in what the scout found.
- Consider end users, developers, operations and the business.
- Design for isolation: small units with one purpose and clear interfaces. In an existing codebase follow its patterns and refactor only what is in the way.

## Tools

- The built-in `Explore` agent, Grep and Read for the codebase; `./docs` and `./plans` for project state.
- `adf-docs-seeker` for current library docs; `WebSearch` for prior art.
- The `planner` agent for best-practice research, `docs-manager` for existing constraints.
- `Read` for mockups and screenshots; `psql` for the current schema and data.

## Process

1. **Scout** (gate 2): scan the code, docs and recent commits; give the 3-6 bullet summary before any question.
2. **Scope check** (gate 4): flag and decompose multi-subsystem requests first; each sub-project gets its own cycle.
3. **Problem first**: when the request is a proposed solution, roadmap item or preselected feature, apply `references/problem-first.md`: name the underlying problem, challenge assumptions, give at least three framings. Skip when the problem is stated with evidence.
4. **Requirements** (gate 3): ask until output, acceptance, scope boundary, constraints and touchpoints are concrete. For a feature spec, ask one question per message, prioritized and formatted per `references/dynamic-questioning.md`.
5. **Research and analysis**: gather what the options depend on; check feasibility before endorsing anything.
6. **Options** (gate 5): present 2-3 approaches with pros, cons and cost, lead with your recommendation, then capture the choice.
7. **Design** (feature spec): present architecture and components, data flow and interfaces, error handling, testing approach, each scaled to its complexity; get approval as you go.
8. **Write it**: save the report or spec at the path from the `## Naming` section of the injected context; with `--html`/`--wiki`, add those outputs.
9. **Self-review** (feature spec): scan for placeholders (TBD, TODO), contradictions, scope too big for one plan, and requirements that read two ways; fix inline. Then ask the user to review the spec at its path and wait for the answer; on requested changes, edit the spec and run this self-review again. Unattended, decide and record instead of waiting.
10. **Hand off**: ask whether to create a plan. If yes, run `/adf-plan` with the report or spec path (`/adf-plan --tdd` when the change refactors existing behavior or touches critical logic). If no, end.

Write a journal entry ("Journal Entries" in `documentation-management.md`) only when the user asks or the decision followed a notable setback.

## Report contents

Decision report:
- Problem statement and requirements
- Options with pros and cons; the recommendation and why
- Implementation considerations and risks
- Success metrics and validation criteria
- Next steps and dependencies

Feature spec, in addition:
- User stories
- Design: architecture, components, data flow, interface contracts and boundaries
- Error handling and edge cases; testing strategy

Both:
- The problem-first sections before the options, when that step ran
- `## Decisions` for choices made unattended
- The HTML path and wiki URLs (or the exact skip reason) when requested

Prefer brevity over full sentences.

## Anti-patterns

| Anti-pattern | Why |
|---|---|
| Solutions before understanding the problem | Solves the wrong problem |
| Assumed requirements | Wrong output |
| Over-engineering the first version | Delays value |
| Several questions in one message | Overwhelms the user |
| Template questions | Miss project-specific concerns |
| A long process for a small decision | Costs time without changing the outcome |

## Workflow Position

**Typically follows:** the `debugger` agent (diagnosed issues)
**Typically precedes:** `/adf-plan` (plan the agreed solution)
