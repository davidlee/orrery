-- Leaf module: pure functions, loads nothing. What help and what notice an event of
-- orrery's stream calls for, and showing one thing at a time.
local M = {}

local ROOT = "*root-keymap*"
local ROOT_HELP_MODE = "root-keys-mode"
local PASSTHROUGH = "*passthrough-keymap*"
local LEAVE = "leave-keymap"

-- The keymap EVENT, decoded, describes, and its name. Nil when it describes none.
local function keymapOf(event)
  local keymap = event.event == "snapshot" and event.keymap or event
  if type(keymap) == "table" and type(keymap.name) == "string" then
    return keymap, keymap.name
  end
  return nil
end

-- The help to show after EVENT, decoded: its PANEL, "mode" or "root", the keymap
-- to QUERY, and the KEYMAP the event describes. Nil for none: at root, in a mode
-- named in the array QUIET, or when orrery stops.
function M.wanted(event, quiet)
  local keymap, name = keymapOf(event)
  if not keymap or name == ROOT or table.find(quiet, name) then
    return nil
  elseif name == ROOT_HELP_MODE then
    return { panel = "root", query = ROOT, keymap = keymap }
  end
  return { panel = "mode", query = name, keymap = keymap }
end

-- The name of the keymap a notice should announce after EVENT, decoded, or nil for
-- none. Only passthrough: with no binding firing, orrery looks dead.
function M.announced(event)
  local _, name = keymapOf(event)
  return name == PASSTHROUGH and name or nil
end

-- The notice of passthrough, its TITLE and BODY. ITEMS, the binds of its keymap,
-- say which keys leave it.
function M.notice(items)
  local keys = {}
  for _, item in ipairs(items) do
    if item.command == LEAVE then
      table.move(item.keys, 1, #item.keys, #keys + 1, keys)
    end
  end
  local body = "Every key goes to the window."
  if #keys > 0 then
    body ..= " " .. table.concat(keys, " or ") .. " leaves."
  end
  return { title = "PASSTHROUGH", body = body }
end

-- A function that takes a value and has PERFORM, called with the value and a
-- function to call when done, bring it about. One call of PERFORM ends before the
-- next starts, and the values that came meanwhile are skipped for the latest.
-- Nil is taken to hold at the start.
function M.latest(perform)
  local wanted, current, busy = nil, nil, false
  local function settle()
    if busy or wanted == current then
      return
    end
    busy = true
    local value = wanted
    perform(value, function()
      busy, current = false, value
      settle()
    end)
  end
  return function(value)
    wanted = value
    settle()
  end
end

return M
