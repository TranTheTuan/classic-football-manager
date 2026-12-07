# Risk Verdict

A short, saved GO / CAUTION / STOP call on a proposed change before the phases are written. Use it when the change touches auth, money, personal data, a migration, a public API or contract, or infrastructure, or when the user asks whether a change is safe to make. Skip it for small or already-decided work.

## Lenses

Read the code the change touches first (grep the affected symbols); a claim about the code needs a `file:line`. Look at the proposal from each lens on its own, then compare:

| Lens | Asks |
|---|---|
| Architecture | Does it fit the current design? What new coupling or migration does it add? |
| Security | What can be abused? Where is data exposed? Are auth boundaries kept? |
| Performance | Latency, query count (N+1), memory, payload or bundle size |
| User impact | Error and empty states, accessibility, behaviour existing users rely on |
| Skeptic | Which assumption could be wrong? What is the simplest alternative, including doing nothing? |

## Verdict

- **GO**: no Critical or High risk left open.
- **CAUTION**: risks exist, and each has a concrete mitigation that becomes a phase step or acceptance check.
- **STOP**: one finding breaks the approach: an auth bypass or data exposure with no mitigation, a design that needs rework, a cost with no workaround, or a false assumption the whole proposal rests on. Do not write phases; report the finding and the options.

## Output

Write the verdict into `plan.md` as a `## Risk Verdict` section, or into a report under the reports path when the user wants the verdict without a plan:

```markdown
## Risk Verdict: GO | CAUTION | STOP

| Risk | Lens | Severity | Evidence | Mitigation (phase) |
|---|---|---|---|---|
| Session not revoked on password change | Security | High | src/auth/session.ts:42 | Revoke all sessions on change (phase 2) |

**Lenses disagree on:** <topic: the two views and which one the plan follows, or "None">
```

Each CAUTION mitigation must appear in the named phase's steps or `acceptance`. Record a trade-off the verdict settles under `## Decisions`.
