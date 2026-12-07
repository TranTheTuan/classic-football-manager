# Skills Installation Guide

This guide explains how to install dependencies for Claude Code skills.

## Overview

Skills are organized into groups with Python utility scripts. Each skill's scripts directory contains a `requirements.txt` file listing dependencies.

## Automated Installation (Recommended)

Use the provided installation scripts for automated setup:

### Linux/macOS

```bash
cd .claude/skills
chmod +x install.sh
./install.sh
```

The script will:
- Detect your OS (Linux or macOS)
- Install package managers (Homebrew for macOS, apt-get for Linux)
- Install system dependencies (librsvg for `adf-tech-graph`)
- Install Node.js and global packages (pnpm)
- Create Python virtual environment
- Install Python packages for all skills
- Install test dependencies
- Verify all installations

### Windows (PowerShell)

Run as Administrator:

```powershell
cd .claude\skills
Set-ExecutionPolicy Bypass -Scope Process -Force
.\install.ps1
```

Options:
```powershell
# Skip Chocolatey installation if already installed
.\install.ps1 -SkipChocolatey

# Show help
.\install.ps1 -Help
```

The script will:
- Install Chocolatey package manager (if needed)
- Install system dependencies (librsvg's `rsvg-convert` for `adf-tech-graph`)
- Install Node.js and global packages
- Create Python virtual environment
- Install Python packages
- Verify all installations

### What Gets Installed

**System Tools:**
- librsvg (`rsvg-convert`, SVG to PNG export for `adf-tech-graph`)

**Node.js Packages (global):**
- pnpm (package manager)

**Python Packages:**
- each skill's `scripts/requirements.txt`
- pyyaml for `.claude/scripts/` and pytest for the tests

## Manual Installation

If you prefer manual installation or the automated script fails:

## Quick Start

### Option 1: Install All Dependencies (Recommended)

```bash
# Create virtual environment
python3 -m venv .venv
source .venv/bin/activate  # On Windows: .venv\Scripts\activate

# Install the dependencies of every skill that has a requirements file
for req in .claude/skills/*/scripts/requirements.txt; do pip install -r "$req"; done

# Install test dependencies for development
pip install pytest pytest-cov pytest-mock
```

### Option 2: Install Per-Skill

Navigate to specific skill and install:

```bash
cd .claude/skills/<skill>/scripts
pip install -r requirements.txt
```

## Skills Dependencies

### Python Package Dependencies

Most skills use only the Python standard library. Skills with a `scripts/requirements.txt` list their own packages; no skill needs an AI model API key.

### System Tool Dependencies

Several skills require external CLI tools:

#### adf-tech-graph
- **librsvg** (`rsvg-convert`): SVG to PNG export
  - Ubuntu/Debian: `sudo apt-get install librsvg2-bin`
  - macOS: `brew install librsvg`
  - Windows: `choco install rsvg-convert`

## Installation by Platform

### Linux (Ubuntu/Debian)

```bash
# Python environment
python3 -m venv .venv
source .venv/bin/activate

# Python packages
for req in .claude/skills/*/scripts/requirements.txt; do pip install -r "$req"; done

# System tools
sudo apt-get update
sudo apt-get install -y librsvg2-bin

# Node.js and tools
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt-get install -y nodejs
npm install -g pnpm
```

### macOS

```bash
# Python environment
python3 -m venv .venv
source .venv/bin/activate

# Python packages
for req in .claude/skills/*/scripts/requirements.txt; do pip install -r "$req"; done

# System tools via Homebrew
brew install librsvg

# Node.js and tools
brew install node
npm install -g pnpm
```

### Windows

```powershell
# Python environment
python -m venv .venv
.venv\Scripts\activate

# Python packages
Get-ChildItem .claude\skills\*\scripts\requirements.txt | ForEach-Object { pip install -r $_.FullName }

# System tools via Chocolatey
choco install rsvg-convert nodejs

# Node.js tools
npm install -g pnpm
```

## Testing Dependencies

All skills include test dependencies in `requirements.txt`:

```txt
pytest>=8.0.0
pytest-cov>=4.1.0
pytest-mock>=3.12.0
```

To run tests for a skill:

```bash
cd .claude/skills/{skill-name}/scripts
python -m pytest tests/ -v --cov=. --cov-report=term-missing
```

## Environment Variables

Skills respect environment variable loading priority:

1. **process.env** (highest priority - runtime environment)
2. **`.claude/skills/{skill-name}/.env`** (skill-specific config)
3. **`.claude/skills/.env`** (shared skills config)
4. **`.claude/.env`** (global Claude config)

Example `.env` files are provided where needed.

## Troubleshooting

### "externally-managed-environment" Error

If you see this error when installing packages:

```bash
# Use virtual environment (recommended)
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# Or use pipx for CLI tools
pipx install <tool>
```

### Missing System Tools

If scripts fail with "command not found":

```bash
# Check if tool is installed
which rsvg-convert
which docker
which node

# Verify tool works
rsvg-convert --version
docker --version
node --version
```

### Permission Errors

On Linux/macOS, you may need to make scripts executable:

```bash
chmod +x .claude/skills/*/scripts/*.py
```

## Minimal Installation

If you only want to use specific skills:

**For adf-tech-graph PNG export only:**
```bash
brew install librsvg                 # macOS
sudo apt-get install librsvg2-bin    # Linux
choco install rsvg-convert           # Windows
```

**For other skills:**
Most other skills use only the Python standard library and need no `pip install`.

## Development Setup

For contributors working on skills:

```bash
# Install all test dependencies
pip install pytest pytest-cov pytest-mock

# Install pre-commit hooks (if available)
pre-commit install

# Run all tests
pytest .claude/skills/*/scripts/tests/ -v

# Check coverage across all skills
pytest .claude/skills/*/scripts/tests/ --cov=.claude/skills --cov-report=html
```

## Getting Help

If dependencies fail to install or scripts don't work:

1. Check the skill's `scripts/requirements.txt` for specific versions
2. Verify system tools are installed and in PATH
3. Check environment variables are set correctly
4. Review skill's `SKILL.md` for additional setup instructions
5. Open an issue: https://github.com/anthropics/claude-code/issues
