# Web Testing: Playwright, Vitest, k6

License: Apache-2.0 (from the former `web-testing` skill).

Comprehensive web testing: unit, integration, E2E, load, security, visual regression, accessibility.

## Quick Start

```bash
npx vitest run                    # Unit tests
npx playwright test               # E2E tests
npx playwright test --ui          # E2E with UI
k6 run load-test.js               # Load tests
npx @axe-core/cli https://example.com  # Accessibility
npx lighthouse https://example.com     # Performance
```

## Testing Strategy (Choose Your Model)

| Model | Structure | Best For |
|-------|-----------|----------|
| Pyramid | Unit 70% > Integration 20% > E2E 10% | Monoliths |
| Trophy | Integration-heavy | Modern SPAs |
| Honeycomb | Contract-centric | Microservices |

→ `references/web-testing/testing-pyramid-strategy.md`

## Reference Documentation

### Core Testing
- `references/web-testing/unit-integration-testing.md` - Vitest, browser mode, AAA
- `references/web-testing/e2e-testing-playwright.md` - Fixtures, sharding, selectors
- `references/web-testing/playwright-component-testing.md` - CT patterns (production-ready)
- `references/web-testing/component-testing.md` - React/Vue/Angular patterns

### Test Infrastructure
- `references/web-testing/test-data-management.md` - Factories, fixtures, seeding
- `references/web-testing/database-testing.md` - Testcontainers, transactions
- `references/web-testing/ci-cd-testing-workflows.md` - GitHub Actions, sharding
- `references/web-testing/contract-testing.md` - Pact, MSW patterns

### Cross-Browser & Mobile
- `references/web-testing/cross-browser-checklist.md` - Browser/device matrix
- `references/web-testing/mobile-gesture-testing.md` - Touch, swipe, orientation

### Performance & Quality
- `references/web-testing/performance-core-web-vitals.md` - LCP/CLS/INP, Lighthouse CI
- `references/web-testing/visual-regression.md` - Screenshot comparison
- `references/web-testing/test-flakiness-mitigation.md` - Stability strategies

### Accessibility & Security
- `references/web-testing/accessibility-testing.md` - WCAG, axe-core
- `references/web-testing/security-testing-overview.md` - OWASP Top 10
- `references/web-testing/security-checklists.md` - Auth, API, headers

### API & Load
- `references/web-testing/api-testing.md` - Supertest, GraphQL
- `references/web-testing/load-testing-k6.md` - k6 patterns

### Checklists
- `references/web-testing/pre-release-checklist.md` - Complete release checklist
- `references/web-testing/functional-testing-checklist.md` - Feature testing

## Scripts

### Initialize Playwright Project
```bash
node .claude/skills/adf-test/scripts/init-playwright.cjs [--ct] [--dir <path>]
```
Creates best-practice Playwright setup: config, fixtures, example tests.

### Analyze Test Results
```bash
node .claude/skills/adf-test/scripts/analyze-test-results.cjs \
  --playwright test-results/results.json \
  --vitest coverage/vitest.json \
  --output markdown
```
Parses Playwright/Vitest/JUnit results into unified summary.

## CI/CD Integration

```yaml
jobs:
  test:
    steps:
      - run: npm run test:unit      # Gate 1: Fast fail
      - run: npm run test:e2e       # Gate 2: After unit pass
      - run: npm run test:a11y      # Accessibility
      - run: npx lhci autorun       # Performance
```
