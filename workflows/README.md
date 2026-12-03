# AI-Optimized Workflows

This directory contains the complete workflow system for AI-assisted development.

## Structure

- **`prompts/`** - AI instruction files (markdown); frontmatter `windows:` lists a tab's panes, `session:` overrides its Rex session
- **`tasks/`** - Executable task scripts following `verb-adjective-noun` naming
- **`sessions/`** - Rex session files for `load-session` (one tab per window)
- **`rex.sh`**, **`layout.sh`** - Rex primitives, per-tab state, and tab layouts

## Model

Each project gets one Rex session (`myapp`, `dotfiles`, …) and each worktree a tab in it. Claude tabs carry no Rex label, so the tab shows Claude's `--name` (the branch, for a worktree). A prompt's first window is the tab's own pane; the others split beside it. Per-tab state (block IDs, commands, workflow, status) lives in `~/.local/state/workflows/sessions/`.

## Usage

Launch the workflow menu from the Rex command palette (actions in `../rex/init.lua`).
