---
name: adf-test
description: "Runs and writes unit, integration, e2e and UI tests (Playwright, Vitest, k6): coverage, build checks, visual, accessibility and load tests, flaky tests and QA reports."
user-invocable: true
when_to_use: "Invoke for running or designing validation suites, including Playwright e2e, k6 load, visual, or accessibility tests."
category: utilities
keywords: [test, unit, integration, e2e, coverage, Playwright, Vitest, k6, accessibility, load-testing]
argument-hint: "[context] OR ui [url]"
metadata:
  author: adf
  version: "1.0.0"
---

# Testing & Quality Assurance

Comprehensive testing framework covering code-level testing (unit, integration, e2e), UI/visual testing via browser automation, coverage analysis, and structured QA reporting.

## Default (No Arguments)

If invoked with context (test scope), proceed with testing. If invoked WITHOUT arguments, use `AskUserQuestion` to present available test operations:

| Operation | Description |
|-----------|-------------|
| `(default)` | Run unit/integration/e2e tests |
| `ui` | Run UI tests on a website |

Present as options via `AskUserQuestion` with header "Test Operation", question "What would you like to do?".

## Core Principle

Do not ignore failing tests. Fix root causes, not symptoms; mocks or workarounds that only make the build pass hide real defects.

## When to Use

- **After implementation**: Validate new features or bug fixes
- **Coverage checks**: Ensure coverage meets project thresholds (80%+)
- **UI verification**: Visual regression, responsive layout, accessibility
- **Build validation**: Verify build process, dependencies, CI/CD compatibility
- **Pre-commit/push**: Final quality gate

## Workflows

### 1. Code Testing (`references/test-execution-workflow.md`)

Execute test suites, analyze results, generate coverage. Supports JS/TS (Jest/Vitest/Mocha), Python (pytest), Go, Rust, Flutter. Includes working process, quality standards, and tool commands.

**Load when:** Running unit/integration/e2e tests, checking coverage, validating builds

### 2. UI Testing (`references/ui-testing-workflow.md`)

Browser-based visual testing via Playwright (clean browser), or repeatable Playwright/Vitest/k6 tests (`references/web-testing/web-testing.md`). Covers screenshots, responsive checks, accessibility audits, form automation, and console error collection.

**Load when:** Visual regression testing, UI bugs, responsive layout checks, accessibility audits

### 3. Web Test Automation (`references/web-testing/web-testing.md`)

Write and run Playwright e2e and component tests, Vitest unit and integration tests, k6 load tests, accessibility (axe, WCAG), security, visual regression, Core Web Vitals, cross-browser and mobile-gesture tests. Scripts: `scripts/init-playwright.cjs` (Playwright setup) and `scripts/analyze-test-results.cjs` (one summary of Playwright, Vitest and JUnit results).

**Load when:** Writing or fixing Playwright/Vitest/k6 tests, flaky tests, load tests, accessibility or security test suites

### 4. Report Format (`references/report-format.md`)

Structured QA report template: test results overview, coverage metrics, failed tests, performance, build status, recommendations.

**Load when:** Generating test summary reports

## Quick Reference

```
Code tests     → test-execution-workflow.md
  npm test / pytest / go test / cargo test / flutter test
  Coverage: npm run test:coverage / pytest --cov

UI tests       → ui-testing-workflow.md
  Screenshots, responsive, a11y, forms, console errors
  Auth: project-native test setup; the user's real browser only when asked

Web tests      → web-testing/web-testing.md
  Playwright, Vitest, k6, a11y (axe), security, visual, Core Web Vitals

Reports        → report-format.md
  Structured QA summary with metrics & recommendations
```

## Working Process

1. Identify testing scope from recent changes or requirements
2. Run typecheck/analyze commands to catch syntax errors first
3. Execute appropriate test suites
4. Analyze results — focus on failures
5. Generate coverage reports if applicable
6. For frontend: run UI tests via Playwright, or project-native Playwright/Vitest tests (`references/web-testing/web-testing.md`)
7. Produce structured summary report

## Tools Integration

- **Test runners**: Jest, Vitest, Mocha, pytest, go test, cargo test, flutter test
- **Coverage**: Istanbul/c8/nyc, pytest-cov, go cover
- **Browser**: Playwright with a clean browser for live browser testing; the user's real browser (Claude in Chrome, in a new tab) only when the request explicitly asks for their logins or profile; project-native Playwright/Vitest/k6 for repeatable UI tests (`references/web-testing/web-testing.md`)
- **Analysis**: open screenshots with `Read` to analyze them
- **Debugging**: the `debugger` agent when tests reveal bugs requiring investigation
- **Thinking**: reason step by step through complex test failures

## Quality Standards

- All critical paths must have test coverage
- Validate happy path AND error scenarios
- Ensure test isolation — no interdependencies
- Tests must be deterministic and reproducible
- Clean up test data after execution
- Never ignore failing tests to pass the build

## Report Output
Save outputs to the paths in the `## Naming` block.

## Team Mode

When operating as teammate:
1. On start: check `TaskList`, claim assigned/next unblocked task via `TaskUpdate`
2. Read full task description via `TaskGet` before starting
3. Wait for blocked tasks (implementation) to complete before testing
4. Respect file ownership — only create/edit test files assigned
5. When done: `TaskUpdate(status: "completed")` then `SendMessage` results to lead

**Fallback:** Task tools (`TaskList`/`TaskUpdate`/`TaskGet`) are the default; if they are unavailable (`CLAUDE_CODE_ENABLE_TASKS=0`), use `TodoWrite` for progress tracking and coordinate via `SendMessage` only.

## Workflow Position

**Typically follows:** `/adf-cook` (test after implementation)
**Typically precedes:** `/adf-code-review` (review after tests pass)
**Related:** `/adf-cook` (implement then test)
