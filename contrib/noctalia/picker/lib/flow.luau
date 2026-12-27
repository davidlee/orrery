-- The rows kind's flow: modes, tickets and effects as a pure state machine.
-- Leaf module: requires nothing, calls nothing, reads no clock. The panel
-- feeds it events and runs the effects it returns (design sec-2, sec-3).
--
--   list --Tab--> actions --Tab/Shift+Tab--> list
--   list --Enter--> busy (actions set) --reply--> finished | list
--   list --Enter--> finished (no actions)
--   list --Delete--> deleting --done--> list
--   any --close--> closed (cancel run, unless finished)
--
-- Events: key{chord, repeated, item}, query{text}, reply{slot, ticket, items,
-- problem}, done{slot, ticket, ok, problem}, tick, close.
-- Effects: fetch{slot, ticket, argv}, run{argv[, slot, ticket]}, close,
-- notify{text}, seed{text}, select{id}.
local M = {}

local NONE = {}

-- The request's flags; Request.merge leaves them nil when there are none.
local function flagsOf(s)
  return s.request.flags or NONE
end

local function active(item)
  return type(item) == "table" and item.inactive ~= true and type(item.id) == "string" and item.id ~= ""
end

-- A fresh argv: BASE followed by the EXTRA strings.
local function argvOf(base, ...)
  local out = table.clone(base)
  for _, v in { ... } do
    table.insert(out, v)
  end
  return out
end

-- Takes the next ticket for SLOT; S must already be a private copy.
local function ticketFor(s, slot)
  s.last += 1
  s.expect[slot] = s.last
  return s.last
end

local function fetchEffect(s, slot, argv)
  return { type = "fetch", slot = slot, ticket = ticketFor(s, slot), argv = argv }
end

local function fetchRows(s)
  local argv = table.clone(s.request.source)
  for i, flag in flagsOf(s) do
    if s.on[i] then
      table.insert(argv, flag.arg)
    end
  end
  if s.request.querySource then
    table.insert(argv, s.query)
  end
  return fetchEffect(s, "rows", argv)
end

local function runAction(s, command, ...)
  s.mode = "finished"
  return { { type = "run", argv = argvOf(command, ...) }, { type = "close" } }
end

-- Leaves busy or deleting for the list: LEADING effects, then the query seeded back.
local function toList(s, leading)
  s.mode = "list"
  s.row = nil
  table.insert(leading, { type = "seed", text = s.query })
  return leading
end

local function flagIndex(s, chord)
  for i, flag in flagsOf(s) do
    if flag.key == chord then
      return i
    end
  end
  return nil
end

local function toggleFlag(s, i)
  s.on = table.clone(s.on)
  s.on[i] = not s.on[i]
  return { fetchRows(s) }
end

local function openActions(s, item)
  s.mode = "actions"
  s.saved = { query = s.query, id = item.id }
  s.row = item
  s.actionItems = nil
  s.actionsQuery = ""
  s.actionsProblem = nil
  return { { type = "seed", text = "" }, fetchEffect(s, "actions", argvOf(s.request.actions, item.id)) }
end

local function lookUpFirstAction(s, item)
  s.mode = "busy"
  s.row = item
  return { fetchEffect(s, "default", argvOf(s.request.actions, item.id)) }
end

local function startDelete(s, item)
  s.mode = "deleting"
  s.row = item
  s.expect.rows = nil -- a rows reply from before the Delete would show the old list
  return { { type = "run", slot = "delete", ticket = ticketFor(s, "delete"), argv = argvOf(s.request.delete, item.id) } }
end

local function backToList(s)
  local saved = s.saved
  s.mode = "list"
  s.expect.actions = nil
  s.query = saved.query
  s.saved, s.row, s.actionItems, s.actionsProblem = nil, nil, nil, nil
  local effects = { { type = "seed", text = saved.query }, { type = "select", id = saved.id } }
  if s.request.refresh then
    table.insert(effects, fetchRows(s))
  end
  return effects
end

local listKeys = {
  enter = function(s, item)
    if s.request.actions then
      return lookUpFirstAction(s, item)
    end
    return runAction(s, s.request.action, item.id)
  end,
  ["shift+enter"] = function(s, item)
    if not s.request.alternate then
      return {}
    end
    return runAction(s, s.request.alternate, item.id)
  end,
  tab = function(s, item)
    return s.request.actions and openActions(s, item) or {}
  end,
  delete = function(s, item)
    return s.request.delete and startDelete(s, item) or {}
  end,
}

local function listKey(s, ev)
  local i = flagIndex(s, ev.chord)
  if i then
    return toggleFlag(s, i)
  end
  local handler = listKeys[ev.chord]
  if handler and active(ev.item) then
    return handler(s, ev.item)
  end
  return {}
end

