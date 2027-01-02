-- Leaf module: pure functions, loads nothing. What an event of orrery's stream calls
-- for, help or the passthrough badge, and showing one thing at a time.
local M = {}

local ROOT = "*root-keymap*"
local ROOT_HELP_MODE = "root-keys-mode"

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

-- Whether EVENT, decoded, says that passthrough is on: that every key goes to the
-- window. False when it describes no keymap, as when orrery stops.
function M.passthrough(event)
  local keymap = keymapOf(event)
  return keymap ~= nil and keymap.passthrough == true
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
