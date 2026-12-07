# Repository Analysis (No llms.txt)

**Use when:** llms.txt not available on context7.com or official site

**Speed:** ⚡⚡⚡ Slower (5-10min)
**Token usage:** 🔴 High
**Accuracy:** 🔍 Code-based

## When to Use

- Library not on context7.com
- No llms.txt on official site
- Need to analyze code structure
- Documentation incomplete

## Workflow

```
1. Find repository
   → WebSearch: "[library] github repository"
   → Verify: Official, active, has docs/

2. Clone repository (shallow, into a temporary directory)
   → Bash: gh repo clone <owner/repo> <tmp-dir> -- --depth 1
   → Optional: checkout specific version/tag

3. Read what matters
   → Glob: README*, docs/**, examples/**
   → Grep: exported API names, config keys
   → Read: the files those point to (chunked for large files)

4. Analyze structure
   → Identify: Documentation sections
   → Extract: Installation, usage, API, examples
   → Note: Code patterns, best practices

5. Present findings
   → Source: Repository analysis
   → Caveat: Based on code, not official docs
   → Include: Repository health (stars, activity)
```

## Example

**Obscure library without llms.txt:**
```bash
# 1. Find
WebSearch: "MyLibrary github repository"
# Found: https://github.com/org/mylibrary

# 2. Clone (shallow, temporary directory)
gh repo clone org/mylibrary "$(mktemp -d)/mylibrary" -- --depth 1

# 3. Read
Glob: README*, docs/**, examples/**
Grep: the API names you need

# 4. Extract documentation
- README.md: Installation, overview
- docs/: Usage guides, API reference
- examples/: Code samples
- src/: Implementation patterns

# 5. Present
Source: Repository analysis (no llms.txt)
Health: 1.2K stars, active
```

## Alternative

If no GitHub repo exists:
→ Deploy multiple Researcher agents
→ Gather: Official site, blog posts, tutorials, Stack Overflow
→ Note: Quality varies, cross-reference sources
