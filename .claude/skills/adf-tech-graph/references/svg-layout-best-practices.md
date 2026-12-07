# SVG Layout Best Practices

Rules that apply to every style. `scripts/lint-svg-geometry.cjs` checks the ones marked (lint); the rest need a look at the PNG.

## 1. Spacing

- 80px edge to edge between components in the same row; 120px between layers.
- 40px minimum canvas margin.
- Keep arrow corridors at least 20px from any component edge, so a line never grazes a box.
- When it gets crowded, grow the viewBox; never shrink text below the minimums in SKILL.md.

## 2. Connection points and routing

- Attach arrows to edge midpoints, never to corners (at least 20px from a corner).
- Several arrows on one edge: offset them by about 30px along the edge.
- Route orthogonally (L-shaped paths). A straight diagonal through other boxes is the most common defect (lint: `edge-through-node`).
- Parallel arrows between the same layers: stagger them by 15-20px.
- Curves: keep control points at least 40px from any component edge. The lint does not check curves, so look at them in the PNG.

```svg
<!-- Bad: diagonal cuts through whatever sits between -->
<path d="M 200,100 L 600,400"/>

<!-- Good: orthogonal route through the gap -->
<path d="M 200,100 L 200,250 L 600,250 L 600,400"/>
```

## 3. Arrow labels

- Put the label at the arrow's midpoint, offset 6-10px perpendicular to the line, at most 3 words.
- Add a background rect (canvas color, opacity 0.9-0.95, padding 4px x 2px) only when the offset label still touches a line or shape (lint warning: `edge-crosses-text`).
- Keep labels 15px from component edges; stagger labels of converging arrows by 20px.

## 4. Overlap checks before export

- No two component boxes overlap.
- No arrow passes through a component it does not start or end at (lint).
- No text overlaps other text (lint: `text-overlap`), spills out of its box (lint: `text-overflows-box`) or past the canvas (lint: `text-outside-canvas`).
- The legend and notes sit in free space, not over arrows or labels.

## 5. Render order (back to front)

1. Background rect
2. Group containers (dashed rects) and their titles
3. Arrow paths
4. Arrow label background rects
5. Components (boxes, cylinders, ...)
6. Component text
7. Arrow label text
8. Legend

## Style notes

- **Style 1, Flat Icon:** snap coordinates to an 8px grid; `rx="8"` on rounded rects; 1.5-2px arrows with filled markers; no shadows.
- **Style 6, Warm Cream:** soft shadow `<feDropShadow dx="0" dy="2" stdDeviation="6" flood-color="#00000008"/>`; `rx="12"`; 2px arrows with subtle markers.

## Anti-patterns

| Anti-pattern | Fix |
|---|---|
| Arrow crosses a component | Orthogonal route through a gap, or move the component |
| Curve control point inside a box | Move the control point 40px clear |
| Label sits on a line or box | Increase the offset; add a background rect if it still touches |
| Components too close | 80px between neighbours; grow the viewBox |
| Arrow attached to a corner | Move it to the edge midpoint, offset by 30px per extra arrow |
| Text drawn before boxes | Follow the render order above |
