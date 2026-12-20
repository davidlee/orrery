-- Leaf module: pure functions, loads nothing, holds no state. Where the
-- selection can go (orrery IMP-208): the contexts and pads a picker offers, the
-- rows that make a new one, and the orrery commands each runs.
local M = {}

local function str(v)
  if type(v) == "string" and v ~= "" then
    return v
  end
  return nil
end

local function trim(s)
  return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

-- What orrery's commands take for ITEM: a new row's name, else "@" and its id.
function M.designator(item)
  return item.create and item.name or ("@" .. item.id)
end

-- CONTEXTS, the current one marked inactive: the selection is there already.
function M.sendChoices(contexts)
  for _, c in contexts do
    c.inactive = c.current == true
  end
  return contexts
end

-- The pads query's items, each marked a pad.
function M.padItems(pads)
  for _, p in pads do
    p.pad = true
  end
  return pads
end

-- The names of CONTEXTS and PADS that have one, in that order.
function M.names(contexts, pads)
  local out = {}
  for _, list in { contexts, pads } do
    for _, item in list do
      local name = str(item.name)
      if name then
        table.insert(out, name)
      end
    end
  end
  return out
end

-- A row per kind in KINDS ("context", "pad") that makes one named QUERY,
-- trimmed: none when it is blank or NAMES holds it already.
function M.creations(query, names, kinds)
  local name = trim(query)
  if name == "" or table.find(names, name) then
    return {}
  end
  local out = {}
  for _, kind in kinds do
    table.insert(out, { create = kind, name = name })
  end
  return out
end

local function isPad(item)
  return item.pad == true or item.create == "pad"
end

-- The commands, run in order, that send ITEM's selection there, or CARRY it
-- (the user follows). A pad takes the focused window by name, and carrying shows it.
function M.commands(item, carry)
  if isPad(item) then
    local out = { { "orrery", "send-to-pad", item.name } }
    if carry then
      table.insert(out, { "orrery", "show-pad", item.name })
    end
    return out
  end
  local verb = carry and "carry-to-context" or "move-to-context"
  return { { "orrery", verb, M.designator(item) } }
end

-- Whether ITEM is a context the list holds, so can be renamed.
function M.renamable(item)
  return not isPad(item) and item.create == nil and item.id ~= nil
end

-- The command that names ITEM's context TEXT, trimmed; nil when TEXT is blank.
function M.renameCommand(item, text)
  local name = trim(text or "")
  if name == "" then
    return nil
  end
  return { "orrery", "rename-context", name, M.designator(item) }
end

return M
