-- Linked to ~/.config/rex/init.lua by install.sh. Reload with `rex config reload`.

local home = os.getenv("HOME")
local dotfiles = os.getenv("REX_DOTFILES") or (home .. "/.dotfiles")
local menu = dotfiles .. "/workflows/menu"
local terminal = "com.superlogical.terminal"

-- Claudes started with the refocus channel only resume after a restart if the rule lists its flag
rex.set("resume.trust.claude.flags.--dangerously-load-development-channels", { "keep", values = "many" })
rex.set("resume.trust.refocus", {
  command = { "refocus" },
  flags = { ["--addr"] = { "keep", values = 1 }, ["--dev"] = "keep", ["--serve"] = "keep", ["--watch"] = "keep" },
})

local function shell_quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function trim(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The helper reads the focused pane from REX_BLOCK, the same variable a Rex terminal sets.
local function helper_env(ctx)
  return { REX_BLOCK = (ctx and ctx.block_id) or false }
end

local function helper(ctx, args)
  local argv = { menu }
  for _, a in ipairs(args) do argv[#argv + 1] = a end
  local r, err = rex.exec(argv, { env = helper_env(ctx), timeout = 25 })
  if r == nil then error(err, 0) end
  if not r.ok then
    local msg = trim(r.stderr ~= "" and r.stderr or r.stdout)
    error(msg ~= "" and msg or ("menu " .. args[1] .. " failed"), 0)
  end
  return trim(r.stdout)
end

local function helper_json(ctx, args)
  local value, err = rex.json.decode(helper(ctx, args))
  if value == nil then error("menu " .. args[1] .. ": " .. tostring(err), 0) end
  return value
end

-- For work that can outlast the action's 30 seconds or waits on another prompt.
local function helper_detached(ctx, args)
  local argv = { menu }
  for _, a in ipairs(args) do argv[#argv + 1] = a end
  local h, err = rex.exec.start(argv, { env = helper_env(ctx), detach = true, stdout = false, stderr = false })
  if h == nil then error(err, 0) end
end

local function result(out)
  if out ~= nil and out ~= "" then
    rex.log("info", out)
    return { message = out }
  end
end

local function confirm(title, yes)
  return rex.ui.pick{
    title = title,
    items = { { id = "no", title = "Cancel" }, { id = "yes", title = yes } },
  } == "yes"
end

-- Ask, unless the caller already passed the answer (rex do workflow_run id=idea text=...).
local function ask(spec, given)
  if given ~= nil and given ~= "" then return given end
  local text = rex.ui.input{ title = spec.title, placeholder = spec.placeholder, value = spec.value }
  if text == nil then return nil end
  text = trim(text)
  if text == "" then return nil end
  return text
end

local function pr_flow(ctx, url)
  local mode = rex.ui.pick{
    title = "PR",
    items = {
      { id = "review-github-pr", title = "Review", detail = "r" },
      { id = "review-github-pr-auto-approve", title = "Review (auto-approve)", detail = "a" },
      { id = "review-github-stack", title = "Review stack", detail = "s" },
      { id = "fix-github-pr", title = "Fix CI / address feedback", detail = "f" },
      { id = "explore-github-pr", title = "Explore", detail = "e" },
      { id = "checkout", title = "Just checkout", detail = "c" },
    },
  }
  if mode == nil then return end
  local launch = shell_quote(dotfiles .. "/workflows/tasks/launch-workflow")
  local command
  if mode == "checkout" then
    command = launch .. " --no-prompt review-github-pr " .. shell_quote(url)
  else
    local model = rex.ui.pick{ title = "Model", items = helper_json(ctx, { "models", mode }) }
    if model == nil then return end
    local prefix = model ~= "pinned" and ("WORKFLOW_MODEL=" .. model .. " ") or ""
    command = prefix .. launch .. " " .. mode .. " " .. shell_quote(url)
  end
  local repo, number = url:match("github%.com/[^/]+/([^/]+)/pull/(%d+)")
  local title = mode .. " " .. (repo and (repo .. "#" .. number) or "PR")
  helper(ctx, { "popup", "--background", title, home, command .. " && exit" })
end

-- A Linear issue doesn't name its repo: pick a local clone (linked PRs' repos and the team's
-- last repo come first; checkout-linear-issue remembers the pick), then start a worker in it.
-- Its first item starts or resumes a planning session for the issue instead.
local planning_flow  -- defined below; a Linear issue can start one
local function linear_issue_flow(ctx, url)
  local issue = helper_json(ctx, { "linear-repos", url })
  local repo = rex.ui.pick{
    title = "Repo for " .. issue.identifier,
    placeholder = issue.title,
    items = issue.items,
  }
  if repo == nil then return end
  -- "Start planning session" / "Resume planning": a planning tab for the issue, not a worker
  if repo == "planning" then return planning_flow(ctx, url) end
  local command = "WORKFLOW_REPO=" .. shell_quote(repo) .. " "
    .. shell_quote(dotfiles .. "/workflows/tasks/launch-workflow") .. " start-linear-issue " .. shell_quote(url)
  helper(ctx, { "popup", "--background", "start-linear-issue " .. issue.identifier:lower(), home, command .. " && exit" })
end

local github_pr = "github%.com/[^/]+/[^/]+/pull/"
local linear_issue = "linear%.app/[^/]+/issue/"

local function handle_url(ctx, url)
  if url:find(github_pr) then return pr_flow(ctx, url) end
  if url:find(linear_issue) then return linear_issue_flow(ctx, url) end
  helper_detached(ctx, { "run", "handle-url", url })
end

local function edit_project(ctx)
  local p = helper_json(ctx, { "project" })
  if p.root == nil then error("Not in a project", 0) end
  local items
  if not p.tracked then
    items = { { id = "track-project", title = "Track project", detail = "t" } }
  else
    local function mark(t, label) return (p.type == t and "✓ " or "") .. label end
    items = {
      { id = "orchestrator", title = mark("orchestrator", "Type: orchestrator"), detail = "o" },
      { id = "ongoing", title = mark("ongoing", "Type: ongoing"), detail = "g" },
      { id = "unset-project-type", title = mark("", "Type: none"), detail = "n" },
      { id = "untrack-project", title = "Untrack project (delete .workflow.yml)", detail = "X" },
    }
  end
  local choice = rex.ui.pick{ title = "Project: " .. p.name, items = items }
  if choice == nil then return end
  if choice == "orchestrator" or choice == "ongoing" then
    return result(helper(ctx, { "run", "set-project-type", "--dir", p.root, choice }))
  end
  if choice == "untrack-project" and not confirm("Untrack " .. p.name .. "?", "Yes, untrack") then return end
  return result(helper(ctx, { "run", choice, "--dir", p.root }))
end

-- Show a small floating pane saying what is loading while fn runs. Without a session to put
-- it in (rex do from outside Rex), fn just runs.
local function while_loading(message, fn)
  local layer = rex.session.new_layer{
    bounds = { 0.3, 0.4, 0.4, 0.15 },
    layout = rex.layout.block{
      flavor = terminal .. ".shell",
      label = "Loading",
      options = { cwd = home, initial_input = "clear; echo " .. shell_quote(message) .. "\r" },
    },
  }
  local ok, value = pcall(fn)
  if layer and layer.layer_id then rex.session.close_layer{ layer_id = layer.layer_id } end
  if not ok then error(value, 0) end
  return value
end

local function planning_item(c)
  local kind = ({ project = "Project", initiative = "Initiative", issue = "Issue" })[c.kind]
  local subtitle
  if kind then subtitle = kind .. (c.state ~= "" and (" · " .. c.state) or "") end
  local icon = c.kind == "assistant" and "person" or (c.started and "clock" or "document")
  return { id = c.target, title = c.name, subtitle = subtitle, icon = icon }
end

-- Pick a planning tab (or take a Linear URL), ask for a new one's Claude name, and start it.
planning_flow = function(ctx, target)
  if target == nil then
    local function load() return helper_json(ctx, { "planning", "items" }) end
    local choices
    if helper(ctx, { "planning", "cache" }) == "none" then
      choices = while_loading("Loading projects and initiatives from Linear…", load)
    else
      choices = load()
    end
    local items = {}
    -- rex.ui.pick takes at most 2,000; the oldest unstarted Linear items come last
    for i = 1, math.min(#choices, 2000) do items[i] = planning_item(choices[i]) end
    target = rex.ui.pick{ title = "Planning", placeholder = "Filter planning sessions, projects, initiatives", items = items }
    if target == nil then return end
  end
  local s = helper_json(ctx, { "planning", "suggest", target })
  if s.open then return result("Already open in Planning: " .. (s.remembered ~= "" and s.remembered or target)) end
  local command = shell_quote(dotfiles .. "/workflows/tasks/start-planning")
  local name = s.remembered
  if name == "" then
    name = ask({ title = "Claude name", value = s.suggestion })
    if name == nil then return end
    command = command .. " --name " .. shell_quote(name)
  end
  helper(ctx, { "popup", "--background", "Planning: " .. name, home, command .. " " .. shell_quote(target) .. " && exit" })
end

-- Open project: the list is a Rex picker rather than fzf in a popup, because a popup opened
-- just after the Workflow picker doesn't get keyboard focus. Opening it runs in a small popup.
local function open_repo(ctx, project)
  if project == nil then
    local r, err = rex.exec({ dotfiles .. "/workflows/tasks/open-repo", "--list" }, { timeout = 10 })
    if r == nil then error(err, 0) end
    if not r.ok then error(trim(r.stderr ~= "" and r.stderr or "open-repo --list failed"), 0) end
    local items = {}
    for line in r.stdout:gmatch("[^\n]+") do
      items[#items + 1] = { id = line, title = line, icon = "folder" }
    end
    project = rex.ui.pick{ title = "Open project", placeholder = "Filter projects", items = items }
    if project == nil then return end
  end
  return result(helper(ctx, { "run", "open-repo", project }))
end

-- The static entries, in menu order.
local cleanup_menu

local entries = {
  { id = "start-worktree", title = "New worktree…", icon = "branch",
    input = { title = "Branch description", placeholder = "What the branch is for" } },
  { id = "open-worktree", title = "Existing worktree…", icon = "branch" },
  { id = "idea", title = "Idea…", icon = "star",
    input = { title = "Idea", placeholder = "What to build; starts a worktree and an AI session" } },
  { id = "edit-project", title = "Edit project…", icon = "gear", run = edit_project },
  { id = "cleanup", title = "Clean up worktree / close tab", icon = "terminal",
    confirm = { "Clean up this worktree and close its tab?", "Yes, clean up" }, detached = true },
  { id = "open-repo", title = "Open project…", icon = "folder",
    run = function(ctx, text) return open_repo(ctx, text) end },
  { id = "clone-repo", title = "Clone project…", icon = "globe",
    input = { title = "Clone project", placeholder = "GitHub URL or org/repo" } },
  { id = "create-repo", title = "New project…", icon = "plus",
    input = { title = "New project (org/repo)", value = "justincampbell/" } },
  { id = "handle-url", title = "Handle URL…", icon = "link",
    input = { title = "URL", placeholder = "Linear, GitHub, Datadog, or Calendar URL" },
    run = function(ctx, text) return handle_url(ctx, text) end },
  { id = "planning", title = "Planning…", icon = "document",
    run = function(ctx) return planning_flow(ctx) end },
  { id = "cleanup-menu", title = "Clean up…", icon = "gear",
    run = function(ctx) return cleanup_menu(ctx) end },
  { id = "cleanup-bulk", title = "Clean up sessions in bulk…", icon = "terminal", sub = true },
  { id = "park", title = "Park: stop this worktree's server", icon = "server", sub = true },
  { id = "sweep", title = "Sweep stale worktrees (dry run, then confirm)", icon = "clock", sub = true },
  { id = "tidy", title = "Tidy tabs: sort them, drop empty sessions", icon = "terminal", sub = true },
}

local by_id = {}
for _, e in ipairs(entries) do by_id[e.id] = e end

local function run_entry(ctx, e, text)
  if e.confirm and not confirm(e.confirm[1], e.confirm[2]) then return end
  if e.input then
    text = ask(e.input, text)
    if text == nil then return end
  end
  if e.run then return e.run(ctx, text) end
  local args = { "run", e.id }
  if text then args[#args + 1] = text end
  if e.detached then return helper_detached(ctx, args) end
  return result(helper(ctx, args))
end

-- Projects and work items run straight through the helper.
local function run_id(ctx, id, text)
  if by_id[id] then return run_entry(ctx, by_id[id], text) end
  return result(helper(ctx, { "run", id }))
end

local function picker_item(e, title)
  return { id = e.id, title = title or e.title, icon = e.icon }
end

cleanup_menu = function(ctx)
  local items = {}
  for _, e in ipairs(entries) do
    if e.sub then items[#items + 1] = picker_item(e) end
  end
  local id = rex.ui.pick{ title = "Clean up", items = items }
  if id ~= nil then return run_id(ctx, id) end
end

rex.action{
  name = "workflow",
  title = "Workflow…",
  category = "Workflow",
  keywords = "worktree project planning idea url cleanup",
  run = function(ctx)
    local list = helper_json(ctx, { "list" })
    local items = {}
    for _, e in ipairs(entries) do
      if not e.sub then
        local title = e.title
        if list.repo ~= "" and (e.id == "start-worktree" or e.id == "open-worktree") then
          title = (e.id == "start-worktree" and "New " or "Existing ") .. list.repo .. " worktree…"
        end
        items[#items + 1] = picker_item(e, title)
      end
    end
    for _, item in ipairs(list.items) do
      items[#items + 1] = { id = item.id, title = item.title, subtitle = item.subtitle, icon = item.icon }
    end
    local id = rex.ui.pick{ title = "Workflow", placeholder = "Filter workflows and projects", items = items }
    if id ~= nil then return run_id(ctx, id) end
  end,
}

rex.action{
  name = "workflow_run",
  title = "Workflow: Run Entry",
  category = "Workflow",
  description = "Run a Workflow menu entry by id, e.g. rex do workflow_run id=idea text='...'",
  args = { id = "string", text = "string?" },
  run = function(ctx, args) return run_id(ctx, args.id, args.text) end,
}

rex.action{
  name = "workflow_pr",
  title = "Workflow: Open Pull Request…",
  category = "Workflow",
  description = "Pick a mode and model for a GitHub PR, then launch it (handle-workflow-url calls this)",
  args = { url = "string?" },
  run = function(ctx, args)
    local url = ask({ title = "Pull request URL" }, args.url)
    if url ~= nil then return pr_flow(ctx, url) end
  end,
}

rex.action{
  name = "workflow_linear_issue",
  title = "Workflow: Linear Issue…",
  category = "Workflow",
  description = "Pick the repo for a Linear issue, then start a worker on it (handle-workflow-url calls this)",
  args = { url = "string?" },
  run = function(ctx, args)
    local url = ask({ title = "Linear issue URL" }, args.url)
    if url ~= nil then return linear_issue_flow(ctx, url) end
  end,
}

rex.action{
  name = "workflow_planning",
  title = "Workflow: Planning…",
  category = "Workflow",
  description = "Pick a planning tab, or start one for a Linear project/initiative URL (handle-workflow-url calls this)",
  args = { target = "string?" },
  run = function(ctx, args) return planning_flow(ctx, args.target) end,
}

local function action_name(id)
  return "wf_" .. id:lower():gsub("[^a-z0-9]+", "_"):gsub("_+$", "")
end

for _, e in ipairs(entries) do
  rex.action{
    name = action_name(e.id),
    title = "Workflow: " .. e.title,
    category = "Workflow",
    run = function(ctx) return run_entry(ctx, e) end,
  }
end

-- Projects and work items become actions when the config loads; reload to pick up new ones.
local listed = rex.exec({ menu, "list", "--dir", home }, { timeout = 10 })
local dynamic = listed and listed.ok and rex.json.decode(listed.stdout)
if dynamic and dynamic.items then
  for _, item in ipairs(dynamic.items) do
    rex.action{
      name = action_name(item.id),
      title = "Workflow: " .. item.title,
      description = item.subtitle,
      category = "Workflow",
      run = function(ctx) return run_id(ctx, item.id) end,
    }
  end
else
  rex.log("warn", "workflow menu: could not list projects: " .. tostring(listed and listed.stderr))
end

rex.bind("ctrl+b>shift+w", "workflow")
rex.bind("ctrl+b>shift+x", "wf_cleanup")

-- tmux muscle memory for the rest of the old prefix table.

local function focused_cwd(ctx)
  local p = rex.block.call(terminal, "process", { block_id = ctx.block_id })
  local cwd = p and ((p.foreground and p.foreground.cwd) or (p.child and p.child.cwd))
  return cwd or home
end

-- Split the way the app's Split Pane Best Fit does: along the pane's longer side, measured in
-- pixels, so a wide pane gets a pane to its right and a tall one a pane below.
local function best_fit_direction(ctx)
  local s = rex.block.call(terminal, "size", { block_id = ctx.block_id })
  if s and s.columns and s.rows and s.cell_width_px and s.cell_height_px
      and s.rows * s.cell_height_px > s.columns * s.cell_width_px then
    return "vertical"
  end
  return "horizontal"
end

-- A pane beside or below the focused one (best fit), in its directory, zoomed to fill the
-- window, with a command typed into its shell, so the pane stays a shell when the command
-- exits. Tools for a worktree stay in its window: ctrl+b z unzooms to see the others, ctrl+b
-- h/j/k/l moves between them.
local function pane_with(name, title, command)
  rex.action{
    name = name,
    title = title,
    category = "Workflow",
    run = function(ctx)
      local created = rex.call("session.new_split", {
        session_id = ctx.session_id,
        anchor_id = ctx.block_id,
        direction = best_fit_direction(ctx),
        side = "after",
        focus = true,
        layout = rex.layout.block{
          flavor = terminal .. ".shell",
          options = { cwd = focused_cwd(ctx), initial_input = command() .. "\r" },
        },
      })
      local block = created and created.block_ids and created.block_ids[1]
      if not block then error("Couldn't split the focused pane", 0) end
      rex.call("session.zoom_block", { session_id = ctx.session_id, block_id = block, zoom = true })
    end,
  }
end

pane_with("ai_pane", "New Pane with AI CLI", function() return os.getenv("WORKFLOW_AI_CLI") or "claude" end)
pane_with("revise_pane", "New Pane with revise --dev", function() return "revise --dev" end)
pane_with("vim_pane", "New Pane with nvim File Picker",
  function() return [[nvim . -c "lua vim.schedule(function() require('fzf-lua').files() end)"]] end)

-- A floating shell in dir, optionally running a command. Created here rather than by
-- `menu popup`, because the app only moves keyboard focus to a popup an action creates itself.
local function popup(title, dir, command)
  local options = { cwd = dir }
  if command then options.initial_input = command .. "\r" end
  local _, err = rex.session.new_layer{
    bounds = { 0.1, 0.1, 0.8, 0.8 },
    focus = true,
    layout = rex.layout.block{ flavor = terminal .. ".shell", label = title, options = options },
  }
  if err ~= nil then error(err, 0) end
end

rex.action{
  name = "shell_popup",
  title = "Shell Popup",
  category = "Workflow",
  run = function(ctx) popup(nil, focused_cwd(ctx)) end,
}

-- The git menu from tmux-git-menu: every action runs in the focused pane's folder, in a popup
-- that closes when the command succeeds and stays open on its error.

local function git(dir, args)
  local argv = { "git", "-C", dir }
  for _, a in ipairs(args) do argv[#argv + 1] = a end
  local r = rex.exec(argv, { timeout = 10 })
  if r and r.ok then return trim(r.stdout) end
end

local function git_default_branch(dir)
  local ref = git(dir, { "symbolic-ref", "refs/remotes/origin/HEAD" })
  return ref and ref:gsub("^refs/remotes/origin/", "") or "main"
end

-- "main ↑2 ↓1 · +10 -3 ?2": the branch, commits ahead/behind its upstream, changed lines
-- (staged and unstaged), and untracked files.
local function git_header(dir)
  local branch = git(dir, { "branch", "--show-current" })
  if branch == nil or branch == "" then branch = "detached at " .. (git(dir, { "rev-parse", "--short", "HEAD" }) or "?") end
  local parts = { branch }
  local behind, ahead = (git(dir, { "rev-list", "--left-right", "--count", "@{u}...HEAD" }) or ""):match("(%d+)%s+(%d+)")
  if ahead and ahead ~= "0" then parts[#parts + 1] = "↑" .. ahead end
  if behind and behind ~= "0" then parts[#parts + 1] = "↓" .. behind end
  local changes = {}
  local stat = git(dir, { "diff", "--shortstat", "HEAD" }) or ""
  local added, removed = stat:match("(%d+) insertion"), stat:match("(%d+) deletion")
  if added then changes[#changes + 1] = "+" .. added end
  if removed then changes[#changes + 1] = "-" .. removed end
  local _, untracked = (git(dir, { "ls-files", "--others", "--exclude-standard" }) or ""):gsub("[^\n]+", "")
  if untracked > 0 then changes[#changes + 1] = "?" .. untracked end
  local header = table.concat(parts, " ")
  if #changes > 0 then header = header .. " · " .. table.concat(changes, " ") end
  return header
end

local function git_entries(default)
  local origin = shell_quote("origin/" .. default)
  return {
    { id = "r", title = "Rebase onto origin/" .. default, icon = "branch",
      command = "git fetch origin && git rebase " .. origin },
    { id = "m", title = "Check out " .. default .. " and pull", icon = "branch",
      command = "git checkout " .. shell_quote(default) .. " && git pull" },
    { id = "b", title = "Switch branch…", icon = "branch",
      command = "branch=$(git branch --sort=-committerdate --format='%(refname:short)'"
        .. " | fzf --header='Switch branch' --height=100%) || exit; git checkout \"$branch\"" },
    { id = "p", title = "Pull", icon = "globe", command = "git pull" },
    { id = "a", title = "Add (patch)…", icon = "plus", command = "git add -p" },
    { id = "u", title = "Reset (unstage)", icon = "document", command = "git reset" },
    { id = "c", title = "Commit…", icon = "document", command = "git commit -m", message = true },
    { id = "P", title = "Push", icon = "globe", command = "git push" },
  }
end

rex.action{
  name = "git_menu",
  title = "Git…",
  category = "Workflow",
  keywords = "rebase pull push commit branch checkout stage unstage add reset",
  run = function(ctx)
    local dir = focused_cwd(ctx)
    if git(dir, { "rev-parse", "--is-inside-work-tree" }) ~= "true" then
      error("Not a git repository: " .. dir, 0)
    end
    local entries = git_entries(git_default_branch(dir))
    local items, by_key = {}, {}
    for _, e in ipairs(entries) do
      items[#items + 1] = { id = e.id, title = e.title, icon = e.icon, detail = e.id }
      by_key[e.id] = e
    end
    local e = by_key[rex.ui.pick{ title = git_header(dir), placeholder = "Git action", items = items } or ""]
    if e == nil then return end
    local command = e.command
    if e.message then
      local message = ask({ title = "Commit message" })
      if message == nil then return end
      command = command .. " " .. shell_quote(message)
    end
    popup("git: " .. e.title:gsub("…$", ""), dir, command .. " && exit")
  end,
}

local function command_action(name, title, argv)
  rex.action{
    name = name,
    title = title,
    category = "Workflow",
    run = function()
      local r, err = rex.exec(argv, { timeout = 20 })
      if r == nil then error(err, 0) end
      if not r.ok then error(trim(r.stderr ~= "" and r.stderr or r.stdout), 0) end
      return result(trim(r.stdout))
    end,
  }
end

command_action("caffeine_on", "Caffeine On", { dotfiles .. "/bin/caffeine", "on" })
command_action("caffeine_off", "Caffeine Off", { dotfiles .. "/bin/caffeine", "off" })
command_action("pomodoro_start", "Pomodoro Start", { "/bin/sh", "-c", "pomodoro start" })
command_action("pomodoro_finish", "Pomodoro Finish",
  { "/bin/sh", "-c", "pomodoro finish || (nohup pomodoro break > /dev/null 2>&1 &)" })

rex.bind("ctrl+b>ctrl+b", "pane.focus_next")
rex.bind("ctrl+b>h", "pane.focus.left")
rex.bind("ctrl+b>j", "pane.focus.down")
rex.bind("ctrl+b>k", "pane.focus.up")
rex.bind("ctrl+b>l", "pane.focus.right")
rex.bind("ctrl+b>o", "pane.close_others")
rex.bind("ctrl+b>shift+'", "pane.split", { direction = "down" })
rex.bind("ctrl+b>shift+5", "pane.split", { direction = "right" })
rex.bind("ctrl+b>x", "pane.close")
rex.bind("ctrl+b>z", "pane.zoom")
rex.bind("ctrl+b>[", "pane.copy_mode.enter")
rex.bind("ctrl+b>c", "client.tab.new")
rex.bind("ctrl+b>n", "client.tab.next")
rex.bind("ctrl+b>,", "client.tab.rename")
rex.bind("ctrl+b>shift+7", "client.tab.close")
for i = 1, 9 do rex.bind("ctrl+b>" .. i, "client.tab.goto", { index = i }) end
rex.bind("ctrl+b>s", "session.switch")
rex.bind("ctrl+b>shift+s", "session.switch")
rex.bind("ctrl+b>shift+4", "session.rename")
rex.bind("ctrl+b>r", "client.config.reload")
rex.bind("ctrl+b>shift+c", "ai_pane")
rex.bind("ctrl+b>shift+r", "revise_pane")
rex.bind("ctrl+b>shift+v", "vim_pane")
rex.bind("ctrl+b>shift+1", "shell_popup")
rex.bind("ctrl+b>g", "git_menu")
rex.bind("ctrl+b>p", "pomodoro_start")
rex.bind("ctrl+b>shift+p", "pomodoro_finish")
rex.bind("ctrl+b>a", "caffeine_on")
rex.bind("ctrl+b>shift+a", "caffeine_off")
rex.bind("shift+up", "session.previous")
rex.bind("shift+down", "session.next")
rex.bind("shift+left", "client.tab.previous")
rex.bind("shift+right", "client.tab.next")
rex.bind("ctrl+shift+left", "client.tab.move.backward")
rex.bind("ctrl+shift+right", "client.tab.move.forward")
