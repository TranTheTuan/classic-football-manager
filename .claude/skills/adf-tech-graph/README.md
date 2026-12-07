# adf-tech-graph

Renders technical diagrams (architecture, data flow, sequence, UML, ER, agent and memory) as SVG plus a PNG export in 8 styles, then checks each render with `rsvg-convert` and a layout lint before delivery.

- `SKILL.md`: the workflow Claude follows.
- `references/`: diagram-type layout rules, style tokens, icons, layout best practices, Mermaid v11 notes.
- `scripts/`: `check-and-export.cjs` (render, lint, PNG), `lint-svg-geometry.cjs`, `validate-svg.sh`, `generate-from-template.py`, `test-all-styles.sh`.
- `templates/`, `fixtures/`: inputs for the template generator and its style tests.

Vendored from [fireworks-tech-graph](https://github.com/yizhiyanhua-ai/fireworks-tech-graph) by yizhiyanhua-ai (MIT, see `LICENSE`), with ADF changes: no Excalidraw, neutral style names, Node checks, output paths that follow the project's docs layout.
