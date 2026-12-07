---
name: spec-compliance-review
description: First-pass review checking implementation matches spec/plan requirements before quality review
---

# Spec Compliance Review

## Purpose

Verify implementation matches what was requested BEFORE evaluating code quality.
Well-written code that doesn't match requirements is still wrong.

## When to Use

- After implementing features from a plan
- Before code quality review pass
- When plan/spec exists for the work being reviewed

## Process

1. **Load the plan**: `plan.md` and the phase files that defined this work. ADF plans list every rule as `R1..Rn` under `## Requirements`, with final choices under `## Decisions` and rejected ideas under `## Out of scope`. A plan without R items (written before plans had them) uses its acceptance or success criteria instead. Without a plan, use the spec or request the work came from.
2. **List requirements**: one row per R id the reviewed phases cite in their own `## Requirements` (`Covers R1, R2`), or per R id of `plan.md` when the whole plan is under review or its phases cite none; plus each Decision the change had to follow. An R that only a phase not yet built cites is LATER, not MISSING. Zero rows is not a pass: say what was missing to check against.
3. **Check each row** against the code and the tests:
   - Implemented with the exact values, and a test covers it? → PASS, citing `file:line` and the test name
   - Implemented but untested? → UNTESTED
   - Missing, or values differ (a limit, code, rounding, boundary)? → MISSING
   - Decision not followed? → MISSING
4. **Check for extras**: behavior no R or Decision asks for, or anything listed under `## Out of scope`, is EXTRA.
5. **Verdict:**
   - Every row PASS, UNTESTED or LATER, and no out-of-scope work → PASS → proceed to quality review, with the UNTESTED rows as warnings
   - Any MISSING → FAIL, counted as a critical finding → implementer fixes → re-review
   - UNTESTED rows → warning: add the test or say why it cannot be tested
   - Out-of-scope work → critical; other unjustified extras → WARN → discuss with user

## Checklist Template

| R | Requirement | Status | Evidence |
|---|-------------|--------|----------|
| R1 | [from plan.md] | PASS/UNTESTED/MISSING/LATER/EXTRA | [file:line, test name] |

## Red Flags

- Skipping spec review because "code looks good"
- Checking "the plan" as a whole instead of each R id
- Accepting extra features without spec justification
- Treating spec review as optional
- Reviewing code quality before confirming spec compliance
