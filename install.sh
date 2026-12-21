#!/bin/bash -ex

# Homebrew
if [ -x "$(command -v brew)" ]; then
  brew bundle
fi

# Nix: global tools from nix/flake.nix; projects bring their own through direnv's `use flake`
mkdir -p ~/.config/nix
ln -fs ~/.dotfiles/nix/nix.conf ~/.config/nix/nix.conf
if [ -x "$(command -v nix)" ]; then
  if nix profile list --json | jq -e '.elements | has("nix")' > /dev/null; then
    nix profile upgrade nix
  else
    nix profile add ~/.dotfiles/nix
  fi
else
  echo "Nix is missing, so Go and Node won't be installed: run curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install | sh, open a new shell, and re-run install.sh" >&2
fi

# gh extensions, linked from a clone in ~/Code/<owner>/<repo> when there is one
if [ -x "$(command -v gh)" ]; then
  for extension in dlvhdr/gh-dash github/gh-stack justincampbell/gh-statusline justincampbell/gh-watch; do
    if [ -d ~/Code/"$extension" ]; then
      (cd ~/Code/"$extension" && gh extension install .) 2>/dev/null || true
    else
      gh extension install "$extension" 2>/dev/null || true
    fi
  done
fi

# Go tools from their clones: refocus queues work for you, revise reviews diffs
if [ -x "$(command -v go)" ]; then
  for tool in refocus revise; do
    if [ -d ~/Code/justincampbell/"$tool" ]; then
      (cd ~/Code/justincampbell/"$tool" && go install .) || echo "Could not install $tool" >&2
    else
      echo "Clone justincampbell/$tool into ~/Code/justincampbell to install it" >&2
    fi
  done
fi

if [[ "$PWD" != "$HOME/.dotfiles" ]]; then
  ln -fs $PWD ~/.dotfiles
fi

# Config files
ln -fs ~/.dotfiles/.agignore ~/.agignore
ln -fs ~/.dotfiles/.bazelrc ~/.bazelrc
ln -fs ~/.dotfiles/.fzf.conf ~/.fzf.conf
ln -fs ~/.dotfiles/.gemrc ~/.gemrc
ln -fs ~/.dotfiles/.git_commit_template ~/.git_commit_template
ln -fs ~/.dotfiles/.hushlogin ~/.hushlogin
ln -fs ~/.dotfiles/.irbrc ~/.irbrc
ln -fs ~/.dotfiles/.profile ~/.profile
ln -fs ~/.dotfiles/.rdebugrc ~/.rdebugrc
ln -fs ~/.dotfiles/gitignore ~/.gitignore

ln -sfn ~/.dotfiles/.git_templates ~/.git_templates

# direnv
mkdir -p ~/.config/direnv
ln -fs ~/.dotfiles/direnv/direnvrc ~/.config/direnv/direnvrc
# Folders in DIRENV_TRUSTED_PREFIXES (space-separated, set in ~/.profile.local) load every
# .envrc below them without `direnv allow`. Read in a child shell so -x doesn't trace the
# rest of ~/.profile.local.
direnv_trusted=$(bash -c '[ -f ~/.profile.local ] && source ~/.profile.local >/dev/null 2>&1; echo "${DIRENV_TRUSTED_PREFIXES:-}"')
rm -f ~/.config/direnv/direnv.toml
cp ~/.dotfiles/direnv/direnv.toml ~/.config/direnv/direnv.toml
if [ -n "$direnv_trusted" ]; then
  printf '\n[whitelist]\nprefix = [ %s ]\n' "$(printf '"%s", ' $direnv_trusted | sed 's/, $//')" >> ~/.config/direnv/direnv.toml
fi

# Vim
ln -sfn ~/.dotfiles/nvim ~/.config/nvim

# Claude Code status line
mkdir -p ~/.config/ccstatusline
ln -fs ~/.dotfiles/ccstatusline/settings.json ~/.config/ccstatusline/settings.json

