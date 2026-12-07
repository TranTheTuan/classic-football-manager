"""Resolve the project docs root: $ADF_DOCS_PATH -> paths.docs in adf-config.json -> 'docs'.

The project is the nearest ancestor (never $HOME) holding `.claude/`, else the git top level, else the start
directory. $ADF_DOCS_PATH applies only when $ADF_PROJECT_ROOT is that same project.

Same contract as _shared/lib/resolve-docs-root.cjs. Kept as a per-skill copy so the skill
works when installed without its siblings.
"""

import json
import os
import subprocess
from pathlib import Path, PureWindowsPath

DEFAULT_DOCS = 'docs'


def _configured_docs(project_dir):
    try:
        cfg = json.loads((project_dir / '.claude' / 'config' / 'adf-config.json').read_text(encoding='utf-8'))
        value = cfg.get('paths', {}).get('docs')
    except (OSError, ValueError, AttributeError):
        return None
    return _normalize_docs_root(value)


def _normalize_docs_root(value):
    """Same rule as normalizeDocsRoot in .claude/hooks/lib/docs-layout.cjs: a relative folder inside the
    project, not the project root, not inside .git/ or .claude/ (any case). None when unusable."""
    if not isinstance(value, str):
        return None
    value = value.strip().rstrip('/\\')
    if not value or '\x00' in value or '\\' in value or value.startswith('/') or PureWindowsPath(value).drive:
        return None
    parts = [p for p in value.split('/') if p not in ('', '.')]
    if not parts or '..' in parts or parts[0].lower() in ('.git', '.claude'):
        return None
    return '/'.join(parts)


def _nearest_project_root(start):
    home = Path.home().resolve()
    for d in (start, *start.parents):
        if d.resolve() != home and (d / '.claude').is_dir():
            return d
    try:
        r = subprocess.run(['git', 'rev-parse', '--show-toplevel'], cwd=start, capture_output=True, text=True)
    except OSError:
        return start
    top = r.stdout.strip() if r.returncode == 0 else ''
    return Path(top) if top else start


def resolve_docs_root(project_dir=None, env=None):
    """Return the absolute docs root as a Path."""
    env = os.environ if env is None else env
    base = Path(project_dir or env.get('CLAUDE_PROJECT_DIR') or os.getcwd()).resolve()
    root = _nearest_project_root(base)
    from_env = env.get('ADF_DOCS_PATH')
    session_root = env.get('ADF_PROJECT_ROOT')
    if (from_env and Path(from_env).is_absolute() and session_root and Path(session_root).is_absolute()
            and Path(session_root).resolve() == root.resolve()):
        return Path(os.path.normpath(from_env))
    return root / (_configured_docs(root) or DEFAULT_DOCS)
