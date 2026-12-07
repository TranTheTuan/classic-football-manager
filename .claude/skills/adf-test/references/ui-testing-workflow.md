# UI Testing Workflow

Use Playwright with a clean browser for live browser testing. Use the user's real browser (Claude in Chrome, in a new tab) only when the request explicitly asks for their logins or profile; a test never qualifies by default. Use project-native Playwright/Vitest/k6 commands for repeatable test runs (`references/web-testing/web-testing.md`).

## Purpose
Run comprehensive UI tests on a website and generate a detailed report.

## Arguments
- $1: URL - The URL of the website to test
- $2: OPTIONS - Optional test configuration (e.g., --headless, --mobile, --auth)

## Testing Protected Routes (Authentication)

### Step 1: User Manual Login
Instruct the user to:
1. Open the target site in their browser
2. Log in manually with their credentials
3. Open browser DevTools (F12) → Application tab → Cookies/Storage

### Step 2: Choose the Browser
Prefer project-native auth helpers (test accounts, seeded sessions) for repeatable tests. Otherwise log in once in a headed Playwright browser and save the session (`npx playwright codegen --save-storage=auth.json <url>`).

### Step 3: Run Tests
After auth is available, run tests in Playwright:

```bash
npx playwright screenshot --load-storage=auth.json https://example.com/dashboard profile.png
```

Use the user's own browser through Claude in Chrome only when the request explicitly asks for it, and then only in a new tab you opened; never act on a tab the user already has open.

## Workflow
- Use `adf-plan` skill to organize the test plan & report
- All screenshots saved in the same report directory
- Browse URL, discover all pages, components, endpoints
- Create test plan based on discovered structure
- Use multiple `tester` subagents in parallel for: pages, forms, navigation, user flows, accessibility, responsive layouts, performance, security, seo
- Open every screenshot with `Read` and analyze it
- Generate comprehensive Markdown report

## Output Requirements
- Clear, structured Markdown with headers, lists, code blocks
- Include test results summary, key findings, screenshot references
- Ensure token efficiency while maintaining high quality
- In reports, prefer brevity over full sentences

**Do not** start implementing fixes.
