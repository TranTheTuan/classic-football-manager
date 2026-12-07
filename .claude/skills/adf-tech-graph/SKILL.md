---
name: adf-tech-graph
description: "Renders publish-grade technical diagrams as SVG + PNG in 8 styles (architecture, data flow, sequence, UML, ER, agent/memory), then checks the render and its layout before delivery."
user-invocable: true
when_to_use: "Invoke when the user wants a rendered diagram image (SVG/PNG for docs, slides or posts). Not needed for a Mermaid block in Markdown."
category: dev-tools
keywords: [diagrams, architecture, flowchart, sequence, svg, png, mermaid, uml, er-diagram, visualization]
argument-hint: "[diagram-type or system description]"
metadata:
  author: adf
  version: "1.1.0"
  attribution: "Vendored from fireworks-tech-graph by yizhiyanhua-ai (MIT)"
  license: MIT
  upstream: "github.com/yizhiyanhua-ai/fireworks-tech-graph"
  upstream_sha: "8925283"
  imported_at: "2026-06-03"
---

# Tech Graph

Render a technical diagram as a hand-built SVG plus a PNG export. A diagram is only done once it renders, passes the layout lint, and (when you can read images) looks right in the PNG. Valid XML says nothing about overlapping labels or arrows cutting through boxes, and those are the defects readers notice first.

## Choose the Format

| The user wants | Do |
|---|---|
| A rendered image for docs, slides or posts | Follow this file |
| A Mermaid block in Markdown | Write it directly in the doc. Load `references/mermaidjs-v11/mermaidjs-v11.md` only for v11 syntax or `mmdc` rendering |

`librsvg` (`rsvg-convert`) is installed by `.claude/skills/install.sh`.

## Where Files Go

- **Deliverables:** the `.svg` and `.png`, at the path the user named. Otherwise next to the document that embeds them, or in `assets/diagrams/` for a standalone diagram. Never at the project root by default.
- **Scratch:** any generator script, probe SVG or test render goes in a temp folder (the session scratchpad, or `mktemp -d`). Leave nothing else in the working tree.

## Scripts

In `scripts/` (Node for the checks; Python only for the template generator, run with `.claude/skills/.venv/bin/python3`):

| Script | Does |
|---|---|
| `check-and-export.cjs <file.svg> [--width 1920] [--png out.png]` | Renders the SVG, runs the layout lint, exports the PNG. Exit 1 = layout errors, 2 = cannot render |
| `lint-svg-geometry.cjs <file.svg> [--json]` | Layout lint alone: text outside the canvas, text wider than its box, overlapping text, a straight connector through an unrelated node (errors); an arrow drawn across a label (warning). It follows `translate()` only and does not check curves |
| `validate-svg.sh <file.svg>` | Detailed XML checks (tag balance, marker references, path data) when a render fails and the rsvg error is unclear |
| `generate-from-template.py <type> <out.svg> '<json>'` | Starter SVG from a template: nodes, arrows and legend from JSON. Treat it as a skeleton: its output still needs the lint and a look. `fixtures/*.json` show the input shape (nodes, arrows with `source`/`target`, containers, legend) |

The lint estimates text widths from character counts, so a warning near a threshold can be a false alarm; an error almost never is. Fix errors; judge warnings by eye.

## Workflow

1. **Classify** the diagram type, then load `references/diagram-types.md` for that type's layout rules and viewBox.
2. **Extract the facts first**: list every node, edge, label and group from the user's description or the code you were pointed at. A clean diagram with a wrong or missing edge is worse than an ugly correct one, so get this list right before drawing. For a process or pipeline, a short brief usually names only the happy path, so also add the failure and feedback paths it implies: a failed check or rejected review goes back to the author, a failed deploy rolls back, a retry loops. Draw these return paths orthogonally like any other arrow, and mark what you inferred with its own color plus a legend entry (or a footnote) so readers can tell it from what the brief stated. Dashes already mean write or async, so do not use them for this.
3. **Plan the layout** on paper: rows or lanes, which edges cross, where labels sit, where the legend goes (outside the content area).
4. **Load one style reference** (`references/style-1-flat-icon.md` unless the user asks otherwise; see Styles). Load `references/icons.md` for known products.
5. **Write the SVG** (see SVG Rules). For a dense diagram you may start from `generate-from-template.py`; for style 8 or full control, write it by hand.
6. **Check and export**: `node .claude/skills/adf-tech-graph/scripts/check-and-export.cjs <file.svg>`. Fix every layout error and re-run.
7. **Look at the PNG** when the runtime can read images. Fix collisions the lint cannot see (arrowheads hidden under boxes, a legend covering content, a crowded corner), re-export, and stop after 3 rounds. If you cannot read images, say the visual check was skipped.
8. **Report** the file paths, and any fact you had to assume.

Common fixes: route arrows through the gaps between boxes; widen gutters or the viewBox rather than shrinking text; move labels off the line (offset first, a background rect only as a fallback); collapse many parallel arrows into one labelled rail; move the legend into free space.