local function actionsKey(s, ev)
  if ev.chord == "enter" and active(ev.item) then
    return runAction(s, s.request.action, s.row.id, ev.item.id)
  elseif ev.chord == "tab" or ev.chord == "shift+tab" then
    return backToList(s)
  end
  return {}
end

-- Replies: applied only for the ticket their slot awaits.
local replies = {
  rows = function(s, ev)
    if ev.items then
      s.rows, s.problem = ev.items, nil
    else
      s.problem = ev.problem
    end
    return {}
  end,
  actions = function(s, ev)
    s.actionItems = ev.items or {}
    s.actionsProblem = not ev.items and ev.problem or nil
    return {}
  end,
  default = function(s, ev)
    local first = ev.items and ev.items[1]
    if active(first) then
      return runAction(s, s.request.action, s.row.id, first.id)
    end
    local text = ev.problem
    if ev.items then
      text = first and "first action is inactive" or ("no actions for " .. (s.row.title or s.row.id))
    end
    return toList(s, { { type = "notify", text = text } })
  end,
}

local function onReply(s, ev)
  local handler = replies[ev.slot]
  return handler and handler(s, ev) or {}
end

-- A failed run with no problem was already reported by the panel.
local function onDone(s, ev)
  local effects = {}
  if not ev.ok and ev.problem then
    table.insert(effects, { type = "notify", text = ev.problem })
  end
  effects = toList(s, effects)
  table.insert(effects, fetchRows(s))
  return effects
end

local function onTick(s)
  if s.mode == "list" and s.request.refresh and s.expect.rows == nil then
    return { fetchRows(s) }
  end
  return {}
end

local function onQuery(s, ev)
  if s.mode == "list" then
    if s.request.querySource and s.query ~= ev.text then
      s.query, s.rows, s.problem = ev.text, nil, nil
      return { fetchRows(s) }
    end
    s.query = ev.text
  elseif s.mode == "actions" then
    s.actionsQuery = ev.text
  end
  return {}
end

local function onKey(s, ev)
  if ev.repeated then
    return {}
  elseif s.mode == "list" then
    return listKey(s, ev)
  elseif s.mode == "actions" then
    return actionsKey(s, ev)
  end
  return {}
end

local function onClose(s)
  local cancel = s.mode ~= "finished" and s.request.cancel
  s.mode = "closed"
  s.expect = {}
  return cancel and { { type = "run", argv = cancel } } or {}
end

local handlers = {
  key = onKey,
  query = onQuery,
  tick = onTick,
  close = onClose,
}

function M.open(request)
  local s = { request = request, mode = "list", last = 0, expect = {}, on = {}, query = "" }
  for i, flag in flagsOf(s) do
    s.on[i] = flag.on == true
  end
  return s, { fetchRows(s) }
end

-- A ticketed event (reply, done) applies once, to the slot that awaits it.
local function awaited(state, ev)
  return state.expect[ev.slot] ~= nil and state.expect[ev.slot] == ev.ticket
end

function M.step(state, ev)
  if state.mode == "closed" then
    return state, {}
  end
  local handler = handlers[ev.type]
  if ev.type == "reply" or ev.type == "done" then
    if not awaited(state, ev) then
      return state, {}
    end
    handler = ev.type == "reply" and onReply or onDone
  end
  if not handler then
    return state, {}
  end
  -- ignored events leave the state as it was: key and query are no-ops
  -- while busy, deleting or finished, and onKey/onQuery then change nothing
  local s = table.clone(state)
  s.expect = table.clone(state.expect)
  if ev.type == "reply" or ev.type == "done" then
    s.expect[ev.slot] = nil
  end
  return s, handler(s, ev)
end

local function chordLabel(chord)
  return (string.gsub(chord, "%a+", function(word)
    return string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2)
  end))
end

local function listHint(s)
  local parts = { "Enter pick" }
  if s.request.alternate then
    table.insert(parts, "Shift+Enter new window")
  end
  if s.request.actions then
    table.insert(parts, "Tab actions")
  end
  if s.request.delete then
    table.insert(parts, "Delete remove")
  end
  for i, flag in flagsOf(s) do
    table.insert(parts, chordLabel(flag.key) .. " " .. flag.label .. (s.on[i] and " ✓" or ""))
  end
  return table.concat(parts, " · ")
end

local hints = {
  actions = "Enter run · Tab back",
  busy = "Looking up actions…",
  deleting = "Deleting…",
}

function M.view(s)
  local interactive = s.mode == "list" or s.mode == "actions"
  local v = {
    mode = s.mode,
    items = s.rows or {},
    query = s.query,
    hint = s.mode == "list" and listHint(s) or hints[s.mode] or "",
    input = interactive,
    clicks = interactive,
    problem = s.problem,
  }
  if s.mode == "actions" then
    v.items, v.query, v.problem = s.actionItems or {}, s.actionsQuery, s.actionsProblem
  end
  return v
end

return M
