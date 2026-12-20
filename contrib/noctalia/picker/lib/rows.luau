-- Leaf module: pure functions, loads nothing, holds no state; the panel
-- supplies lookups in ctx.
local M = {}

-- V when it is a string with something in it, else nil.
local function str(v)
  if type(v) == "string" and v ~= "" then
    return v
  end
  return nil
end

M.str = str

-- The icon, glyph, title and subtitle shared by window rows.
local function windowFields(w, ctx)
  local appId = str(w.app_id)
  local icon = nil
  if type(ctx.icon) == "function" and appId then
    icon = ctx.icon(appId)
  end
  return {
    icon = icon,
    glyph = "app-window",
    title = str(w.title) or appId or str(w.id),
    subtitle = appId or "",
  }
end

-- Whether the window belongs to no context.
function M.orphan(w)
  return type(w.contexts) ~= "table" or #w.contexts == 0
end

-- Whether the window is minimised in the current context.
function M.minimisedHere(w, ctx)
  return type(w.minimised) == "table" and table.find(w.minimised, ctx.current) ~= nil
end

-- Whether the context is offered for embedding in the current one.
function M.embeddable(c)
  return str(c.name) ~= nil and c.current ~= true
end

-- CONTEXTS, each marked inactive when the current one embeds it already.
function M.embedChoices(contexts)
  local embedded = {}
  for _, c in contexts do
    if c.current == true and type(c.embeds) == "table" then
      embedded = c.embeds
    end
  end
  for _, c in contexts do
    c.inactive = table.find(embedded, c.id) ~= nil
  end
  return contexts
end

-- A number as compact text with up to two decimals.
function M.size(n)
  local s = string.format("%.2f", n)
  s = string.gsub(s, "0+$", "")
  s = string.gsub(s, "%.$", "")
  return s
end

local function formatValue(v)
  local t = type(v)
  if t == "number" then
    return M.size(v)
  elseif t == "string" then
    return v
  elseif t == "boolean" then
    return tostring(v)
  elseif t == "table" then
    if #v == 0 then
      return "none"
    end
    local parts = {}
    for i, x in v do
      parts[i] = formatValue(x)
    end
    return table.concat(parts, " ")
  end
  return ""
end

-- The params object as sorted "key value" pairs, or nil when not a table.
function M.params(p)
  if type(p) ~= "table" then
    return nil
  end
  local keys = {}
  for k in p do
    table.insert(keys, k)
  end
  table.sort(keys, function(a, b)
    return tostring(a) < tostring(b)
  end)
  local parts = {}
  for i, k in keys do
    parts[i] = tostring(k) .. " " .. formatValue(p[k])
  end
  return table.concat(parts, ", ")
end

-- How a row marks an item out of sight, by the state's name: the lead dims,
-- and the badge names the state in the state's colour. Orphan and minimised
-- rows of every kind read alike.
local OUT_OF_SIGHT = { orphan = "tertiary", minimised = "secondary" }

local function outOfSight(row, state, badge)
  row.muted = state ~= nil
  row.badge = state and ((badge ~= "" and badge .. "  " or "") .. state) or badge
  row.badgeColor = state and OUT_OF_SIGHT[state]
end

local function namesBadge(w, ctx)
  local names = {}
  if type(w.contexts) == "table" then
    for i, id in w.contexts do
      local name = type(ctx.names) == "table" and ctx.names[id] or nil
      names[i] = str(name) or str(id) or ""
    end
  end
  local badge = table.concat(names, " · ")
  if w.focused == true then
    badge = badge .. "  ●"
  end
  return badge
end

-- A row for a window in the window list.
function M.windowRow(w, ctx)
  local row = windowFields(w, ctx)
  local badge = namesBadge(w, ctx)
  local state = nil
  if M.orphan(w) then
    state = "orphan"
  elseif M.minimisedHere(w, ctx) then
    state = "minimised"
  end
  outOfSight(row, state, badge)
  return row
end

-- A row for a context in the context list.
function M.contextRow(c)
  local pos = type(c.position) == "number" and c.position or 0
  local n = type(c.windows) == "table" and #c.windows or 0
  local badge = tostring(pos)
  if c.current == true then
    badge = badge .. "  ●"
  end
  return {
    glyph = "layout-grid",
    title = str(c.name) or ("context " .. tostring(pos)),
    subtitle = tostring(n) .. " windows",
    badge = badge,
  }
end

-- C's context row, greyed and tagged TAG when C is inactive: it cannot be picked.
local function choiceRow(c, tag)
  local row = M.contextRow(c)
  if c.inactive then
    row.inactive, row.muted = true, true
    row.tag = tag
  end
  return row
end

-- A row for a context to embed.
function M.embedRow(c)
  return choiceRow(c, "embedded")
end

-- A row for a pad: its windows, or that it is defined and not made yet, and
-- whether it is shown.
function M.padRow(p)
  local subtitle = "pad · not made yet"
  if str(p.id) then
    subtitle = "pad · " .. tostring(type(p.windows) == "table" and #p.windows or 0) .. " windows"
  end
  return {
    glyph = "note",
    title = str(p.name) or "",
    subtitle = subtitle,
    badge = p.shown == true and "shown" or "",
  }
end

-- A row that makes a new context or pad, named as typed.
function M.createRow(item)
  return {
    glyph = "plus",
    title = "New " .. item.create .. " ‘" .. item.name .. "’",
    badge = "",
  }
end

-- A row for any destination of the send picker: a new one, a pad, or a
-- context, greyed when it is inactive (the current one).
function M.destinationRow(item)
  if item.create then
    return M.createRow(item)
  elseif item.pad then
    return M.padRow(item)
  end
  return choiceRow(item, "here")
end

-- A row for a tree item (container or window).
function M.treeRow(item, ctx)
  local row
  if item.kind == "container" then
    row = {
      glyph = "layout-columns",
      title = str(item.rule) or "",
      subtitle = M.params(item.params),
    }
  else
    row = windowFields(item, ctx)
  end
  row.depth = item.depth
  local badge = ""
  if type(item.weight) == "number" and item.weight ~= 1 then
    badge = "×" .. M.size(item.weight)
  end
  if item.focused == true then
    badge = badge .. "  ●"
  end
  local state = item.minimised == true and "minimised" or nil
  outOfSight(row, state, badge)
  -- A window inside a minimised container dims too, without the badge.
  if ctx.hidden then
    row.muted = ctx.hidden(item)
  end
  return row
end

return M