# Claude Code: tracked settings merged over the local file (claude/settings.json keys win), then plugins
mkdir -p ~/.claude
claude_settings=~/.claude/settings.json
[ -f "$claude_settings" ] || echo '{}' > "$claude_settings"
merged=$(jq -s '.[0] * .[1]' "$claude_settings" ~/.dotfiles/claude/settings.json)
printf '%s\n' "$merged" > "$claude_settings"
if [ -x "$(command -v claude)" ]; then
  claude plugin marketplace add justincampbell/agent-plugins || true
  if [ ! -d ~/Code/justincampbell/gh-watch ]; then
    gh repo clone justincampbell/gh-watch ~/Code/justincampbell/gh-watch || true
  fi
  claude plugin marketplace add ~/Code/justincampbell/gh-watch/plugin || true
  if [ -d ~/Code/justincampbell/refocus ]; then
    claude plugin marketplace add ~/Code/justincampbell/refocus || true
  fi
  for plugin in agent-mode@justincampbell-agent-plugins codex@justincampbell-agent-plugins gh-watch@gh-watch github-block-comments@justincampbell-agent-plugins refocus@refocus; do
    claude plugin install "$plugin" || true
  done
  # Neovim control for every session; Neovim's nvim-mcp plugin builds the server into ~/.local/bin
  claude mcp get nvim > /dev/null 2>&1 || claude mcp add -s user nvim -- nvim-mcp --connect auto || true
fi

# Rex
mkdir -p ~/.config/rex
ln -fs ~/.dotfiles/rex/init.lua ~/.config/rex/init.lua
if [ -x "$(command -v rex)" ]; then
  tidy_agent=~/Library/LaunchAgents/com.dotfiles.rex-tidy.plist
  mkdir -p ~/Library/LaunchAgents
  sed -e "s#__REX__#$(command -v rex)#" -e "s#__HOME__#$HOME#" ~/.dotfiles/rex/tidy.plist > "$tidy_agent"
  launchctl bootout "gui/$(id -u)/com.dotfiles.rex-tidy" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$tidy_agent"
fi

# Codespaces
if [[ "$CODESPACES" != "" ]]; then
  ./install-codespaces.sh

  git config --global credential.helper /.codespaces/bin/gitcredential_github.sh
  git config --global gpg.program /.codespaces/bin/gh-gpgsign
fi

# Git
git config --global alias.amend 'commit --amend --reuse-message HEAD'
git config --global alias.changed 'diff --name-only origin/master..HEAD'
git config --global alias.changelog 'log --no-merges --pretty=format:"%s (%an)"'
git config --global alias.contributors 'shortlog --summary --email --numbered'
git config --global alias.git '!exec git'
git config --global alias.graph 'log --all --date=relative --decorate --graph --oneline'
git config --global alias.ignore '!gitignoreio() { curl https://www.gitignore.io/api/$@ ;}; gitignoreio'
git config --global alias.lastweek 'log --all --no-merges --oneline --since "8 days ago" --author justincampbell'
git config --global alias.pull-request 'pull-request --browse'
git config --global alias.track '!track() { git branch --set-upstream-to=origin/$(git rev-parse --abbrev-ref HEAD) ;}; track'
git config --global alias.untrack '!untrack() { git branch --unset-upstream ;}; untrack'
git config --global alias.yesterday 'log --all --no-merges --oneline --since "1 day ago" --author justincampbell'
git config --global alias.yolo 'push --force --no-verify'
git config --global branch.autosetuprebase always
git config --global color.ui true
git config --global commit.cleanup scissors
git config --global commit.verbose true
git config --global core.excludesfile ~/.gitignore
git config --global diff.noprefix true
git config --global github.user "justincampbell"
git config --global help.autocorrect 25
git config --global include.path '~/.gitconfig.local' # Machine-local, e.g. an includeIf for an employer's folder
git config --global init.defaultBranch "main"
git config --global init.templatedir '~/.git_templates'
git config --global pull.ff only
git config --global push.default current
git config --global rebase.autosquash true
git config --global rebase.autostash true
git config --global status.showUntrackedFiles all
git config --global user.name "Justin Campbell"
git config --global web.browser open

if [[ "$(uname)" == "Darwin" ]]; then
  git config --global credential.helper osxkeychain
fi

if [[ "$(git config --global --get user.email)" == "" ]]; then
  git config --global user.email "justin@justincampbell.me"
fi

true
