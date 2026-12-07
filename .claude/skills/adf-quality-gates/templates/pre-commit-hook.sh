#!/usr/bin/env bash
# ADF Quality Gates — pre-commit hook
# Runs secrets check only (fast, <1s, hard block).
# Install: copy to .git/hooks/pre-commit and chmod +x

SKILL_DIR="$(git rev-parse --show-toplevel)/.claude/skills/adf-quality-gates"

if [ -f "$SKILL_DIR/checks/check-secrets.sh" ]; then
  QUALITY_GATES_SCOPE=pre-commit bash "$SKILL_DIR/checks/check-secrets.sh"
  code=$?
  # check-secrets.sh exits 0 (pass), 1 (secrets found), 3 (scan tool missing) or 4 (skipped).
  # 0, 3 and 4 let the commit through; any other code (unreadable or broken script, crash) blocks.
  case "$code" in
    0|3|4) ;;
    1)
      echo "❌ Secret detected — commit blocked. Fix before committing."
      exit 1
      ;;
    *)
      echo "❌ The secrets check could not run (exit $code) — commit blocked. Fix $SKILL_DIR/checks/check-secrets.sh or reinstall ADF."
      exit 1
      ;;
  esac
elif [ -f "$(git rev-parse --show-toplevel)/.claude/.adf-manifest" ]; then
  echo "ADF quality gates: $SKILL_DIR/checks/check-secrets.sh is missing, so the secrets check did not run." >&2
fi

exit 0
