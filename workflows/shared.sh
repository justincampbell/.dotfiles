#!/bin/bash
# Shared utilities for workflow tasks

# Employer-only scripts, prompts, and menu entries live in the gitignored work/ dir
work_dir="$HOME/.dotfiles/work"
case ":$PATH:" in *":$work_dir/bin:"*) ;; *) [ -d "$work_dir/bin" ] && PATH="$work_dir/bin:$PATH" ;; esac

workflow_prompt_file() {
    local f
    f="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/prompts/$1.md"
    [ -f "$f" ] || [ ! -f "$work_dir/prompts/$1.md" ] || f="$work_dir/prompts/$1.md"
    echo "$f"
}

# Convert any string to a valid git branch name
# Lowercases, replaces non-alphanumeric chars with hyphens, truncates to 60 chars
slugify_branch_name() {
    local input="$*"
    echo "$input" \
        | tr '[:upper:]' '[:lower:]' \
        | sed 's/[^a-z0-9]/-/g' \
        | sed 's/-\{2,\}/-/g' \
        | sed 's/^-//;s/-$//' \
        | cut -c1-60 \
        | sed 's/-$//'
}

# List available tasks with descriptions from first comment line
list_available_tasks() {
    local tasks_dir="$(dirname "${BASH_SOURCE[0]}")/tasks"

    for task_file in "$tasks_dir"/*; do
        if [ -f "$task_file" ] && [ -x "$task_file" ]; then
            local task_name=$(basename "$task_file")
            local description=$(head -2 "$task_file" | tail -1 | sed 's/^# *//')
            echo "$task_name: $description"
        fi
    done
}

# Parse GitHub URL to extract org, repo, and optionally PR/issue number
parse_github_url() {
    local github_url="$1"
    local extract_number="${2:-false}"

    if [ "$extract_number" = "true" ]; then
        # Parse PR URL: https://github.com/org/repo/pull/123
        if [[ "$github_url" =~ github\.com[/:]([^/]+)/([^/\.]+)/pull/([0-9]+) ]]; then
            echo "${BASH_REMATCH[1]} ${BASH_REMATCH[2]} ${BASH_REMATCH[3]}"
            return 0
        fi

        # Parse Issue URL: https://github.com/org/repo/issues/123
        if [[ "$github_url" =~ github\.com[/:]([^/]+)/([^/\.]+)/issues/([0-9]+) ]]; then
            echo "${BASH_REMATCH[1]} ${BASH_REMATCH[2]} ${BASH_REMATCH[3]}"
            return 0
        fi

        echo "Error: Invalid GitHub PR/Issue URL format: $github_url" >&2
        return 1
    else
        # Parse repo URL: https://github.com/org/repo (with optional /pull/123, /issues/123, or .git)
        if [[ "$github_url" =~ github\.com[/:]([^/]+)/([^/\.]+) ]]; then
            echo "${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"
        else
            echo "Error: Invalid GitHub URL format: $github_url" >&2
            return 1
        fi
    fi
}

# Get the standard Code directory path for a GitHub repo
get_github_repo_path() {
    local org="$1"
    local repo="$2"
    echo "$HOME/Code/$org/$repo"
}

# Extract YAML frontmatter from markdown files
parse_frontmatter() {
    local file="$1"
    local key="${2:-}"

    if [ ! -f "$file" ]; then
        echo "Error: File '$file' not found" >&2
        return 1
    fi

    # Extract everything between --- lines
    local frontmatter
    frontmatter=$(sed -n '/^---$/,/^---$/p' "$file" | sed '1d;$d')

    if [ -n "$key" ]; then
        # Extract specific key using yq
        echo "$frontmatter" | yq ".$key" 2>/dev/null | grep -v "^null$" || true
    else
        # Return all frontmatter
        echo "$frontmatter"
    fi
}

# Print the tmux session for the planning vault, creating "Planning" if none exists.
# Matches on session path so it converges with sessions ensure-tmux-session names after the dir.
ensure_planning_session() {
    local planning_dir session_name
    planning_dir=$(cd "$1" && pwd)

    session_name=$(tmux list-sessions -F "#{session_path}	#{session_name}" 2>/dev/null \
        | awk -F'\t' -v dir="$planning_dir" '$1 == dir { print $2; exit }')

    if [ -z "$session_name" ]; then
        session_name="Planning"
        echo "Creating planning session..." >&2
        tmux new-session -d -s "$session_name" -c "$planning_dir"
        tmux rename-window -t "$(tmux list-windows -t "=$session_name" -F '#{window_id}' | head -1)" "shell"
    fi

    echo "$session_name"
}

