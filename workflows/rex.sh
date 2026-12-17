#!/bin/bash
# Rex primitives for workflow tasks: one Rex session per project, one tab per worktree,
# and a state file per worktree for what tmux kept in @options. Sourced by shared.sh.

workflow_state_root="${XDG_STATE_HOME:-$HOME/.local/state}/workflows/sessions"

# Until the app installs it on PATH, rex lives inside the server's bundle.
command -v rex > /dev/null || PATH="$PATH:$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS"

# Print the Rex session ID with this label, if any.
rex_session_id() {
    rex ls --json 2>/dev/null | jq -r --arg l "$1" '[.sessions[] | select(.label == $l)][0].session_id // empty'
}

# Print the ID of the Rex session labeled <label>, creating it in <dir> if missing.
# A Rex session can't start empty, so a new one's first tab is a shell named "shell"; the
# next rex_new_tab in that session takes it over instead of leaving it beside its own tab.
# Usage: rex_ensure_session <label> <dir>
rex_ensure_session() {
    local label="$1" dir="$2" id created
    rex_require_dir "$dir" || return 1
    id=$(rex_session_id "$label")
    if [ -z "$id" ]; then
        created=$(rex new "$label" -c "$dir" --window shell --json) || return 1
        id=$(jq -er .session_id <<< "$created") || return 1
        rex_mark_starting_shell "$id" "$(jq -r '.initial_windows[0].block_ids[0] // empty' <<< "$created")" "$dir"
        echo "Created Rex session $label" >&2
    fi
    echo "$id"
}

# The untouched first shell of a session rex_ensure_session created: one file per session
# holding the block and its directory, consumed by the next rex_new_tab there.
rex_starting_shell_file() {
    echo "$workflow_state_root/../starting-shells/$(printf '%s' "$1" | tr -c 'A-Za-z0-9._-' '-')"
}

rex_mark_starting_shell() {
    local file
    [ -n "$2" ] || return 0
    file=$(rex_starting_shell_file "$1")
    mkdir -p "$(dirname "$file")"
    printf '%s\t%s\n' "$2" "$(cd "$3" && pwd -P)" > "$file"
}

# Print the session's starting shell block and forget it, when it is still a shell at a
# prompt in <dir>; print nothing otherwise.
# Usage: rex_take_starting_shell <session-id> <dir>
rex_take_starting_shell() {
    local file block dir cwd
    file=$(rex_starting_shell_file "$1")
    [ -f "$file" ] || return 0
    IFS=$'\t' read -r block dir < "$file"
    rm -f "$file"
    [ "$dir" = "$(cd "$2" && pwd -P)" ] || return 0
    rex_block_exists "$block" && rex_at_shell "$block" || return 0
    cwd=$(rex block call -s "$block" -b "$block" process 2>/dev/null | jq -r '.foreground.cwd // empty')
    [ -n "$cwd" ] && [ "$(cd "$cwd" 2>/dev/null && pwd -P)" = "$dir" ] || return 0
    echo "$block"
}

# The Rex session a directory's work belongs to: the repo's main checkout name, so every
# worktree of myapp lands in "myapp"; a plain directory uses its own name. A leading dot is
# dropped, so ~/.dotfiles lands in "dotfiles".
project_session_label() {
    local dir="$1" common name
    if common=$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir 2>/dev/null); then
        name=$(basename "$(dirname "$common")")
    else
        name=$(basename "$dir")
    fi
    echo "${name#.}"
}

# Open a tab in a session and print its first block ID. The block runs a login shell;
# type commands into it with rex_type so it stays a shell after they exit.
# An empty name leaves the tab unlabeled, so Rex shows the terminal title (Claude's --name).
# In a session rex_ensure_session just created, this takes over its starting shell tab.
# Usage: rex_new_tab <session-id> <name> <dir>
rex_new_tab() {
    rex_require_dir "$3" || return 1
    local name=() block
    block=$(rex_take_starting_shell "$1" "$3")
    if [ -n "$block" ]; then
        rex_rename_tab "$block" "$2" && echo "$block" && return 0
    fi
    [ -n "$2" ] && name=("$2")
    rex window new -s "$1" ${name[@]+"${name[@]}"} -c "$3" --focus=false --json | jq -er '.block_ids[0]'
}

# Rex silently starts in ~ when -c names a missing directory.
rex_require_dir() {
    [ -d "$1" ] || { echo "No such directory: $1" >&2; return 1; }
}

# Split a pane beside <block> and print the new block ID. An empty label leaves it unlabeled.
# Usage: rex_split <block> <right|below|left|above> <label> <dir> [ratio]
rex_split() {
    rex_require_dir "$4" || return 1
    local label=()
    [ -n "$3" ] && label=(--label "$3")
    rex split -s "$1" -b "$1" --split="$2" ${label[@]+"${label[@]}"} -c "$4" --ratio "${5:-35}" --focus=false --json \
        | jq -er '.block_ids[0]'
}

# Type a line into a block and press Return.
rex_type() {
    rex send -s "$1" -b "$1" "$2" && rex send-key -s "$1" -b "$1" enter
}

# Press keys in a block, e.g. rex_keys <block> ctrl+c
rex_keys() {
    local block="$1"; shift
    local key
    for key in "$@"; do rex send-key -s "$block" -b "$block" "$key" || return 1; done
}

rex_capture() {
    rex capture -s "$1" -b "$1" --trim 2>/dev/null
}

# The foreground program's name in a block (bash, claude, ...); empty if the block is gone.
rex_foreground() {
    rex block call -s "$1" -b "$1" process 2>/dev/null | jq -r '.foreground.name // empty'
}

