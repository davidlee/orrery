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

-- A row for a tree item (container, embed or window).
function M.treeRow(item, ctx)
  local row
  if item.kind == "container" then
    row = {
      glyph = "layout-columns",
      title = str(item.rule) or "",
      subtitle = M.params(item.params),
    }
  elseif item.kind == "embed" then
    row = {
      glyph = "picture-in-picture",
      title = str(item.name) or str(item.id),
      subtitle = "embed",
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

-- The largest integer key of T (0 when none), since a decoded list with a
-- hole in it has no reliable length.
local function lastIndex(t, maxRows)
  local n = 0
  for k in t do
    if type(k) == "number" and k % 1 == 0 and k > n then
      n = k
      if maxRows and n > maxRows then
        return n
      end
    end
  end
  return n
end

-- The items of a source's STDOUT, read with DECODE (noctalia's decoder: the
-- value, or nil and an error), or nil and a problem. The decoder maps [] and
-- {} alike and null to a hole, so the shape is checked on the text. A null
-- after the last row is not seen after decoding and is absent.
-- A paged source supplies OUT and SEEN across pages and a per-page MAXROWS.
-- The string checks are written out inline in one loop: each Lua call and loop
-- iteration costs about a microsecond under noctalia's budget hook (DEC-454).
function M.sourceItems(stdout, decode, out, seen, maxRows)
  if string.match(stdout, "^%s*(.)") ~= "[" then
    return nil, "output is not a JSON array"
  end
  local list, err = decode(stdout)
  if type(list) ~= "table" then
    return nil, tostring(err)
  end
  out, seen = out or {}, seen or {}
  local offset, length = #out, lastIndex(list, maxRows)
  if maxRows and length > maxRows then
    return nil, "too many rows in page"
  end
  for i = 1, length do
    local row = list[i]
    if type(row) ~= "table" then
      out[offset + i] = { inactive = true, tag = "bad row" }
    else
      local id, title, subtitle, mark, tag, match = row.id, row.title, row.subtitle, row.mark, row.tag, row.match
      local item = {
        inactive = row.inactive == true or nil,
        title = type(title) == "string" and title ~= "" and title or nil,
        subtitle = type(subtitle) == "string" and subtitle ~= "" and subtitle or nil,
        mark = type(mark) == "string" and mark ~= "" and mark or nil,
        tag = type(tag) == "string" and tag ~= "" and tag or nil,
        match = type(match) == "string" and match ~= "" and match or nil,
      }
      if type(id) == "string" and id ~= "" and not string.find(id, "\0", 1, true) then
        item.id = id
        if seen[id] then
          item.inactive, item.tag = true, "duplicate id"
        end
        seen[id] = true
      else
        item.inactive, item.tag = true, "bad id"
      end
      out[offset + i] = item
    end
  end
  return out
end

-- The row for source item ITEM; a row with no id shows a placeholder title.
function M.sourceRow(item)
  local row = {
    glyph = item.mark or "note",
    title = item.title or item.id or "(bad row)",
    subtitle = item.subtitle,
    tag = item.tag,
    badge = "",
  }
  if item.inactive then
    row.inactive, row.muted = true, true
  end
  return row
end

-- What a query matches in source item ITEM: its match, else title, subtitle and tag.
function M.sourceText(item)
  local match, subtitle, tag = item.match, item.subtitle, item.tag
  if match then
    return match
  end
  local lead = item.title or item.id or ""
  if not subtitle and not tag then
    return lead
  end
  local parts = {}
  for _, part in { lead, subtitle or "", tag or "" } do
    if part ~= "" then
      table.insert(parts, part)
    end
  end
  return table.concat(parts, " ")
end

-- The items of a host RESULT of a source command (noctalia's runAsync result,
-- or { started = false, argv = ARGV } when it could not start), or nil and a
-- problem. A start failure, timedOut, stdoutTruncated or a failed exit is a
-- problem before any decode, since a cut stream can still decode as a prefix.
function M.replyProblem(result)
  local stdout = result.stdout or ""
  if result.started == false then
    return "could not start: " .. table.concat(result.argv, " ")
  elseif result.timedOut then
    return "timed out after " .. #stdout .. " bytes of output"
  elseif result.stdoutTruncated then
    return "output cut at " .. #stdout .. " bytes"
  elseif result.exitCode ~= 0 then
    return str(string.match(result.stderr or "", "^%s*(.-)%s*$")) or ("exit " .. tostring(result.exitCode))
  end
end

function M.reply(result, decode)
  local problem = M.replyProblem(result)
  if problem then
    return nil, problem
  end
  return M.sourceItems(result.stdout or "", decode)
end

-- Whether item lists A and B (A may be nil) draw and rank alike: the same
-- length, and each pair equal in the fields sourceItems produces. One loop,
-- the field reads written out (DEC-454).
-- With FIRST and LAST, compare just the new range of an accumulating B.
function M.same(a, b, first, last)
  if a == nil or #a < #b or (not first and #a ~= #b) then
    return false
  end
  for i = first or 1, last or #b do
    local x, y = a[i], b[i]
    if x.id ~= y.id or x.title ~= y.title or x.subtitle ~= y.subtitle or x.mark ~= y.mark
      or x.tag ~= y.tag or x.match ~= y.match or x.inactive ~= y.inactive then
      return false
    end
  end
  return true
end

-- Decode a command-backed preview. Capture arguments name the existing helper's
-- modes and omit its output path, which the picker owns.
local function captureArgs(value)
  if type(value) ~= "table" then
    return nil
  end
  local n = #value
  if not ((value[1] == "window" and n == 4) or (value[1] == "box" and (n == 2 or n == 3))) then
    return nil
  end
  local count = 0
  for k, arg in value do
    if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0
      or type(arg) ~= "string" or arg == "" or string.find(arg, "\0", 1, true) then
      return nil
    end
    count += 1
  end
  return count == n and value or nil
end

function M.previewReply(result, decode)
  if M.replyProblem(result) then
    return nil
  end
  local value = decode(result.stdout or "")
  if type(value) ~= "table" then
    return nil
  end
  local capture = captureArgs(value.capture)
  local image = str(value.image)
  local text = str(value.text)
  if not (capture or image or text) then
    return nil
  end
  return { capture = capture, image = image, text = text }
end

-- The preview VALUE as the user asked to see it: its text alone when they
-- prefer text and it has some, else every form it came with.
function M.previewForm(value, preferText)
  if preferText and value and value.text then
    return { text = value.text }
  end
  return value
end


return M
