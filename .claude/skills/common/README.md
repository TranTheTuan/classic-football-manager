# Common Skill Utilities

Shared files used by more than one skill. This folder is not a skill.

## detect-project-type.sh

Detects the project type from the files in a project and prints one of `web-frontend`, `api-backend`, `fullstack-web`, `mobile`, `desktop` or `unknown`. `adf-specs` uses it to pick the SRS sections.

```bash
sh .claude/skills/common/detect-project-type.sh            # current directory
sh .claude/skills/common/detect-project-type.sh --dir app  # another directory
```

## tests/

`tests/test_installer_sudo_gating.py` checks that every `sudo` call in `.claude/skills/install.sh` runs only behind `--with-sudo`. It runs with the Python tests (`npm run test:python`).
