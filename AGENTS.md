# Claude Context & Rules

## Coding/Working Style (to be moved to a global AGENTS.md)

- Always keep sorted lists sorted (when editing files with sorted lists like plugin configs, imports, dependencies, etc., maintain alphabetical or logical ordering)
- Work on things one at a time, don't jump to the next item without confirming

## Setup Overview
- Dotfiles repo with modular configs
- Neovim with Lazy.nvim plugin management
- Shell setup with custom prompt and functions
- Homebrew for package management, always use Brewfile for reproducibility
- Automated installation via `install.sh`

## Git Conventions
- Prefix commits with tool/category: `vim:`, `shell:`, `git:`, etc.
- Use plain English, no other formatting
- Examples: `vim: Add new plugin`, `shell: Update prompt colors`
- Don't make branches with slashes

## Testing/Validation
- Use `nvim --headless` to check config syntax
- **ALWAYS** run `rex config check` then `rex config reload` immediately after changing `rex/init.lua`
- Most functionality requires user verification
- Run relevant linters when available

## Key Patterns
- Lazy.nvim for plugin management
- Nix: global tools are listed in `nix/flake.nix` (one profile entry named `nix`). After editing it, `git add` it (flakes only see tracked files) and run `nix profile upgrade nix`; `nix flake update --flake ~/.dotfiles/nix` bumps versions and changes `flake.lock`
- Modular Lua configs in `nvim/lua/plugins/`
- Symlinks created by install script
- Git config automation in install script
- Rex: `rex/init.lua` (linked by install.sh) holds keys and actions; the Mac app's own settings live in its preferences and are captured in `rex/app-settings.sh` (run once on a new Mac, Rex quit). Refresh that file when Rex settings change. `rex/tidy.lua` (pinned sessions and tabs first, then alphabetical) runs always as the `com.dotfiles.rex-tidy` launch agent that install.sh loads; log in /tmp/rex-tidy.log
- `WORKFLOW_BRIEF=<file>` appends a launcher's brief (what to build, what is decided, where results go) to any workflow prompt
- `WORKFLOW_TEST=1` on a launch points its session at a throwaway refocus queue (`REFOCUS_DIR`), so a test run never files into the real one; use it whenever you launch a workflow to test the launcher
- `WORKFLOW_REPO=<org/repo> start-workflow start-linear-issue <issue URL>` starts a worker on a Linear issue's own branch (`branchName`, its `user/` prefix swapped for the repo's own: `<GitHub login>/` in the orgs listed in `WORKFLOW_BRANCH_PREFIX_ORGS` in `~/.profile.local`, and none elsewhere); without `WORKFLOW_REPO`, `handle-workflow-url` and the Rex menu ask with a picker of clones under `~/Code/<org>/` (linked PRs' repos first, then the team's last pick, remembered in `~/.local/state/workflows/linear-team-repos`)
- A workflow launched from a planning window (or with `WORKFLOW_PLANNER=<claude name>`) gets a "Planning session" section, and `_system.md` routes its decisions and reviews to that session by `SendMessage` instead of refocus
- `start-planning assistant` starts the Assistant with the vault's own `.workflow-assistant.md` (in `WORKFLOW_PLANNING_DIR`); the bundled `workflows/prompts/start-assistant.md` is the work vault's (Slack, Notion) and is used only when the vault's `CLAUDE.md` has a "The Assistant" section, else it refuses
- Scripts that run for hours or days (`wait-for-wake`) wrap their body in `{ ... }`: bash reads a running script from disk, so an edit would corrupt copies already running

## Notes
- Proactively work through TODO.md items to help maintain and improve the dotfiles
  - Use markdown checkboxes `- [x]` and `- [ ]` instead of emojis for TODO.md items
- Add new patterns/tools to this file as discovered
- Prefer editing existing files over creating new ones
- Follow existing code style and conventions
- Lazy.nvim plugin cache available at ~/.local/share/nvim/lazy/ for source code/docs
