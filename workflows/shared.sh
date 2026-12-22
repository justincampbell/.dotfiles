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

# Name a new branch for a slug in a repo (a clone or any of its worktrees): the slug,
# prefixed with "<GitHub login>/" when the repo's org is in WORKFLOW_BRANCH_PREFIX_ORGS
# (space-separated, set in ~/.profile.local), for orgs whose convention is
# github-username/title since everyone shares one origin. When the
# other form already exists here or on origin, that branch is kept, so work started under
# the old names keeps its branch and worktree.
# Usage: branch_name_for_repo <repo path> <slug>
branch_name_for_repo() {
    local repo="$1" slug="$2" main org login prefixed
    main=$(dirname "$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir)")
    org=$(basename "$(dirname "$main")" | tr '[:upper:]' '[:lower:]')
    if ! [[ " ${WORKFLOW_BRANCH_PREFIX_ORGS:-} " == *" $org "* ]]; then echo "$slug"; return; fi
    login=$(git config github.user || gh api user --jq .login 2>/dev/null || true)
    [ -n "$login" ] || { echo "$slug"; return; }
    prefixed="$login/$slug"
    local name
    for name in "$prefixed" "$slug"; do
        if git -C "$main" show-ref --verify --quiet "refs/heads/$name" \
            || git -C "$main" show-ref --verify --quiet "refs/remotes/origin/$name"; then
            echo "$name"; return
        fi
    done
    echo "$prefixed"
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

# Mark a folder trusted in Claude (as answering Yes to its trust prompt would), so
# sessions there start without the prompt. ensure-github-clone does this for new
# clones of orgs in CLAUDE_TRUSTED_ORGS (space-separated, set in ~/.profile.local).
# Claude keys trust by repository, so a repo's worktrees are covered too. Running
# Claude sessions also rewrite ~/.claude.json, so a race can drop this; the prompt
# then shows once.
trust_claude_folder() {
    local dir="$1" config="$HOME/.claude.json" tmp
    [ -f "$config" ] || return 0
    tmp=$(mktemp "$config.XXXXXX") || return 1
    if jq --arg d "$dir" '.projects[$d] = ({allowedTools: [], mcpContextUris: [], mcpServers: {}, enabledMcpjsonServers: [], disabledMcpjsonServers: []} + (.projects[$d] // {}) + {hasTrustDialogAccepted: true})' "$config" > "$tmp"; then
        chmod 600 "$tmp" && mv "$tmp" "$config"
    else
        rm -f "$tmp"
        return 1
    fi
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

source "$(dirname "${BASH_SOURCE[0]}")/rex.sh"

# Print the Rex session ID for the planning vault, creating "planning" if none exists.
ensure_planning_session() {
    rex_ensure_session planning "$(cd "$1" && pwd)"
}

# Run a Linear GraphQL query and print its data; fails on any error.
# Usage: linear_api <query> [variables-json]
linear_api() {
    [ -n "${LINEAR_API_KEY:-}" ] || { echo "Set LINEAR_API_KEY in ~/.profile.local" >&2; return 1; }
    local vars="${2:-}" body response
    [ -n "$vars" ] || vars='{}'
    body=$(jq -nc --arg q "$1" --argjson v "$vars" '{query: $q, variables: $v}')
    response=$(curl -sS --max-time 20 https://api.linear.app/graphql \
        -H "Authorization: $LINEAR_API_KEY" -H 'Content-Type: application/json' --data "$body") || return 1
    if ! jq -e '(.errors | not) and .data' > /dev/null 2>&1 <<< "$response"; then
        jq -r '.errors[0].message // "Linear API error"' <<< "$response" >&2 2>/dev/null || echo "Linear API error" >&2
        return 1
    fi
    jq '.data' <<< "$response"
}

# Print "<project|initiative|issue> <slug>" for a Linear project, initiative or issue URL. A
# project's or initiative's slug is the URL's name-plus-short-ID segment
# (blueprint-rest-api-3fa9c1d2); an issue's is its lowercase identifier (eng-123), since the
# title part of an issue URL changes with the title. Fails for other URLs.
linear_entity_from_url() {
    if [[ "$1" =~ linear\.app/[^/]+/(project|initiative)/([^/?#]+) ]]; then
        echo "${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"
    elif [[ "$1" =~ linear\.app/[^/]+/issue/([A-Za-z0-9]+-[0-9]+) ]]; then
        echo "issue $(echo "${BASH_REMATCH[1]}" | tr '[:upper:]' '[:lower:]')"
    else
        return 1
    fi
}

# Print a Claude name for an issue's planning session: the first three words of its title,
# lowercase and dash-joined ("fix-the-login"), else the identifier.
# Usage: issue_name_suggestion <identifier>
issue_name_suggestion() {
    local title
    title=$(linear_entity issue "$1" 2>/dev/null | jq -r '.name // empty') || true
    title=$(printf '%s' "$title" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' ' ' | awk '{ print $1, $2, $3 }' | sed 's/ *$//; s/ /-/g')
    echo "${title:-$1}"
}

# Print the canonical URL (name slug plus short ID) of a Linear project or initiative by UUID.
# Usage: linear_entity_url_by_id <project|initiative> <uuid>
linear_entity_url_by_id() {
    local query="query(\$id: String!) { r: $1(id: \$id) { url } }"
    linear_api "$query" "$(jq -nc --arg id "$2" '{id: $id}')" | jq -er '.r.url // empty'
}

# Print a Linear project, initiative or issue as JSON {name, url, state, done}.
# Usage: linear_entity <project|initiative|issue> <slug>
linear_entity() {
    local type="$1" slug_id="${2##*-}" query
    if [ "$type" = issue ]; then
        query='query($id: String!) { r: issue(id: $id) { title url state { name type } } }'
        linear_api "$query" "$(jq -nc --arg id "$2" '{id: $id | ascii_upcase}')" \
            | jq -e '.r | select(.) | {name: .title, url, state: .state.name, done: (.state.type == "completed" or .state.type == "canceled")}'
    elif [ "$type" = project ]; then
        query='query($s: String!) { r: projects(first: 1, filter: {slugId: {eq: $s}}) { nodes { name url status { name type } } } }'
        linear_api "$query" "$(jq -nc --arg s "$slug_id" '{s: $s}')" \
            | jq -e '.r.nodes[0] | select(.) | {name, url, state: .status.name, done: (.status.type == "completed" or .status.type == "canceled")}'
    else
        query='query($s: String!) { r: initiatives(first: 1, filter: {slugId: {eq: $s}}) { nodes { name url status } } }'
        linear_api "$query" "$(jq -nc --arg s "$slug_id" '{s: $s}')" \
            | jq -e '.r.nodes[0] | select(.) | {name, url, state: .status, done: (.status == "Completed")}'
    fi
}

# Print the identifier (ENG-123) of a Linear issue URL, or of a bare identifier; fails otherwise.
linear_issue_from_url() {
    if [[ "$1" =~ linear\.app/[^/]+/issue/([A-Za-z0-9]+-[0-9]+) ]] || [[ "$1" =~ ^([A-Za-z0-9]+-[0-9]+)$ ]]; then
        echo "${BASH_REMATCH[1]}" | tr '[:lower:]' '[:upper:]'
    else
        return 1
    fi
}

# Print a Linear issue as JSON {identifier, title, url, team, branch, repos}: team is the
# lowercase team key, branch is Linear's branchName without its "user/" prefix (branch_name_for_repo
# adds the repo's own), and repos are the lowercase org/repo of its linked GitHub PRs, newest first.
# Usage: linear_issue <identifier>
linear_issue() {
    local query='query($id: String!) { issue(id: $id) { identifier title url branchName team { key }
        attachments { nodes { sourceType createdAt metadata } } } }'
    local json fallback
    json=$(linear_api "$query" "$(jq -nc --arg id "$1" '{id: $id}')") || return 1
    fallback=$(slugify_branch_name "$(jq -r '.issue | "\(.identifier) \(.title)"' <<< "$json")")
    jq -e --arg fallback "$fallback" '.issue | select(.) | {
        identifier, title, url,
        team: (.team.key | ascii_downcase),
        branch: ((.branchName // "") | split("/") | last | ascii_downcase | if . == "" then $fallback else . end),
        repos: ([.attachments.nodes[] | select(.sourceType == "github" and .metadata.repoLogin and .metadata.repoName)]
            | sort_by(.createdAt) | reverse | map("\(.metadata.repoLogin)/\(.metadata.repoName)" | ascii_downcase)
            | reduce .[] as $r ([]; if any(.[]; . == $r) then . else . + [$r] end))
    }' <<< "$json"
}

# The repo last used for each Linear team, as lowercase "team<TAB>org/repo" lines (last wins).
linear_team_repos_file="${XDG_STATE_HOME:-$HOME/.local/state}/workflows/linear-team-repos"

remembered_linear_repo() {
    awk -F'\t' -v k="$(echo "$1" | tr '[:upper:]' '[:lower:]')" '$1 == k { print $2 }' "$linear_team_repos_file" 2>/dev/null | tail -1
}

remember_linear_repo() {
    local team repo
    team=$(echo "$1" | tr '[:upper:]' '[:lower:]')
    repo=$(echo "$2" | tr '[:upper:]' '[:lower:]')
    [ -n "$team" ] && [ -n "$repo" ] || return 0
    [ "$(remembered_linear_repo "$team")" = "$repo" ] && return 0
    mkdir -p "$(dirname "$linear_team_repos_file")"
    printf '%s\t%s\n' "$team" "$repo" >> "$linear_team_repos_file"
}

# Local clones directly under ~/Code/<org>/ (worktrees, whose .git is a file, excluded), as
# sorted org/repo lines.
local_clones() {
    local d
    for d in "$HOME"/Code/*/*/.git; do
        [ -d "$d" ] || continue
        d="${d%/.git}"
        echo "${d#"$HOME/Code/"}"
    done | sort -f
}

# Print the checkout path for a repo given as a path, a GitHub URL, org/repo, or a bare repo
# name that matches one local clone. A GitHub URL or org/repo not cloned yet gets cloned.
# Usage: resolve_repo <repo>
resolve_repo() {
    local spec="${1/#\~\//$HOME/}" matches common
    if [[ "$spec" == /* ]]; then
        [ -d "$spec" ] || { echo "Error: No such directory: $spec" >&2; return 1; }
        # A worktree resolves to its main checkout
        common=$(git -C "$spec" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) \
            || { echo "Error: Not a git repo: $spec" >&2; return 1; }
        dirname "$common"
        return
    fi
    case "$spec" in
        *github.com*) "$(dirname "${BASH_SOURCE[0]}")/tasks/ensure-github-clone" "$spec"; return ;;
        */*)
            if [ -d "$HOME/Code/$spec" ]; then echo "$HOME/Code/$spec"; return; fi
            "$(dirname "${BASH_SOURCE[0]}")/tasks/ensure-github-clone" "https://github.com/$spec"; return ;;
    esac
    matches=$(local_clones | awk -F/ -v r="$spec" 'tolower($2) == tolower(r)')
    case "$(grep -c . <<< "$matches" || true)" in
        1) echo "$HOME/Code/$matches" ;;
        0) echo "Error: No clone named $spec under ~/Code/<org>/" >&2; return 1 ;;
        *) echo "Error: Several clones named $spec; give org/repo:" $matches >&2; return 1 ;;
    esac
}

# A stable short id for a Google Calendar event URL (edit or view); fails for other URLs.
# The eid is URL-safe base64 of "<event-id> <organizer-email>", decoded best-effort; the
# meeting session does the real lookup.
calendar_event_short_id() {
    local eid b64 event_id short
    if [[ "$1" =~ eventedit/([^/?#]+) ]]; then
        eid="${BASH_REMATCH[1]}"
    elif [[ "$1" =~ [?\&]eid=([^&#]+) ]]; then
        eid="${BASH_REMATCH[1]}"
    else
        return 1
    fi
    b64="$(printf '%s' "$eid" | tr '_-' '/+')"
    while (( ${#b64} % 4 )); do b64+='='; done
    event_id="$(printf '%s' "$b64" | base64 -d 2>/dev/null | cut -d' ' -f1 || true)"
    short="$(printf '%s' "${event_id:-$eid}" | tr -cd 'A-Za-z0-9' | tr 'A-Z' 'a-z' | cut -c1-12)"
    echo "${short:-event}"
}

# What a workflow URL names, for tab titles: eng-123, repo#42, owner/repo, an incident number.
url_item() {
    case "$1" in
        *linear.app/*/issue/*) linear_issue_from_url "$1" | tr '[:upper:]' '[:lower:]' ;;
        *github.com/*/issues/*|*github.com/*/pull/*) [[ "$1" =~ github\.com/[^/]+/([^/]+)/(issues|pull)/([0-9]+) ]] && echo "${BASH_REMATCH[1]}#${BASH_REMATCH[3]}" ;;
        *datadoghq.com/incidents/*) [[ "$1" =~ /incidents/([0-9]+) ]] && echo "incident ${BASH_REMATCH[1]}" ;;
        *datadoghq.com/error-tracking/issue/*) [[ "$1" =~ /issue/([A-Za-z0-9-]+) ]] && echo "error ${BASH_REMATCH[1]:0:8}" ;;
        *github.com/*/*) [[ "$1" =~ github\.com/([^/]+/[^/?#]+) ]] && echo "${BASH_REMATCH[1]}" ;;
    esac
    return 0
}

# True when the Review session has a pane running the refocus queue.
review_session_watching() {
    local block
    for block in $(rex block ls -s "$1" --json 2>/dev/null | jq -r '.blocks[].block_id'); do
        [ "$(rex_foreground "$block")" = refocus ] && return 0
    done
    return 1
}

# Print the ID of the "review" session, which holds review stations and the refocus queue.
# Creates it with `refocus --dev --serve` (the TUI, re-execing on a new install, serving the web
# interface) in an "inbox" tab first, and reopens that tab if it was closed.
ensure_review_session() {
    local sid created block=""
    sid=$(rex_session_id review)
    if [ -z "$sid" ]; then
        created=$(rex new review -c "$HOME" --window inbox --json) || return 1
        sid=$(jq -er .session_id <<< "$created")
        block=$(jq -er '.initial_windows[0].block_ids[0]' <<< "$created")
    elif ! review_session_watching "$sid"; then
        block=$(rex_new_tab "$sid" inbox "$HOME") || return 1
    fi
    [ -n "$block" ] && rex_type "$block" "refocus --dev --serve" > /dev/null
    echo "$sid"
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
    name=$(remembered_claude_session_name "$key")
    if [ -z "$name" ] && [ -t 0 ]; then
        read -r -p "Claude session name for $label [$suggestion]: " name || true
        name="${name:-$suggestion}"
        remember_claude_session_name "$key" "$name"
    fi
    echo "${name:-$suggestion}"
}

remembered_claude_session_name() {
    awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$claude_session_names_file" 2>/dev/null | tail -1
}

remember_claude_session_name() {
    mkdir -p "$(dirname "$claude_session_names_file")"
    printf '%s\t%s\n' "$1" "$2" >> "$claude_session_names_file"
}

# Add --name to a window command that launches Claude; other commands pass through.
# Goes before a trailing `--`, which variadic flags need to stop swallowing arguments.
with_claude_name() {
    local cmd="$1" name="$2" flag
    [[ "$cmd" =~ ^(claude(-scoped)?|\$WORKFLOW_AI_CLI|\$\{WORKFLOW_AI_CLI[^}]*\})([[:space:]]|$) ]] || { echo "$cmd"; return; }
    flag="--name $(printf '%q' "$name")"
    if [[ "$cmd" == *" --" ]]; then
        echo "${cmd% --} $flag --"
    else
        echo "$cmd $flag"
    fi
}

# Print the ai block of the tab already open for this key (a directory or a state key),
# if that block still exists, so a relaunch reuses the tab instead of adding a twin.
ai_block_for() {
    local block
    block=$(workflow_state_get "$1" .blocks.ai)
    [ -n "$block" ] && rex_block_exists "$block" && echo "$block"
    return 0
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

# Watch a block for Claude's trust dialog; returns 1 (after a loud message) if it
# is still there once the wait is over.
# Usage: fail_on_trust_dialog <block> [seconds]
fail_on_trust_dialog() {
    local target="$1" secs="${2:-30}" i seen=false
    for ((i=0; i<secs; i++)); do
        sleep 1
        if rex_capture "$target" | grep -q 'trust this folder'; then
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
# else the planning tab this command runs in (a planner's Bash tool inherits REX_BLOCK).
planning_session_for_launch() {
    [ -n "${WORKFLOW_PLANNER:-}" ] && { echo "$WORKFLOW_PLANNER"; return; }
    local key entity
    key=$(workflow_key_for_block)
    [ -n "$key" ] || return 0
    entity=$(workflow_state_get "$key" .planning_entity)
    [ -n "$entity" ] || return 0
    awk -F'\t' -v k="$entity" '$1 == k { name = $2 } END { if (name != "") print name }' "$claude_session_names_file" 2>/dev/null
}

# Confirm Claude's --dangerously-load-development-channels warning, but only when the
# refocus plugin is the sole channel it names.
# Usage: accept_refocus_channel_warning <block> [seconds]
accept_refocus_channel_warning() {
    local target="$1" secs="${2:-60}" i screen
    for ((i=0; i<secs; i++)); do
        sleep 1
        screen=$(rex_capture "$target") || return 0
        grep -q 'WARNING: Loading development channels' <<< "$screen" || continue
        grep -qx ' *Channels: plugin:refocus@refocus *' <<< "$screen" || return 0
        grep -q '❯ 1. I am using this for local development' <<< "$screen" || continue
        rex_keys "$target" enter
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
