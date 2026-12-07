# Mermaid v11

A Mermaid block in Markdown needs no skill: write it directly in the doc. Load this file only to check v11-specific syntax or to render a block to an image with `mmdc`.

## v11 notes

- Types: `flowchart`, `sequenceDiagram`, `classDiagram`, `stateDiagram-v2`, `erDiagram`, `gantt`, `journey`, `timeline`, `mindmap`, `quadrantChart`, `sankey-beta`, `xychart-beta`, `block-beta`, `packet-beta`, `architecture-beta`, `kanban`.
- Frontmatter config replaces `%%{init}%%` where possible:

  ```mermaid
  ---
  config:
    theme: neutral
    look: handDrawn
  ---
  flowchart LR
    A[Client] --> B[API]
  ```

- Quote labels that contain `()`, `:`, `/` or `#`: `A["POST /orders (v2)"]`.
- GitHub renders Mermaid natively but lags behind the latest release; keep to the core types above for docs that GitHub shows.

## Rendering with `mmdc`

See `references/mermaidjs-v11/cli-usage.md`. Quick form:

```bash
npx -y @mermaid-js/mermaid-cli -i diagram.mmd -o diagram.svg      # or .png / .pdf
npx -y @mermaid-js/mermaid-cli -i in.mmd -o out.png -t dark -b transparent -w 1920
```

For a publish-grade image with custom layout and styling, use the SVG path in `SKILL.md` instead of themed Mermaid.
