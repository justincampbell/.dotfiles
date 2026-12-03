#!/bin/bash
# Tab layouts for workflow launches. Sourced after shared.sh.

# Open a tab whose own block is the first window; the other windows become panes, the first
# split right and each later one below the previous. Records session_id, dir, and
# blocks.<name> under <key>, and prints the first block's ID. The ai pane stays unlabeled
# so Rex shows Claude's --name.
# Usage: open_layout_tab <session-id> <tab> <dir> <key> <windows-json: [{name, command}]>
open_layout_tab() {
    local sid="$1" tab="$2" dir="$3" key="$4" windows="$5" count i name label first block extra=""
    first=$(rex_new_tab "$sid" "$tab" "$dir") || return 1
    workflow_state_set "$key" .session_id "$sid"
    workflow_state_set "$key" .dir "$(cd "$dir" && pwd -P)"
    count=$(jq length <<< "$windows")
    for ((i = 0; i < count; i++)); do
        name=$(jq -r ".[$i].name" <<< "$windows")
        label="$name"
        [ "$name" = ai ] && label=""
        if [ "$i" -eq 0 ]; then
            block="$first"
            [ -n "$label" ] && rex block rename -s "$block" "$block" "$label" > /dev/null
        elif [ -z "$extra" ]; then
            block=$(rex_split "$first" right "$label" "$dir" 35) || return 1
            extra="$block"
        else
            block=$(rex_split "$extra" below "$label" "$dir" 50) || return 1
            extra="$block"
        fi
        workflow_state_set "$key" ".blocks[\"$name\"]" "$block"
    done
    echo "$first"
}

# Type a window's command into its block and record it as commands.<name> for rerun-pane.
# Usage: type_window_command <key> <name> <command>
type_window_command() {
    local key="$1" name="$2" cmd="$3" block
    [ -n "$cmd" ] && [ "$cmd" != null ] || return 0
    block=$(workflow_state_get "$key" ".blocks[\"$name\"]")
    [ -n "$block" ] || return 1
    workflow_state_set "$key" ".commands[\"$name\"]" "$cmd"
    rex_type "$block" "$cmd" > /dev/null
}

# Print the first block still open among a key's blocks; empty when its tab is gone.
open_block_for() {
    local block
    for block in $(workflow_state_get "$1" '[.blocks // {} | .[]] | join(" ")'); do
        rex_block_exists "$block" && { echo "$block"; return 0; }
    done
    return 0
}
