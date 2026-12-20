-- Leaf module: pure functions, loads nothing. The items of orrery's keymap query
-- as the panels' rows: what a row is called, and how its keys are written.
local M = {}

local NO_HEADING = "Other"
local NO_NAME = "λ" -- a key bound to a function

local SIGNS = {
  Left = "←", Right = "→", Up = "↑", Down = "↓", Next = "PgDn", Prior = "PgUp",
  WheelLeft = "Wheel←", WheelRight = "Wheel→", WheelUp = "Wheel↑", WheelDown = "Wheel↓",
  grave = "`", slash = "/", backslash = "\\", period = ".", comma = ",",
  apostrophe = "'", semicolon = ";",
}

local SIDES = { left = true, right = true, top = true, bottom = true }
local SIDE_SUFFIXES = { "%-left$", "%-right$", "%-up$", "%-down$" }

local function str(v)
  if type(v) == "string" and v ~= "" then
    return v
  end
  return nil
end

-- KEY's modifiers, such as "Super+Shift+", and its sign.
local function parts(key)
  local modifiers, name = string.match(key, "^(.*%+)([^+]+)$")
  name = name or key
  return modifiers or "", SIGNS[name] or string.match(name, "^XF86(.+)$") or name
end

-- Whether SIGNS are three or more digits, each the one after the last.
local function isRun(signs)
  for i, sign in ipairs(signs) do
    if not string.match(sign, "^%d$") or (i > 1 and tonumber(sign) ~= tonumber(signs[i - 1]) + 1) then
      return false
    end
  end
  return #signs > 2
end

-- KEYS as labels, one for those that share their modifiers: "Super+← → ↑ ↓",
-- "Super+1–9".
function M.labels(keys)
  local order, signs = {}, {}
  for _, key in ipairs(keys) do
    local modifiers, sign = parts(key)
    if not signs[modifiers] then
      signs[modifiers] = {}
      table.insert(order, modifiers)
    end
    table.insert(signs[modifiers], sign)
  end
  local out = {}
  for _, modifiers in ipairs(order) do
    local group = signs[modifiers]
    local text = isRun(group) and group[1] .. "–" .. group[#group] or table.concat(group, " ")
    table.insert(out, modifiers .. text)
  end
  return out
end

-- The command of ITEM with its arguments.
local function nameOf(item)
  local command = str(item.command)
  return command and table.concat({ command, table.unpack(item.arguments or {}) }, " ") or NO_NAME
end

-- The name ITEM shares with the binds that differ from it only in a side or a
-- number: "focus" for focus-left, "switch-context N" for switch-context 1. Its own
-- name when it has none.
local function familyOf(item)
  local command = str(item.command)
  local arguments = item.arguments or {}
  local last = arguments[#arguments]
  if command and last then
    if string.match(last, "^%-?%d+$") then
      return command .. " N"
    elseif SIDES[last] then
      return command
    end
  elseif command then
    for _, suffix in ipairs(SIDE_SUFFIXES) do
      local stem, count = string.gsub(command, suffix, "")
      if count > 0 then
        return stem
      end
    end
  end
  return nameOf(item)
end

-- The first sentence of DOC, on one line.
local function sentence(doc)
  local line = string.gsub(str(doc) or "", "%s+", " ")
  local stop = string.find(line, ". ", 1, true)
  return stop and string.sub(line, 1, stop) or line
end

-- A row for each of ITEMS: its key labels, its command, and a summary, left out when
-- several call the same command, since it would be the same for each.
function M.rows(items)
  local calls = {}
  for _, item in ipairs(items) do
    local name = str(item.command) or NO_NAME
    calls[name] = (calls[name] or 0) + 1
  end
  local out = {}
  for _, item in ipairs(items) do
    table.insert(out, {
      keys = M.labels(item.keys),
      command = nameOf(item),
      summary = calls[str(item.command) or NO_NAME] == 1 and sentence(item.doc) or "",
    })
  end
  return out
end

-- ITEMS under their headings, in order: { heading, rows }, a row for each family,
-- with its name and key labels. A family of one goes by its own name.
function M.groups(items)
  local groups, byHeading = {}, {}
  for _, item in ipairs(items) do
    local heading = str(item.heading) or NO_HEADING
    local group = byHeading[heading]
    if not group then
      group = { heading = heading, families = {}, byName = {} }
      byHeading[heading] = group
      table.insert(groups, group)
    end
    local name, family = nameOf(item), familyOf(item)
    local row = group.byName[family]
    if not row then
      row = { name = name, keys = {} }
      group.byName[family] = row
      table.insert(group.families, row)
    elseif row.name ~= name then
      row.name = family
    end
    for _, key in ipairs(item.keys) do
      table.insert(row.keys, key)
    end
  end
  local out = {}
  for _, group in ipairs(groups) do
    local rows = {}
    for _, row in ipairs(group.families) do
      table.insert(rows, { command = row.name, keys = M.labels(row.keys) })
    end
    table.insert(out, { heading = group.heading, rows = rows })
  end
  return out
end

return M
