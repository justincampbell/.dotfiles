-- rex do ~/.dotfiles/rex/tidy.lua --all
-- Failed --keep-open tabs stay open so their output can be read.

local function view_of(session_id)
  rex.call("session.attach", { session_id = session_id })
  return rex.call("session.view", { session_id = session_id })
end

local function sort_key(session_label, window)
  local label = string.lower(window.label or "")
  return (label == string.lower(session_label or "") and "0" or "1") .. label .. "\0" .. window.window_id
end

local function sort_session(session_id)
  local view = view_of(session_id)
  if not view or not view.windows then return end

  local want = {}
  for i, w in ipairs(view.windows) do want[i] = w end
  table.sort(want, function(a, b) return sort_key(view.label, a) < sort_key(view.label, b) end)

  local sorted = true
  for i, w in ipairs(want) do
    if w.window_id ~= view.windows[i].window_id then sorted = false break end
  end
  if sorted then return end

  for _, w in ipairs(want) do
    rex.call("session.move_window", { session_id = session_id, window_id = w.window_id })
  end
end

local function destroy_if_empty(session_id)
  local view = view_of(session_id)
  if view and view.session_id and (view.windows == nil or next(view.windows) == nil) then
    rex.call("session.destroy", { session_id = session_id })
  end
end

local function window_blocks(window)
  local ids = {}
  for _, layer in ipairs(window.layers or {}) do
    for _, block in ipairs(layer.blocks or {}) do ids[#ids + 1] = block.block_id end
  end
  return ids
end

local function close_if_clean_exit(ctx, ev)
  if ev.exit_code ~= 0 then return end
  local session_id = ev.session_id or ctx.session_id
  for _, w in ipairs((view_of(session_id) or {}).windows or {}) do
    local ids = window_blocks(w)
    if #ids == 1 and ids[1] == (ev.block_id or ctx.block_id) then
      rex.call("session.close_window", { session_id = session_id, window_id = w.window_id })
      destroy_if_empty(session_id)
    end
  end
end

local function on_change(ctx, ev)
  sort_session(ev.session_id or ctx.session_id)
end

rex.on("window_created", on_change)
rex.on("window_label_changed", on_change)
rex.on("session_label_changed", on_change)
rex.on("session_created", function(_, ev) sort_session(ev.session.session_id) end)
rex.on("window_closed", function(ctx, ev) destroy_if_empty(ev.session_id or ctx.session_id) end)
rex.on("terminal.child_exited", close_if_clean_exit)

local list = rex.call("session.list") or { sessions = {} }
for _, s in ipairs(list.sessions) do
  sort_session(s.session_id)
  destroy_if_empty(s.session_id)
end