# True when a block is at a shell prompt: nothing else in the foreground.
rex_at_shell() {
    case "$(rex_foreground "$1")" in bash|zsh|fish|sh|login|"") return 0 ;; *) return 1 ;; esac
}

rex_block_exists() {
    rex block inspect -s "$1" "$1" --json > /dev/null 2>&1
}

rex_block_window() {
    rex block inspect -s "$1" "$1" --json 2>/dev/null | jq -r '.block.window_id // empty'
}

# Rename the tab holding a block.
rex_rename_tab() {
    local window
    window=$(rex_block_window "$1") && [ -n "$window" ] && rex window rename -s "$1" "$window" "$2" > /dev/null
}

# Print the label of the tab holding a block. An unlabeled tab reports "Window <hex>".
rex_tab_label() {
    local window
    window=$(rex_block_window "$1") && [ -n "$window" ] || return 1
    rex session inspect "$1" --json 2>/dev/null \
        | jq -r --arg w "$window" '.windows[] | select(.window_id == $w) | .label // empty'
}

# Parked tabs are labeled with WORKFLOW_PARKED_PREFIX (default "💤 ") and the session's name, or
# WORKFLOW_DONE_PREFIX (default "✅ ") when the session parked with nothing left to do,
# since Rex shows a tab running a shell script as "bash <folder>" and ignores the title the
# script sets. An empty prefix labels the tab with the name alone.
# Usage: rex_parked_label <name> [done]
rex_parked_label() {
    if [ "${2:-}" = done ]; then
        echo "${WORKFLOW_DONE_PREFIX-✅ }$1"
    else
        echo "${WORKFLOW_PARKED_PREFIX-💤 }$1"
    fi
}

# Label an unlabeled tab as parked. A tab someone named is left alone.
# Usage: rex_mark_parked <block> <name> [done]
rex_mark_parked() {
    local label want
    label=$(rex_tab_label "$1") || return 0
    want=$(rex_parked_label "$2" "${3:-}")
    case "$label" in "Window "*) rex_rename_tab "$1" "$want" ;; esac
}

# Clear the parked label, so the tab shows the running program's title again. A label that
# isn't the parked one, such as a name someone gave the tab, stays.
# Usage: rex_unmark_parked <block> <name>
rex_unmark_parked() {
    local label
    label=$(rex_tab_label "$1") || return 0
    if [ "$label" = "$(rex_parked_label "$2")" ] || [ "$label" = "$(rex_parked_label "$2" done)" ]; then
        rex_rename_tab "$1" ""
    fi
    return 0
}

# State replacing tmux @options: one JSON file per key. A key is a directory (stored by its
# real path, for a worktree's tab) or any other string (e.g. planning:epic/123 for a planning
# tab, which shares the vault's directory with the others). Fields in use: key, dir,
# session_id, blocks (name -> block ID), commands (name -> command typed), workflow,
# workflow_cli, resume_cli, wake_pid, planning_entity, status (running | parked | done).
workflow_state_key() {
    case "$1" in
        /*|.*|~*) (cd "$1" 2>/dev/null && pwd -P) || { [ "${1#/}" != "$1" ] && echo "$1"; } ;;
        *) echo "$1" ;;
    esac
}

workflow_state_file() {
    local key
    key=$(workflow_state_key "$1") && [ -n "$key" ] || return 1
    echo "$workflow_state_root/$(basename "$key" | tr -c 'A-Za-z0-9._-' '-' | cut -c1-60)-$(printf '%s' "$key" | shasum | cut -c1-8)/state.json"
}

# Print a field (a jq path such as .resume_cli or .blocks.ai); empty when unset.
workflow_state_get() {
    local file
    file=$(workflow_state_file "$1") || return 0
    [ -f "$file" ] && jq -r "$2 // empty" "$file" 2>/dev/null
    return 0
}

# Set a field to a string; an empty value deletes it.
# Usage: workflow_state_set <dir> <jq-path> <value>
workflow_state_set() {
    local file key tmp
    file=$(workflow_state_file "$1") || return 1
    key=$(workflow_state_key "$1")
    mkdir -p "$(dirname "$file")"
    if [ ! -f "$file" ]; then
        case "$key" in
            /*) jq -n --arg k "$key" '{key: $k, dir: $k}' > "$file" ;;
            *) jq -n --arg k "$key" '{key: $k}' > "$file" ;;
        esac
    fi
    tmp=$(mktemp "$file.XXXXXX") || return 1
    if [ -n "$3" ]; then
        jq --arg v "$3" "$2 = \$v" "$file" > "$tmp"
    else
        jq "del($2)" "$file" > "$tmp"
    fi && mv "$tmp" "$file" || { rm -f "$tmp"; return 1; }
}

# Print the state key whose blocks include this one (default: the pane this runs in), for
# code that tmux pointed at show-options -t "$TMUX_PANE"; empty if none.
workflow_key_for_block() {
    local block="${1:-${REX_BLOCK:-}}" f
    [ -n "$block" ] || return 0
    for f in "$workflow_state_root"/*/state.json; do
        [ -f "$f" ] || continue
        jq -e --arg b "$block" '[.blocks // {} | .[]] | index($b) != null' "$f" > /dev/null 2>&1 && { jq -r .key "$f"; return 0; }
    done
}

# Print every state key with its status, tab-separated.
workflow_state_list() {
    local f
    for f in "$workflow_state_root"/*/state.json; do
        [ -f "$f" ] && jq -r '[.key, (.status // "running")] | @tsv' "$f"
    done
}
