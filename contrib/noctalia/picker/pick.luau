-- orrery's picker, shipped in contrib/noctalia.
--
-- A request needs only {"kind": "window" | "context" | "embed" | "tree"}; it may override
-- the kind's prompt, source, action, delete and preview. Opened with the request
-- as the panel context:
--   noctalia msg panel-open orrery/picker:pick '{"kind":"window"}'
--
-- It runs SOURCE, shows its items as KIND says, and runs ACTION with the chosen
-- item's designator ("@id") appended: the list | pick | act pipeline, with the
-- pick in a panel. Nothing goes back to the caller. An optional DELETE (argv)
-- runs the same way on Delete, and the panel stays open over SOURCE fetched again.
-- With "preview":true, opened as orrery/picker:pick-preview (the wide panel), a
-- kind that can shows the selected item's image beside the list.

local Tree = require("./lib/tree.luau")
local Rows = require("./lib/rows.luau")
local Views = require("./lib/views.luau")
local Request = require("./lib/request.luau")

local ICON_PX = 28
local INDENT_PX = 18
local CARET_PX = 16
local MAX_ROWS = 80
-- Rows have fixed heights, so the list's height is known from its rows: two
-- lines (title and subtitle) or one (a row with no subtitle).
local TWO_LINE_PX = 46
local ONE_LINE_PX = 30
local ROW_GAP_PX = 2
local LIST_SLACK_PX = 16 -- the scroll's own inset, found by trying
local LIST_MAX_PX = 1240 -- what fits in the manifest's max_height, less the header
-- A kind with a preview shows the selected item's image beside the list, in
-- the wide panel (pick-preview). The list keeps the narrow panel's width.
local LIST_PX = 736
local PREVIEW_MIN_PX = 600
local SETTLE_S = "0.12" -- the selection must rest this long before a capture

local DEFAULTS = {
  window = {
    prompt = "Attach a window",
    source = { "orrery", "--json", "windows" },
    action = { "orrery", "attach-window" },
  },
  context = {
    prompt = "Switch context",
    source = { "orrery", "--json", "contexts" },
    action = { "orrery", "switch-context" },
  },
  embed = {
    prompt = "Embed a context",
    source = { "orrery", "--json", "contexts" },
    action = { "orrery", "embed-context" },
  },
  tree = {
    prompt = "Focus a window",
    source = { "orrery", "--json", "tree" },
    action = { "orrery", "focus-window" },
    delete = { "orrery", "detach-window" },
  },
}

local request, problem
local items, shown, query, selected = {}, {}, "", 1
local windowsById = {}
local collapsed = {}
local icons = {}
local opens = 0
local listPx -- the list's height, fixed when the source arrives
local previewOf, previewPath -- the preview target last asked for, and its image file
local captures = 0 -- counts capture requests; a later one supersedes the rest
-- noctalia caches an image by its path, so no name may come back, even after a
-- reload resets CAPTURES: names carry the time the script loaded.
local LOADED = tostring(os.time())
local treeContext -- the current context's id, from the tree's first item

local function str(value)
  if type(value) == "string" and value ~= "" then
    return value
  end
  return nil
end

local function iconFor(appId)
  if not appId then
    return nil
  end
  if icons[appId] == nil then
    icons[appId] = noctalia.appIconPath(appId, ICON_PX) or false
  end
  return icons[appId] or nil
end

local ctx = { names = {}, current = nil, icon = iconFor, hidden = Tree.hiddenByMinimised }

-- The preview target of window W, the arguments of ./preview: its
-- foreign-toplevel identifier and the size it took (0 when not known, which
-- keeps the capture whole); nil without an identifier.
local function windowTarget(w)
  local identifier = str(w.identifier)
  return identifier and table.concat({ "window", identifier, tostring(w.width or 0), tostring(w.height or 0) }, " ")
end

-- The preview target of the box (a context's area or a container's rect) ID
-- names, composed by ./preview from its windows.
local function boxTarget(id)
  return "box " .. id
end

-- Whether ITEM can collapse: any container but the root, which would only
-- hide everything.
local function collapsible(item)
  return item.kind == "container" and item.parent ~= nil
end

-- Collapses every container but the root (STATE true), or expands every one (STATE nil). The selection stays on ITEM, or
-- moves to the container that now hides it.
local function foldAll(state)
  return function(item)
    if state then
      for _, each in ipairs(items) do
        if collapsible(each) then
          collapsed[each.id] = true
        end
      end
    else
      collapsed = {}
    end
    local target = item
    while query == "" and Tree.folded(target, collapsed) do
      target = target.parent
    end
    return target
  end
