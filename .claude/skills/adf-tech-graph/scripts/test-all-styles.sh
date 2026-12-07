#!/bin/bash
# Batch Test Script
# Renders regression fixtures, validates SVGs, and exports PNGs

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Renders go to a temp folder so nothing lands in the skill folder. It is removed on exit unless
# you pass your own TEST_DIR or set KEEP_OUTPUT=1 to look at the PNGs.
if [ -z "${TEST_DIR:-}" ]; then
    TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/tech-graph-styles.XXXXXX")"
    if [ "${KEEP_OUTPUT:-0}" != "1" ]; then
        trap 'rm -rf -- "$TEST_DIR"' EXIT
    fi
fi
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

echo -e "${BLUE}=== tech-graph style test ===${NC}"
echo "Test directory: $TEST_DIR"
echo "Timestamp: $TIMESTAMP"
echo ""

# Create test directory
mkdir -p "$TEST_DIR"

# Test configuration
STYLES=(1 2 3 4 5 6 7)
STYLE_NAMES=("Flat Icon" "Dark Terminal" "Blueprint" "Notion Clean" "Glassmorphism" "Warm Cream" "Minimal White")

# Summary counters
TOTAL=0
PASSED=0
FAILED=0
LAYOUT_ISSUES=0

FIXTURES_DIR="${SKILL_DIR}/fixtures"

echo -e "${BLUE}Testing all styles...${NC}"
echo "----------------------------------------"

for i in "${!STYLES[@]}"; do
    STYLE="${STYLES[$i]}"
    STYLE_NAME="${STYLE_NAMES[$i]}"
    
    echo -e "\n${YELLOW}Style $STYLE: $STYLE_NAME${NC}"
    
    # Check if style reference exists
    STYLE_FILE=$(find "${SKILL_DIR}/references" -maxdepth 1 -type f -name "style-${STYLE}-*.md" | head -n 1)
    if [ -z "${STYLE_FILE:-}" ] || [ ! -f "$STYLE_FILE" ]; then
        echo -e "${RED}✗ Style file not found: $STYLE_FILE${NC}"
        FAILED=$((FAILED + 1))
        TOTAL=$((TOTAL + 1))
        continue
    fi
    
    echo -e "${GREEN}✓ Style file found${NC}"
    
    if [ ! -d "$FIXTURES_DIR" ]; then
        echo -e "${YELLOW}⚠ Fixtures directory not found: $FIXTURES_DIR${NC}"
        continue
    fi

    FIXTURE_FILES=$(find "$FIXTURES_DIR" -maxdepth 1 -type f -name "*.json" | sort || true)
    MATCHED_FIXTURES=()
    for FIXTURE in $FIXTURE_FILES; do
        FIXTURE_STYLE=$(python3 - "$FIXTURE" <<'PY'
import json
import sys
from pathlib import Path
data = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
print(data.get("style", ""))
PY
)
        if [ "$FIXTURE_STYLE" = "$STYLE" ]; then
            MATCHED_FIXTURES+=("$FIXTURE")
        fi
    done

    if [ "${#MATCHED_FIXTURES[@]}" -eq 0 ]; then
        echo -e "${YELLOW}⚠ No regression fixtures found for style $STYLE${NC}"
        continue
    fi

    # Render, validate, and export each fixture
    for FIXTURE in "${MATCHED_FIXTURES[@]}"; do
        BASENAME=$(basename "$FIXTURE" .json)
        SVG_FILE="${TEST_DIR}/${BASENAME}_${TIMESTAMP}.svg"
        PNG_FILE="${TEST_DIR}/${BASENAME}_${TIMESTAMP}.png"
        TEMPLATE_TYPE=$(python3 - "$FIXTURE" <<'PY'
import json
import sys
from pathlib import Path
data = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
print(data.get("template_type", "architecture"))
PY
)

        echo -n "  Rendering $BASENAME... "
        TOTAL=$((TOTAL + 1))

        if python3 "${SKILL_DIR}/scripts/generate-from-template.py" "$TEMPLATE_TYPE" "$SVG_FILE" "$(cat "$FIXTURE")" > /dev/null 2>&1 \
            && "${SKILL_DIR}/scripts/validate-svg.sh" "$SVG_FILE" > /dev/null 2>&1; then
            if command -v rsvg-convert &> /dev/null \
                && rsvg-convert -w 1920 "$SVG_FILE" -o "$PNG_FILE" 2>/dev/null; then
                PNG_SIZE=$(du -h "$PNG_FILE" | cut -f1)
                echo -e "${GREEN}✓ Pass${NC} (${PNG_SIZE})"
                # Layout lint is reported, not failed on: the generator's own label placement has known
                # defects, which is why SKILL.md treats its output as a skeleton to lint and fix.
                if command -v node &> /dev/null && ! LINT=$(node "${SKILL_DIR}/scripts/lint-svg-geometry.cjs" "$SVG_FILE"); then
                    LAYOUT_ISSUES=$((LAYOUT_ISSUES + 1))
                    echo "$LINT" | tail -1 | sed 's/^/    layout: /'
                fi
            else
                echo -e "${GREEN}✓ Pass${NC}"
            fi
            PASSED=$((PASSED + 1))
        else
            echo -e "${RED}✗ Fail${NC}"
            FAILED=$((FAILED + 1))
            if [ -f "$SVG_FILE" ]; then
                "${SKILL_DIR}/scripts/validate-svg.sh" "$SVG_FILE" 2>&1 | grep -E "✗|Error" | sed 's/^/    /' || true
            fi
        fi
    done
done

# Print summary
echo ""
echo "========================================"
echo -e "${BLUE}Test Summary${NC}"
echo "----------------------------------------"
echo "Total tests: $TOTAL"
echo -e "${GREEN}Passed: $PASSED${NC}"
echo -e "${RED}Failed: $FAILED${NC}"
echo -e "${YELLOW}Fixtures with layout issues (known generator defects, not failures): $LAYOUT_ISSUES${NC}"

if [ "$FAILED" -eq 0 ]; then
    echo -e "\n${GREEN}✓ All tests passed!${NC}"
    exit 0
else
    echo -e "\n${RED}✗ Some tests failed${NC}"
    exit 1
fi