# Append display-popup flags mirroring the menu theme to the caller's popup_flags array.
add_popup_theme() {
    local border_lines border_style style
    border_lines=$(tmux show-options -gqv menu-border-lines)
    border_style=$(tmux show-options -gqv menu-border-style)
    style=$(tmux show-options -gqv menu-style)
    [ -n "$border_lines" ] && popup_flags+=(-b "$border_lines")
    [ -n "$border_style" ] && popup_flags+=(-S "$border_style")
    [ -n "$style" ] && popup_flags+=(-s "$style")
    return 0
}

claude_session_names_file="${XDG_STATE_HOME:-$HOME/.local/state}/workflows/claude-session-names"
wake_state_root="${XDG_STATE_HOME:-$HOME/.local/state}/workflows/wake"

# wait-for-wake's state for a worktree: spec, inbox/, history, event logs
wake_state_dir() {
    local dir
    dir=$(cd "$1" && pwd -P) || return 1
    echo "$wake_state_root/$(basename "$dir")-$(printf '%s' "$dir" | shasum | cut -c1-8)"
}

# Print Claude's --name for a key: remembered, else asked once when there's a tty, else the suggestion.
# Usage: claude_session_name <key> <suggestion> [label]
claude_session_name() {
    local key="$1" suggestion="$2" label="${3:-$1}" name
    name=$(awk -F'\t' -v k="$key" '$1 == k { print $2 }' "$claude_session_names_file" 2>/dev/null | tail -1)
    if [ -z "$name" ] && [ -t 0 ]; then
        read -r -p "Claude session name for $label [$suggestion]: " name || true
        name="${name:-$suggestion}"
        mkdir -p "$(dirname "$claude_session_names_file")"
        printf '%s\t%s\n' "$key" "$name" >> "$claude_session_names_file"
    fi
    echo "${name:-$suggestion}"
}

# Add --name to a window command that launches Claude; other commands pass through.
# Goes before a trailing `--`, which variadic flags need to stop swallowing arguments.
with_claude_name() {
    local cmd="$1" name="$2" flag
    [[ "$cmd" =~ ^(claude|\$WORKFLOW_AI_CLI|\$\{WORKFLOW_AI_CLI[^}]*\})([[:space:]]|$) ]] || { echo "$cmd"; return; }
    flag="--name $(printf '%q' "$name")"
    if [[ "$cmd" == *" --" ]]; then
        echo "${cmd% --} $flag --"
    else
        echo "$cmd $flag"
    fi
}

# Print the name of the tmux session whose start directory is this path, if any.
# Sessions get humanized names after launch, so a name derived from the directory
# no longer finds them; matching by path reuses the session instead of adding a twin.
session_for_path() {
    local dir
    dir=$(cd "$1" 2>/dev/null && pwd -P) || return 0
    tmux list-sessions -F "#{session_path}	#{session_name}" 2>/dev/null \
        | awk -F'\t' -v d="$dir" '$1 == d { print $2; exit }'
}

# Run a network call with a time limit and a dated message when it starts, so a
# stalled launch shows which step hung instead of sitting silent for an hour.
# Usage: with_timeout <seconds> <command...>
with_timeout() {
    local secs="$1"; shift
    echo "[$(date '+%H:%M:%S')] $*" >&2
    if command -v timeout > /dev/null 2>&1; then
        timeout "$secs" "$@"
    elif command -v gtimeout > /dev/null 2>&1; then
        gtimeout "$secs" "$@"
    else
        "$@"
    fi
    local rc=$?
    if [ "$rc" = 124 ]; then
        echo "Timed out after ${secs}s: $*" >&2
    fi
    return $rc
}