## Shape Vocabulary

| Concept | Shape |
|---|---|
| User / human | Circle head + body path |
| Service / process step | Rounded rect |
| LLM / model | Rounded rect with accent fill or spark icon |
| Agent / orchestrator | Hexagon, or rounded rect with double border |
| API / gateway | Hexagon (single border) |
| Database / long-term memory | Cylinder |
| Vector store | Cylinder with 3 horizontal lines |
| Short-term memory / cache | Rounded rect, dashed border |
| Queue / stream | Horizontal tube |
| File / document | Folded-corner rect |
| Browser / UI | Rect with 3-dot title bar |
| External service | Dashed border or cloud icon |
| Decision | Diamond (flowcharts only) |
| Data / I/O | Parallelogram (flowcharts) |

## Arrow Semantics

Give every arrow a meaning; the style reference sets the colors, this table sets the stroke pattern.

| Flow | Stroke | Meaning |
|---|---|---|
| Primary request / data | 2px solid, primary color | The main path |
| Control / trigger | 1.5px solid, accent color | One part starts another |
| Read | 1.5px solid | Retrieval from a store |
| Write | 1.5px dashed `5,3` | Store / persist |
| Async / event | 1.5px dashed `4,2`, muted | Non-blocking, event-driven |
| Feedback / loop | 1.5px solid, routed back orthogonally | Iteration, retries, return to an earlier step |

Add a legend whenever 2 or more arrow types appear.

## Layout Rules

- **Grid:** snap coordinates to multiples of 8. Leave at least 40px canvas margin, 80px between node edges in a row, 120px between rows.
- **Text:** 13-14px labels, 16-18px titles; 11px only for secondary sub-labels, never smaller. Budget about 0.55 x font-size per character (0.65 for capitals) plus 16px padding when sizing a box. Keep node labels to 3 words; move detail to a sub-label.
- **Arrows:** orthogonal (L-shaped) paths; anchor on box edges, not centers; never through a box that is not the source or target. Give parallel arrows different offsets. Where two arrows must cross, add a 5px jump-over arc.
- **Arrow labels:** 6-10px off the line, at most 3 words, 15px from any box. Add a canvas-colored background rect only when the offset label still touches a line or shape.
- **Containers:** dashed group rects with their title inside the top-left corner, clear of the first node. Arrows enter and leave through gaps, not through member boxes.

## SVG Rules

- ViewBox `0 0 960 600` by default; `0 0 960 800` tall, `0 0 1200 600` wide. Grow it instead of packing tighter.
- Fonts in a `<style>` block with a system fallback stack; no `@import` (rsvg-convert cannot fetch it).
- `<defs>` for markers, gradients, filters, clip paths. Take the marker definition from the style reference and reference it as `marker-end="url(#id)"`.
- Escape `&`, `<`, `>` in text (`&amp;`). Quote every attribute value; give every `x` its `y`.
- Shadows (`<feDropShadow>`) on key nodes only. Curves: `M x1,y1 C cx1,cy1 cx2,cy2 x2,y2`.

**Writing a large SVG:** build it line by line in one Python heredoc so nothing is truncated and no script file is left behind:

```bash
python3 - <<'EOF'
import os
os.makedirs('assets/diagrams', exist_ok=True)
lines = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 960 600">']
lines.append('  <defs>...</defs>')
# one element per append
lines.append('</svg>')
open('assets/diagrams/name.svg', 'w').write('\n'.join(lines))
EOF
```

**When a render fails:** read the rsvg error and fix that spot. On a second failure, switch method (heredoc to template, or split the file into sections). On a third, stop and report; do not loop.

**With `generate-from-template.py`:** give arrows `source` / `target` node ids so it snaps to node edges and routes orthogonally; keep raw `x1,y1,x2,y2` as fallbacks. Set `"label_style": "offset"` on an arrow when badge backgrounds clutter.

## Styles

| # | Name | Background | Good for |
|---|---|---|---|
| 1 | Flat Icon (default) | White | Docs, blogs, slides |
| 2 | Dark Terminal | `#0f0f1a` | Dev articles, READMEs on dark themes |
| 3 | Blueprint | `#0a1628` | Architecture docs |
| 4 | Notion Clean | White, minimal | Notion, Confluence, wikis |
| 5 | Glassmorphism | Dark gradient | Product pages, keynotes |
| 6 | Warm Cream | `#f8f6f3` | Editorial docs, long-form posts |
| 7 | Minimal White | `#ffffff` | API and product docs |
| 8 | Dark Luxury (hand-written only) | `#0a0a0a` | Premium editorial pieces |

Load `references/style-N-*.md` for the chosen style's tokens and patterns, and `references/style-diagram-matrix.md` when unsure which style fits a diagram type. The template generator supports styles 1-7. For layout anti-patterns and z-order rules, see `references/svg-layout-best-practices.md`.