end

-- Steps from row INDEX to the next container among the shown ROWS, down for
-- STEP 1 and up for -1, wrapping. Stays put when there is no other.
local function containerStep(step)
  return function(_, rows, index)
    for offset = 1, #rows - 1 do
      local row = rows[(index - 1 + step * offset) % #rows + 1]
      if row.kind == "container" then
        return row
      end
    end
    return rows[index]
  end
end

-- How each kind of item reads: TEXT is what the query matches, ROW what a row
-- shows, and VIEWS what Tab cycles through. A view sorts by a numeric FIELD,
-- smallest first, keeps only the items KEEP accepts, or both; a view whose
-- field the source does not serve is skipped. A view's START is the row
-- selected while the query is empty.
--
-- A kind may also have LOOKUP, a second query fetched on open for ROW to read;
-- LOAD, which turns the source's JSON into items; ROWS, which replaces the
-- view and the fuzzy ranking; FIRST, the row ROWS selects first; and KEYS,
-- handlers by chord for the selected item. A handler returns the item to
-- select after it, or nil when the key does nothing there (then Enter picks,
-- Tab cycles the view and Delete runs the request's DELETE, as for every kind).
--
-- An item may be INACTIVE: the cursor passes over it, and it cannot be picked.
local kinds = {
  window = {
    lookup = {
      argv = { "orrery", "--json", "contexts" },
      take = function(contexts)
        for _, c in ipairs(contexts) do
          ctx.names[c.id] = str(c.name) or tostring(c.position)
          if c.current then
            ctx.current = c.id
          end
        end
      end,
    },
    text = function(w)
      local names = {}
      for _, id in ipairs(w.contexts or {}) do
        table.insert(names, ctx.names[id] or id)
      end
      return table.concat({ str(w.title) or "", str(w.app_id) or "", table.concat(names, " ") }, " ")
    end,
    preview = windowTarget,
    row = function(w)
      return Rows.windowRow(w, ctx)
    end,
    views = {
      { name = "all", label = "All windows" },
      { name = "orphans", label = "Orphans only", keep = Rows.orphan },
      { name = "minimised", label = "Minimised here", keep = Rows.minimisedHere },
    },
  },
  context = {
    text = function(c)
      return str(c.name) or tostring(c.position)
    end,
    row = function(c)
      return Rows.contextRow(c)
    end,
    preview = function(c)
      return boxTarget(c.id)
    end,
    views = {
      { name = "sequence", label = "In sequence", field = "position" },
      { name = "recent", label = "Most recent", field = "recency", start = 2 },
    },
  },
  -- The current context's tree. Containers start expanded; a query opens the
  -- containers of every match. Enter on a window picks it.
  tree = {
    lookup = {
      argv = { "orrery", "--json", "windows" },
      take = function(windows)
        for _, w in ipairs(windows) do
          windowsById[w.id] = w
        end
      end,
    },
    -- Keeps the context's id (the first item's), then links each item to its
    -- parent: the nearest earlier item one level up, since the tree is depth first.
    load = function(value)
      treeContext = value[1] and value[1].id
      return Tree.link(value)
    end,
    rows = function(all)
      return Tree.visibleRows(all, query, collapsed, noctalia.fuzzyScore)
    end,
    -- A window row's capture, from the lookup; a container's windows, composed.
    preview = function(item)
      if item.kind == "container" then
        return treeContext and ("box " .. treeContext .. " " .. item.id) or nil
      end
      return windowTarget(windowsById[item.id] or {})
    end,
    first = function(rows)
      return Tree.first(rows, query)
    end,
    row = function(item)
      local row = Rows.treeRow(item, ctx)
      row.caret = collapsible(item) and ((query == "" and collapsed[item.id]) and "chevron-right" or "chevron-down") or nil
      return row
    end,
    keys = {
      -- Toggle a container (the root stays open); a window falls through to a pick.
      enter = function(item)
        if collapsible(item) then
          collapsed[item.id] = not collapsed[item.id] or nil
        end
        return item.kind == "container" and item or nil
      end,
      -- Expand a collapsed container, else step to its first child.
      right = function(item, rows, index)
        if item.kind ~= "container" then
          return nil
        end
        if query == "" and collapsed[item.id] then
          collapsed[item.id] = nil
          return item
        end
        local child = rows[index + 1]
        return (child and child.parent == item) and child or nil
      end,
      -- Delete runs on a window only: a container stays.
      delete = function(item)
        return item.kind ~= "window" and item or nil
      end,
      ["shift+left"] = foldAll(true),
      ["shift+right"] = foldAll(nil),
      tab = containerStep(1),
      ["shift+tab"] = containerStep(-1),
      -- Collapse an expanded container, else step to the parent.
      left = function(item)
        if collapsible(item) and query == "" and not collapsed[item.id] then
          collapsed[item.id] = true
          return item
        end
        return item.parent
      end,
    },
  },
}

-- The contexts again, less the unnamed and the current. One embedded here already
-- is inactive: greyed, passed over by the cursor, and not to be picked.
kinds.embed = table.clone(kinds.context)
kinds.embed.load = Rows.embedChoices
kinds.embed.row = Rows.embedRow
kinds.embed.views = {
  { name = "sequence", label = "In sequence", field = "position", keep = Rows.embeddable },
  { name = "recent", label = "Most recent", field = "recency", keep = Rows.embeddable },
}

local function kind()
  return request and kinds[request.kind]
end

-- The view chosen for each kind, by name, kept across opens and restarts.
local viewNames = {}

local function viewsPath()
  local dir = noctalia.pluginDataDir()
  return dir and (dir .. "/views.json")
end

local function loadViewNames()
  local path = viewsPath()
  local raw = path and noctalia.readFile(path)
  local value = raw and noctalia.json.decode(raw)
  viewNames = type(value) == "table" and value or {}
end

local function saveViewNames()
  local path = viewsPath()
  if path then
    noctalia.writeFile(path, noctalia.json.encode(viewNames))
  end
end

local function servedViews()
  return Views.served(kind() and kind().views or {}, items)
end

local function currentView()
  local served = servedViews()
  for _, view in ipairs(served) do
    if view.name == viewNames[request.kind] then
      return view
    end
  end
  return served[1]
end

local function cycleView()
  local served = servedViews()
  if #served < 2 then
    return
  end
  local following = served[1]
  for index, view in ipairs(served) do
    if view == currentView() then
      following = served[index % #served + 1]
    end
  end
  viewNames[request.kind] = following.name
  saveViewNames()
end

local function viewed()
  return Views.apply(currentView(), items, ctx)
end

local function resetSelection()
  local view, first = currentView(), kind() and kind().first
  selected = (first and first(kind().rows(items))) or (query == "" and view and view.start) or 1
end

local function matching()
  local base = viewed()
  if query == "" then
    return base
  end
  local scored = {}
  for index, item in ipairs(base) do
    local score = noctalia.fuzzyScore(query, kind().text(item))
    if score then
      table.insert(scored, { item = item, score = score, index = index })
    end
  end
  table.sort(scored, function(a, b)
    if a.score ~= b.score then
      return a.score > b.score
    end
    return a.index < b.index
  end)
  local out = {}
  for _, s in ipairs(scored) do
    table.insert(out, s.item)
  end
  return out
end

-- The rows to show: the kind's own, or its items as viewed and ranked.
local function visibleItems()
  local k = kind()
  if not k then
    return {}
  end
  return k.rows and k.rows(items) or matching()
end

-- Run ARGV on ITEM, show what orrery says against it, then call AFTER, if any.
local function act(argv, item, after)
  argv = table.clone(argv)
  table.insert(argv, "@" .. item.id)
  noctalia.runAsync(argv, function(result)
    local said = str(result.stderr)
    if said then
      noctalia.notifyError("orrery", said)
    end
    if after then
      after()
    end
  end)
end

local function choose()
  local item = shown[selected]
  if not item or item.inactive then
    return
  end
  act(request.action, item)
  panel.close()
end

local press -- a chord on the selected row, defined with the keys below

local function rowHeight(r)
  return r.subtitle and TWO_LINE_PX or ONE_LINE_PX
end

-- The height of ROWS as a list, up to what the panel holds. Fixed while the
-- panel is open: it is centred, so a resize moves the search box.
local function listHeight(rows)
  local px = LIST_SLACK_PX
  for index = 1, math.min(#rows, MAX_ROWS) do
    px += rowHeight(kind().row(rows[index])) + ROW_GAP_PX
  end
  return math.min(px, LIST_MAX_PX)
end

local function rowKey(index)
  return "row-" .. index .. (index == selected and "|sel" or "")
end

local function rowView(item, index)
  local r = kind().row(item)
  local on = index == selected
  local cells = {}
  if r.depth then
    table.insert(cells, ui.box({ width = r.depth * INDENT_PX, height = 1 }))
    table.insert(cells, r.caret and ui.glyph({ name = r.caret, size = CARET_PX, width = CARET_PX, color = "on_surface_variant" })
      or ui.box({ width = CARET_PX, height = 1 }))
  end
  -- Opacity keeps its last value, so always set.
  local leadOpacity = r.muted and 0.5 or 1
  local textOpacity = r.inactive and 0.5 or 1
  table.insert(cells, r.icon and ui.image({ path = r.icon, width = ICON_PX, height = ICON_PX, fit = "contain", opacity = leadOpacity })
    or ui.glyph({ name = r.glyph, size = 22, color = "on_surface_variant", opacity = leadOpacity }))
  table.insert(cells, ui.column({ gap = 2, flexGrow = 1, opacity = textOpacity }, {
    ui.label({ text = r.title, maxLines = 1, color = on and "primary" or "on_surface" }),
    r.subtitle and ui.label({ text = r.subtitle, maxLines = 1, fontSize = 11, color = "on_surface_variant" }) or nil,
  }))
  if r.tag then
    table.insert(cells, ui.label({ text = r.tag, maxLines = 1, fontSize = 11, color = "tertiary" }))
  end
  table.insert(cells, ui.label({ text = r.badge, maxLines = 1, fontSize = 11, color = r.badgeColor or "on_surface_variant", opacity = textOpacity }))
  return ui.row({
    key = rowKey(index),
    height = rowHeight(r),
    gap = 10,
    align = "center",
    paddingH = 10,
    paddingV = 6,
    radius = 8,
    fill = r.inactive and "shadow/0.35" or on and "primary/0.25" or nil,
    onClick = not r.inactive and function()
      selected = index
      press("enter")
    end or nil,
  }, cells)
end

local function removeFile(path)
  if path then
    noctalia.runAsync({ "rm", "-f", path })
  end
end

-- Shows PATH as the preview, removing the image it replaces.
local function setPreview(path)
  if path ~= previewPath then
    removeFile(previewPath)
    previewPath = path
  end
end

local render

-- Makes the image TARGET names (see windowTarget) once the selection has
-- rested on it, unless the selection or the panel moves on first; with none,
-- clears the preview. Each image gets a new file name.
local function requestPreview(target)
  captures += 1
  local ticket, open = captures, opens
  local current = function()
    return ticket == captures and open == opens
  end
  if not target then
    setPreview(nil)
    return
  end
  noctalia.runAsync({ "sleep", SETTLE_S }, function()
    if not current() then
      return
    end
    local path = noctalia.pluginDataDir() .. "/preview-" .. LOADED .. "-" .. ticket .. ".jpg"
    local argv = string.split(target, " ")
    table.insert(argv, 1, noctalia.pluginDir() .. "/preview")
    table.insert(argv, path)
    noctalia.runAsync(argv, function(result)
      if not current() then
        removeFile(path)
        return
      end
      setPreview(result.exitCode == 0 and path or nil)
      render()
    end)
  end)
end

-- Whether to show the selected item's preview: the request asks for one (and
-- opens the wide panel), and the kind can make one.
local function previewing()
  return request ~= nil and request.preview == true and kind().preview ~= nil
end

-- The list, beside the selected item's preview when previewing.
local function body(list)
  if not previewing() then
    return list
  end
  -- Follows the target, not the row: a lookup arriving after the source
  -- gives the same row one.
  local item = shown[selected]
  local target = item and kind().preview(item)
  if target ~= previewOf then
    previewOf = target
    requestPreview(target)
  end
  return ui.row({ gap = 12, flexGrow = 1, align = "stretch" }, {
    ui.column({ width = LIST_PX, align = "stretch" }, { list }),
    ui.column({ flexGrow = 1, align = "center", justify = "center", radius = 8, fill = "surface_container" }, {
      previewPath and ui.image({ path = previewPath, width = 800, height = math.max(listPx or 0, PREVIEW_MIN_PX), fit = "contain" })
        or ui.label({ text = target and "…" or "", color = "on_surface_variant" }),
    }),
  })
end

render = function()
  shown = visibleItems()
  local limit = math.min(#shown, MAX_ROWS)
  selected = math.clamp(selected, math.min(1, limit), limit)
  selected = Views.active(shown, selected, 1) or Views.active(shown, selected, -1) or selected
  local rows = {}
  for index = 1, limit do
    table.insert(rows, rowView(shown[index], index))
  end
  panel.render(ui.column({ padding = 12, gap = 8, flexGrow = 1, align = "stretch" }, {
    ui.row({ gap = 8, align = "center" }, {
      ui.label({ text = (request and str(request.prompt)) or "Pick", fontSize = 15, fontWeight = "bold" }),
      ui.label({
        text = (#servedViews() > 1 and currentView()) and (currentView().label .. "  ·  Tab") or "",
        fontSize = 11,
        color = "on_surface_variant",
      }),
      ui.label({
        text = problem or (#shown .. " of " .. #items),
        fontSize = 11,
        color = problem and "error" or "on_surface_variant",
        flexGrow = 1,
        textAlign = "end",
        maxLines = 2,
      }),
    }),
    ui.input({
      key = "query-" .. opens,
      value = "",
      placeholder = "Search",
      focus = true,
      flexGrow = 0,
      onChange = function(text)
        query = text
        resetSelection()
        render()
      end,
    }),
    -- A column holds the list's height: noctalia sizes a scroll by its rows alone.
    body(ui.column({ height = previewing() and math.max(listPx or 0, PREVIEW_MIN_PX) or listPx, flexGrow = 1, align = "stretch" }, {
      ui.scroll({ key = "rows", flexGrow = 1, gap = ROW_GAP_PX, align = "stretch", revealKey = rowKey(selected) }, rows),
    })),
  }))
end

-- The source's JSON as the kind's items.
local function loadItems(value)
  items = kind().load and kind().load(value) or value
end

-- Run ARGV and hand its decoded JSON to TAKE, unless the panel has been opened again since.
local function fetch(argv, take)
  local open = opens
  noctalia.runAsync(argv, function(result)
    if open ~= opens then
      return
    end
    local value, err = nil, nil
    if result.exitCode ~= 0 then
      err = str(result.stderr) or ("exit " .. tostring(result.exitCode))
    else
      value, err = noctalia.json.decode(result.stdout)
    end
    if value == nil then
      problem = table.concat({ table.concat(argv, " "), tostring(err) }, ": ")
    else
      take(value)
    end
    render()
  end)
end

local moves = { up = -1, down = 1, ["ctrl+p"] = -1, ["ctrl+n"] = 1 }

-- Delete: run the request's DELETE on the selected item, then fetch the
-- source again. The panel stays open, and the selection stays on its row.
local function deleteSelected()
  local item = shown[selected]
  if not (item and request.delete) then
    return
  end
  act(request.delete, item, function()
    fetch(request.source, loadItems)
  end)
end

-- What a chord does when the kind's handler does not act.
local defaults = {
  enter = choose,
  tab = function()
    cycleView()
    resetSelection()
    render()
  end,
  delete = deleteSelected,
}

-- The kind's handler for CHORD, where it acts on the selected row; else the default.
press = function(chord)
  local handler = kind() and kind().keys and kind().keys[chord]
  local target = handler and shown[selected] and handler(shown[selected], shown, selected)
  if target then
    shown = visibleItems()
    selected = table.find(shown, target) or selected
    render()
  elseif defaults[chord] then
    defaults[chord]()
  end
end

function onKey(chord, pressed)
  if not pressed then
    return
  end
  if moves[chord] then
    selected = Views.active(shown, selected + moves[chord], moves[chord]) or selected
    render()
  else
    press(chord)
  end
end

function onOpen(context)
  opens += 1
  loadViewNames()
  items, shown, query, selected, problem = {}, {}, "", 1, nil
  windowsById, collapsed, listPx = {}, {}, nil
  ctx.names, ctx.current = {}, nil
  treeContext = nil
  previewOf = nil
  setPreview(nil)
  local decoded, err = noctalia.json.decode(context or "")
  request, problem = Request.merge(decoded, DEFAULTS)
  if not request then
    problem = err and ("bad request: " .. tostring(err)) or problem
    render()
    return
  end
  local lookup = kind().lookup
  if lookup then
    fetch(lookup.argv, lookup.take)
  end
  fetch(request.source, function(value)
    loadItems(value)
    listPx = listHeight(visibleItems())
    resetSelection()
  end)
  render()
end
