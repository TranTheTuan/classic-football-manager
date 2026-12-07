# Claude Code Scripts

Centralized utility scripts for Claude Code skills.

## Installation

Install required dependencies:

```bash
pip install -r requirements.txt
```

## generate_catalogs.py

Generate YAML catalogs from command and skill data files. Outputs to stdout by default for easy consumption by Claude.

### Usage

```bash
# Generate skills catalog (outputs to stdout)
python .claude/scripts/generate_catalogs.py --skills

# Generate skills catalog to file
python .claude/scripts/generate_catalogs.py --skills --output guide/SKILLS.yaml

# Write to file instead of stdout
python .claude/scripts/generate_catalogs.py --skills --output guide/SKILLS.yaml

# View help
python .claude/scripts/generate_catalogs.py --help
```

### Input Files

Located in the same directory as the script:
- `skills_data.yaml` - Source data for skills

### Output

By default, outputs YAML to stdout. Use `--output PATH` to write to a file instead.

**Note:** The script can be run from any directory - it resolves input files relative to the script location.

## validate-skill-frontmatter.py

Strict SKILL.md frontmatter check against `.claude/schemas/skill-schema.json` (required `name`, `description`, `when_to_use`; `user-invocable: true`; no unknown keys). Run directly or via `npm run lint` (needs PyYAML from `requirements.txt`):

```bash
python3 .claude/scripts/validate-skill-frontmatter.py
```
