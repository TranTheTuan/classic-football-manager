# adf-tech-graph scripts

| Script | Use |
|---|---|
| `check-and-export.cjs <file.svg> [--width 1920] [--png out.png] [--no-png] [--strict]` | Render with `rsvg-convert`, run the layout lint, export the PNG. Exit 0 ok, 1 layout errors, 2 cannot render |
| `lint-svg-geometry.cjs <file.svg> [--json] [--strict]` | Layout lint only: text outside the canvas, text wider than its box, overlapping text, connectors through unrelated nodes; warns when an arrow crosses a label |
| `validate-svg.sh <file.svg>` | Detailed XML checks (tag balance, quotes, marker references, path data) |
| `generate-from-template.py <type> <out.svg> '<json>'` | Starter SVG from a template and JSON nodes/arrows (run with `.claude/skills/.venv/bin/python3`). Types: architecture, data-flow, flowchart, sequence, comparison, timeline, mind-map, agent, memory, use-case, class, state-machine, er-diagram, network-topology |
| `test-all-styles.sh` | Maintainers: render every fixture in every style and validate it |

Tests: `node --test .claude/skills/adf-tech-graph/scripts/tests/*.test.cjs` and `.claude/skills/adf-tech-graph/tests/test_validate_svg.py` (pytest).

The lint estimates text width from character counts (about 0.55 em per character, 0.65 for capitals, 1 em for CJK), so it is a guide, not a measurement: treat errors as real and judge warnings by eye.