# Claude Code asks "Yes, I trust this folder" once per path, which blocks an
# unattended launch in a brand-new worktree. A worktree is the same code as its
# base checkout, so it inherits the base's answer; nothing else is ever trusted.
pretrust_worktree() {
    local dir="$1" cfg="$HOME/.claude.json" base tmp
    [ -f "$dir/.git" ] && [ -f "$cfg" ] && command -v jq > /dev/null 2>&1 || return 0
    base=$(git -C "$dir" rev-parse --git-common-dir 2>/dev/null) || return 0
    [ -n "$base" ] || return 0
    base=$(cd "$base/.." && pwd) || return 0
    [ "$(jq -r --arg p "$base" '.projects[$p].hasTrustDialogAccepted // false' "$cfg")" = "true" ] || return 0
    [ "$(jq -r --arg p "$dir" '.projects[$p].hasTrustDialogAccepted // false' "$cfg")" = "true" ] && return 0
    tmp=$(mktemp "$cfg.XXXXXX") || return 0
    if jq --arg p "$dir" '.projects[$p] = ((.projects[$p] // {}) + {hasTrustDialogAccepted: true})' "$cfg" > "$tmp"; then
        mv "$tmp" "$cfg"
        echo "Trusted $dir for Claude (inherited from $base)" >&2
    else
        rm -f "$tmp"
    fi
}

# Watch a pane for Claude's trust dialog; returns 1 (after a loud message) if it
# is still there once the wait is over.
# Usage: fail_on_trust_dialog <pane-or-window-target> [seconds]
fail_on_trust_dialog() {
    local target="$1" secs="${2:-30}" i seen=false
    for ((i=0; i<secs; i++)); do
        sleep 1
        if tmux capture-pane -p -t "$target" 2>/dev/null | grep -q 'trust this folder'; then
            seen=true
        elif [ "$seen" = true ]; then
            return 0
        fi
    done
    if [ "$seen" = true ]; then
        echo "ERROR: Claude is waiting on the workspace-trust dialog in $target after ${secs}s; nothing will run until it is answered." >&2
        return 1
    fi
    return 0
}

# The Claude name of the planning session launching this workflow: WORKFLOW_PLANNER,
# else the planning window this command runs in (a planner's Bash tool inherits its pane).
planning_session_for_launch() {
    [ -n "${WORKFLOW_PLANNER:-}" ] && { echo "$WORKFLOW_PLANNER"; return; }
    [ -n "${TMUX_PANE:-}" ] || return 0
    local entity
    entity=$(tmux show-options -wqv -t "$TMUX_PANE" @planning-entity 2>/dev/null)
    [ -n "$entity" ] || return 0
    awk -F'\t' -v k="$entity" '$1 == k { name = $2 } END { if (name != "") print name }' "$claude_session_names_file" 2>/dev/null
}

# Confirm Claude's --dangerously-load-development-channels warning, but only when the
# refocus plugin is the sole channel it names.
# Usage: accept_refocus_channel_warning <pane-or-window-target> [seconds]
accept_refocus_channel_warning() {
    local target="$1" secs="${2:-60}" i screen
    for ((i=0; i<secs; i++)); do
        sleep 1
        screen=$(tmux capture-pane -p -t "$target" 2>/dev/null) || return 0
        grep -q 'WARNING: Loading development channels' <<< "$screen" || continue
        grep -qx ' *Channels: plugin:refocus@refocus *' <<< "$screen" || return 0
        grep -q '❯ 1. I am using this for local development' <<< "$screen" || continue
        tmux send-keys -t "$target" Enter
        return 0
    done
}

# Copy the base checkout's .workflow.yml into a worktree (it is gitignored and
# owned by the base), then run its worktree.setup commands. Idempotent; no-op
# for repos without one.
run_worktree_setup() {
    local dir="$1" base_yml yml count i cmd
    [ -f "$dir/.git" ] || return 0
    yml="$dir/.workflow.yml"
    base_yml="$(cd "$(git -C "$dir" rev-parse --git-common-dir)/.." && pwd)/.workflow.yml"
    if [ -f "$base_yml" ] && [ "$base_yml" != "$yml" ]; then
        cp "$base_yml" "$yml"
    fi
    [ -f "$yml" ] || return 0
    count=$(yq eval '.worktree.setup | length' "$yml")
    [ "$count" != "0" ] && [ "$count" != "null" ] || return 0
    echo "Running worktree setup commands..." >&2
    for ((i=0; i<count; i++)); do
        cmd=$(yq eval ".worktree.setup[$i]" "$yml")
        echo "  Executing: $cmd" >&2
        (cd "$dir" && eval "$cmd") || echo "  Warning: setup command failed: $cmd" >&2
    done
}
