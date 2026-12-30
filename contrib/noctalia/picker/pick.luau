-- orrery's picker, shipped in contrib/noctalia.
--
-- A request needs only {"kind": "window" | "context" | "send" | "embed" | "tree"}; it
-- may override the kind's prompt, source, action, delete and preview. Opened with the
-- request as the panel context:
--   noctalia msg panel-open orrery/picker:pick '{"kind":"window"}'
--
-- It runs SOURCE, shows its items as KIND says, and runs ACTION with the chosen
-- item's designator ("@id") appended: the list | pick | act pipeline, with the
-- pick in a panel. Nothing goes back to the caller, but a rows request may name
-- a CANCEL to run when the panel closes with nothing picked. An optional DELETE (argv)
-- runs the same way on Delete, and the panel stays open over SOURCE fetched again.
-- With "preview":true, opened as orrery/picker:pick-preview (the wide panel), a
-- kind that can shows the selected item's image beside the list; the rows kind
-- takes a command there, which makes the selected row's image or text.
--
-- The send kind (IMP-208) lists the contexts, then the pads, and runs its own
-- commands (lib/destinations.luau), not ACTION: Enter sends the selection (the
-- run, else the outlined container, else the focused window) there and the user
-- stays; Shift+Enter carries it, and the user follows. A pad takes the
-- selection as one float, and a carry shows the pad. In the send and context kinds,
-- a query that names nothing adds a row that makes a context of that name (and,
-- in send, a pad). Ctrl+R on a context, in every kind that lists contexts, asks
-- for its new name in place of the query: Enter renames it, Escape closes the
-- panel. A line under the list says the kind's keys.
--
-- The rows kind lists any source: its SOURCE prints a JSON array of rows
-- (lib/rows.luau), ranked and drawn as the other kinds are. Every decision of
-- what a key does, which command runs and when a reply counts is lib/flow.luau's;
-- this file turns host callbacks into its events, runs the effects it returns,
-- ranks, moves the selection and draws what its view says. The preview is not
-- part of that flow: requestPreview, shared by every kind, runs its commands and
-- drops the replies of a row or an open since left.

local Tree = require("./lib/tree.luau")
local Rows = require("./lib/rows.luau")
local Views = require("./lib/views.luau")
local Rank = require("./lib/rank.luau")
local Flow = require("./lib/flow.luau")
local Request = require("./lib/request.luau")
local Pages = require("./lib/pages.luau")
local Destinations = require("./lib/destinations.luau")

local str = Rows.str

local ICON_PX = 28
local INDENT_PX = 18
local CARET_PX = 16
local MAX_ROWS = 80
local RANK_BATCH = 3000
-- Rows have fixed heights, so the list's height is known from its rows: two
-- lines (title and subtitle) or one (a row with no subtitle).
local TWO_LINE_PX = 46
local ONE_LINE_PX = 30
local ROW_GAP_PX = 2
local LIST_SLACK_PX = 16 -- the scroll's own inset, found by trying
local LIST_MAX_PX = 1240 -- what fits in the manifest's max_height, less the header
-- A kind with a preview shows the selected item's image beside the list, in
-- the wide panel (pick-preview). The list keeps the narrow panel's width.
-- A command preview may come as an image and as text: Ctrl+T prefers the text.
local LIST_PX = 736
local PREVIEW_MIN_PX = 600
-- Command previews share a fixed viewport across images, text and refreshes.
local ROWS_PREVIEW_PX = 800
local SETTLE_S = "0.12" -- the selection must rest this long before a capture

-- Chords a request flag may claim; each is also captured in plugin.toml.
local FLAG_CHORDS = { "ctrl+h", "ctrl+o" }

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
  send = {
    prompt = "Send to context",
    source = { "orrery", "--json", "contexts" },
    action = { "orrery", "move-to-context" }, -- not run: the kind runs its own commands
  },
  embed = {
    prompt = "Embed a context",
    source = { "orrery", "--json", "contexts" },
    action = { "orrery", "embed-context" },
  },
  rows = { prompt = "Pick" }, -- a request names its own source and action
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
local previewOf, previewValue -- the preview target and its displayed result
local previewBusy = false
local preferText = false -- Ctrl+T's choice, kept from one open to the next
local captures = 0 -- counts capture requests; a later one supersedes the rest
-- noctalia caches an image by its path, so no name may come back, even after a
-- reload resets CAPTURES: names carry the time the script loaded.
local LOADED = tostring(os.time())
local treeContext -- the current context's id, from the tree's first item
local pads = {} -- the send kind's pads, from its lookup
local renaming, renameText -- the context Ctrl+R is renaming, and its new name so far
local inputs = 0 -- counts the inputs shown; a new key gives an empty one
local pendingId -- the id to select once the source arrives again
local flow, view -- the rows kind's Flow state and its view; nil for every other kind
local seedText = "" -- what the input starts with when it has a new key
local growList -- whether the next render of the rows may make the list taller
local ranking, rankScheduled -- one paged-list search and at most one queued hop
local pagedRunning, pagedPending -- serialize sources, retaining the latest request

local function pagedList()
  return flow and request.paged and view.mode ~= "actions"
end

local function searching()
  return pagedList() and ranking and not ranking.done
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

-- Whether ITEM can collapse: any container or embed but the root, which would
-- only hide everything.
local function collapsible(item)
  return Tree.holdsRows(item) and item.parent ~= nil
end

-- Collapses every container and embed but the root (STATE true), or expands every
-- one (STATE nil). The selection stays on ITEM, or moves to the one that now hides it.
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

-- Steps from row INDEX to the next container or embed among the shown ROWS, down for
-- STEP 1 and up for -1, wrapping. Stays put when there is no other.
local function containerStep(step)
  return function(_, rows, index)
    for offset = 1, #rows - 1 do
      local row = rows[(index - 1 + step * offset) % #rows + 1]
      if Tree.holdsRows(row) then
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
-- A kind may also have REPLY, which turns a command's host result into items or
-- a problem in place of the JSON decode (the rows kind, which runs through
-- lib/flow.luau and has no commands or keys here); LOOKUP, a second query fetched on open
-- for ROW to read; LOAD, which turns the source's JSON into items; ROWS, which replaces the
-- view and the fuzzy ranking; FIRST, the row ROWS selects first; and KEYS,
-- handlers by chord for the selected item. A handler returns the item to
-- select after it, or nil when the key does nothing there (then Enter picks,
-- Tab cycles the view and Delete runs the request's DELETE, as for every kind).
--
-- An item may be INACTIVE: the cursor passes over it, and it cannot be picked.
local kinds = {
  window = {
    hint = "Enter attach · Tab view",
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
    hint = "Enter switch · Ctrl+R rename · Tab view · a new name makes a context",
    create = { "context" },
    rename = true,
    text = function(c)
      return str(c.name) or tostring(c.position)
    end,
    row = function(c)
      return c.create and Rows.createRow(c) or Rows.contextRow(c)
    end,
    -- A context's windows, composed; a pad, or a row that makes one, has no plan.
    preview = function(c)
      return (c.id and not c.pad) and boxTarget(c.id) or nil
    end,
    views = {
      { name = "sequence", label = "In sequence", field = "position" },
      { name = "recent", label = "Most recent", field = "recency", start = 2 },
    },
  },
  -- The current context's tree. Containers start expanded; a query opens the
  -- containers of every match. Enter on a window picks it.
  tree = {
    hint = "Enter focus · Delete detach · ← → fold · Tab next container",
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
    -- A window row's capture, from the lookup; a container's windows, or those of
    -- the context an embed shows, composed.
    preview = function(item)
      if item.kind == "embed" then
        return boxTarget(item.id)
      end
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
      -- Toggle a container or an embed (the root stays open); a window falls through to a pick.
      enter = function(item)
        if collapsible(item) then
          collapsed[item.id] = not collapsed[item.id] or nil
        end
        return Tree.holdsRows(item) and item or nil
      end,
      -- Expand a collapsed container, else step to its first child.
      right = function(item, rows, index)
        if not Tree.holdsRows(item) then
          return nil
        end
        if query == "" and collapsed[item.id] then
          collapsed[item.id] = nil
          return item
        end
        local child = rows[index + 1]
        return (child and child.parent == item) and child or nil
      end,
      -- Delete runs on a window only: a container or an embed stays.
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

-- Any source's rows: the host result goes to Rows.reply whole, so a cut or
-- timed-out reply is a problem, never a prefix of rows.
kinds.rows = {
  hint = "Enter pick",
  reply = function(result)
    return Rows.reply(result, noctalia.json.decode)
  end,
  text = Rows.sourceText,
  row = Rows.sourceRow,
}

-- The contexts again, less the unnamed and the current. One embedded here already
-- is inactive: greyed, passed over by the cursor, and not to be picked.
kinds.embed = table.clone(kinds.context)
kinds.embed.hint = "Enter embed · Ctrl+R rename · Tab view"
kinds.embed.create = nil
kinds.embed.load = Rows.embedChoices
kinds.embed.row = Rows.embedRow
kinds.embed.views = {
  { name = "sequence", label = "In sequence", field = "position", keep = Rows.embeddable },
  { name = "recent", label = "Most recent", field = "recency", keep = Rows.embeddable },
}

-- The contexts, then the pads, to send the selection to. The current context is
-- inactive. A query that names nothing adds rows that make a context or a pad.
kinds.send = table.clone(kinds.context)
kinds.send.hint = "Enter send · Shift+Enter carry, and follow · Ctrl+R rename · Tab view"
kinds.send.create = { "context", "pad" }
kinds.send.load = Destinations.sendChoices
kinds.send.row = Rows.destinationRow
kinds.send.commands = Destinations.commands
kinds.send.lookup = {
  argv = { "orrery", "--json", "pads" },
  take = function(value)
    pads = Destinations.padItems(value)
  end,
}
kinds.send.more = function()
  return pads
end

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

-- BASE ranked by the query, the best MAX_ROWS first, and how many match; all of
-- it while there is no query.
local function ranked(base)
  if query == "" or (flow and request.querySource) then
    return base, #base
  end
  return Rank.top(base, query, kind().text, noctalia.fuzzyScore, MAX_ROWS)
end

-- The rows to show: the kind's own, or its items as viewed and ranked; then
-- its further items ranked (MORE), then the rows that make one (CREATE). Also
-- how many rows that is before the cut to MAX_ROWS.
local function visibleItems()
  local k = kind()
  if not k then
    return {}, 0
  end
  local out, count
  if k.rows then
    out = k.rows(items)
    count = #out
  else
    out, count = ranked(viewed())
  end
  local more = k.more and k.more() or {}
  local moreItems, moreCount = ranked(more)
  for _, item in moreItems do
    table.insert(out, item)
  end
  count += moreCount
  if k.create then
    for _, item in Destinations.creations(query, Destinations.names(items, more), k.create) do
      table.insert(out, item)
      count += 1
    end
  end
  return out, count
end

-- Run each of ARGVS in turn, showing what orrery says; stop at one that fails.
-- Then call AFTER, if any, with whether all of them ran and, when not, why,
-- and whether that was shown already.
local function runAll(argvs, after, index)
  index = index or 1
  local argv = argvs[index]
  if not argv then
    if after then
      after(true)
    end
    return
  end
  local started = noctalia.runAsync(argv, function(result)
    local said = str(result.stderr)
    if said then
      noctalia.notifyError("orrery", said)
    end
    if result.exitCode == 0 then
      runAll(argvs, after, index + 1)
    elseif after then
      after(false, said or ("exit " .. tostring(result.exitCode)), said ~= nil)
    end
  end)
  if not started and after then
    after(false, "could not start: " .. table.concat(argv, " "))
  end
end

-- Run ARGV on ITEM, its designator appended, then call AFTER, if any.
local function act(argv, item, after)
  argv = table.clone(argv)
  table.insert(argv, Destinations.designator(item))
  runAll({ argv }, after)
end

-- Pick the selected row: the kind's own commands, carrying when CARRY, else the
-- request's action. Only a kind with its own commands carries.
local function choose(carry)
  local item, k = shown[selected], kind()
  if not item or item.inactive or (carry and not k.commands) then
    return
  end
  if k.commands then
    runAll(k.commands(item, carry))
  else
    act(request.action, item)
  end
  panel.close()
end

local press -- a chord on the selected row, defined with the keys below
local step -- applies an event to the rows kind's flow and draws, defined with the flow below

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

-- Whether rows take clicks: always, but in the rows kind only while Flow allows.
local function clicksOn()
  return not flow or (view.clicks and not searching())
end

local function rowView(item, index)
  local r = kind().row(item)
  local on = index == selected
  local open = opens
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
    onClick = not r.inactive and clicksOn() and function()
      if open ~= opens or not clicksOn() or (request and request.paged and shown[index] ~= item) then
        return -- queued before the busy render
      end
      selected = index
      if flow then
        step({ type = "key", chord = "enter", repeated = false, item = shown[index] })
      else
        press("enter")
      end
    end or nil,
  }, cells)
end

local function removeFile(path)
  if path then
    noctalia.runAsync({ "rm", "-f", path })
  end
end

-- Only remove images created by this picker, never a source's file.
local function setPreview(value)
  if previewValue and previewValue.owned then
    removeFile(previewValue.image)
  end
  previewValue = value
end

local render

-- One hop ranks a bounded range. A newer query or snapshot replaces RANKING;
-- the next queued hop works on that job, so rapid typing never queues a hop
-- for every keystroke. Only a complete result is drawn.
local function scheduleRank()
  if rankScheduled then
    return
  end
  local open = opens
  rankScheduled = noctalia.runAsync({ "true" }, function(result)
    if open ~= opens then
      return
    end
    rankScheduled = false
    local job = ranking
    if not searching() then
      return
    end
    if result.exitCode ~= 0 then
      job.done, job.problem = true, "could not continue search"
      render()
      return
    end
    local started = os.clock()
    local last = math.min(job.first + RANK_BATCH - 1, #items)
    -- Longer text and queries cost more in the native fuzzy scorer. Leave
    -- headroom for the host and for drawing in the final callback.
    repeat
      local stop = math.min(job.first + 255, last)
      Rank.add(job.result, items, query, Rows.sourceText, noctalia.fuzzyScore, MAX_ROWS, job.first, stop)
      job.first = stop + 1
    until job.first > last or os.clock() - started >= 0.010
    if job.first > #items then
      job.done = true
      render()
    else
      scheduleRank()
      if job.done then
        render()
      end
    end
  end)
  if not rankScheduled then
    ranking.done, ranking.problem = true, "could not continue search"
  end
end

local function pagedItems()
  if query == "" then
    return table.move(items, 1, math.min(#items, MAX_ROWS), 1, {}), #items
  end
  if not ranking then
    ranking = { first = 1, result = Rank.accumulator(), done = #items == 0 }
    if not ranking.done then
      scheduleRank()
    end
  end
  if ranking.done and not ranking.problem then
    return ranking.result.items, ranking.result.count
  end
  return {}, 0
end

-- Reuses the built-in capture helper for command and kind previews. The
-- source may also supply a text fallback for an unavailable capture.
local function requestPreview(target)
  captures += 1
  local ticket, open = captures, opens
  previewBusy = target ~= nil
  local function current()
    return ticket == captures and open == opens
  end
  if not target then
    return
  end
  local function finish(value)
    if not current() then
      if value and value.owned then
        removeFile(value.image)
      end
      return
    end
    previewBusy = false
    setPreview(value)
    render()
  end
  local function show(value)
    if not current() then
      return
    end
    if not value or not value.capture then
      finish(value)
      return
    end
    local path = noctalia.pluginDataDir() .. "/preview-" .. LOADED .. "-" .. ticket .. ".jpg"
    local argv = table.clone(value.capture)
    table.insert(argv, 1, noctalia.pluginDir() .. "/preview")
    table.insert(argv, path)
    if not noctalia.runAsync(argv, function(result)
      if current() and not Rows.replyProblem(result) then
        finish({ image = path, owned = true })
      else
        removeFile(path)
        finish({ image = value.image, text = value.text })
      end
    end) then
      finish({ image = value.image, text = value.text })
    end
  end
  if not noctalia.runAsync({ "sleep", SETTLE_S }, function()
    if not current() then
      return
    end
    if flow then
      local argv = table.clone(request.preview)
      table.insert(argv, target)
      if not noctalia.runAsync(argv, function(result)
        if current() then
          show(Rows.previewForm(Rows.previewReply(result, noctalia.json.decode), preferText))
        end
      end) then
        finish(nil)
      end
    else
      show({ capture = string.split(target, " ") })
    end
  end) then
    previewBusy = false
    setPreview(nil)
  end
end

-- Whether a command of the request's makes the previews.
local function commandPreview()
  return flow ~= nil and type(request.preview) == "table"
end

local function previewing()
  return request ~= nil and (commandPreview()
    or (request.preview == true and kind().preview ~= nil))
end

local function previewTarget()
  local item = shown[selected]
  if flow then
    if view.mode ~= "list" then
      item = flow.row
    end
    return item and not item.inactive and item.id or nil
  end
  return item and kind().preview(item)
end

-- The list, beside the selected item's preview when previewing.
local function body(list, height)
  if not previewing() then
    return list
  end
  local target = previewTarget()
  if target ~= previewOf then
    previewOf = target
    setPreview(nil)
    requestPreview(target)
  end
  local image = previewValue and previewValue.image
  local text = not image and previewValue and previewValue.text or nil
  local content
  if image then
    content = ui.image({ path = image, width = 800, height = height, fit = "contain" })
  elseif text then
    content = ui.scroll({ key = "preview-" .. (target or ""), flexGrow = 1, width = 800,
      padding = 12, stickToBottom = true, scrollToBottomRev = 1, align = "stretch", justify = "start" }, {
      ui.label({ text = text, fontFamily = "monospace", fontSize = 13,
        width = 776, maxWidth = 776, textAlign = "start" }),
    })
  else
    content = ui.label({ text = target and (previewBusy and "…" or "No preview") or "", color = "on_surface_variant" })
  end
  return ui.row({ gap = 12, height = flow and height, flexGrow = 1, align = "stretch" }, {
    ui.column({ width = LIST_PX, align = "stretch" }, { list }),
    ui.column({ flexGrow = 1, height = flow and height, align = text and "stretch" or "center",
      justify = text and "start" or "center", clip = text ~= nil,
      radius = 8, fill = "surface_container" }, { content }),
  })
end

-- The keys that act now, for the line under the list.
local function hintLine()
  if renaming then
    return "Enter rename · Esc close"
  end
  local hint = flow and view.hint or (kind() and kind().hint) or ""
  if commandPreview() then
    hint ..= " · Ctrl+T text" .. (preferText and " ✓" or "")
  end
  return hint
end

render = function()
  local count
  if pagedList() then
    shown, count = pagedItems()
  else
    shown, count = visibleItems()
  end
  local limit = math.min(#shown, MAX_ROWS)
  if pendingId and not searching() then
    for index = 1, limit do
      if shown[index].id == pendingId then
        selected = index
        break
      end
    end
    pendingId = nil
  end
  if growList and not searching() and not (flow and view.mode == "actions") then
    listPx = math.max(listPx or 0, listHeight(shown))
    growList = nil
  end
  if not searching() then
    selected = math.clamp(selected, math.min(1, limit), limit)
    selected = Views.active(shown, selected, 1) or Views.active(shown, selected, -1) or selected
  end
  local rankProblem = pagedList() and ranking and ranking.problem
  local shownProblem = problem or rankProblem
  local rows = {}
  for index = 1, limit do
    table.insert(rows, rowView(shown[index], index))
  end
  local height = listPx
  if previewing() then
    height = flow and ROWS_PREVIEW_PX or math.max(listPx or 0, PREVIEW_MIN_PX)
  end
  panel.render(ui.column({ padding = 12, gap = 8, flexGrow = 1, align = "stretch" }, {
    ui.row({ gap = 8, align = "center" }, {
      ui.label({ text = renaming and ("Rename " .. kind().text(renaming)) or (request and str(request.prompt)) or "Pick", fontSize = 15, fontWeight = "bold" }),
      ui.label({
        text = (#servedViews() > 1 and currentView()) and (currentView().label .. "  ·  Tab") or "",
        fontSize = 11,
        color = "on_surface_variant",
      }),
      ui.label({
        text = shownProblem or (searching() and "Searching…")
          or (pagedList() and not flow.rows and flow.expect.rows and "Loading…") or (count .. " of " .. #items),
        fontSize = 11,
        color = shownProblem and "error" or "on_surface_variant",
        flexGrow = 1,
        textAlign = "end",
        maxLines = 2,
      }),
    }),
    -- A new key on each change of what the input is for, so it starts empty.
    ui.input({
      key = (renaming and "rename-" or "query-") .. inputs,
      value = seedText,
      enabled = not flow or view.input,
      placeholder = renaming and "New name" or "Search",
      focus = true,
      flexGrow = 0,
      onChange = function(text)
        if renaming then
          renameText = text
          return
        end
        if flow then
          if view.input then -- else queued before the busy render
            step({ type = "query", text = text }, function()
              if pagedList() then
                pendingId = nil
              end
              resetSelection()
            end)
          end
          return
        end
        query = text
        resetSelection()
        render()
      end,
    }),
    -- A column holds the list's height: noctalia sizes a scroll by its rows alone.
    body(ui.column({ height = height, flexGrow = 1, align = "stretch" }, {
      ui.scroll({ key = "rows", flexGrow = 1, gap = ROW_GAP_PX, align = "stretch", revealKey = rowKey(selected) }, rows),
    }), height),
    ui.label({
      text = hintLine(),
      fontSize = 11,
      color = "on_surface_variant",
    }),
  }))
end

-- The source's JSON as the kind's items.
local function loadItems(value)
  items = kind().load and kind().load(value) or value
end

-- RESULT's decoded JSON, or nil and a problem.
local function decodeReply(result)
  if result.exitCode ~= 0 then
    return nil, str(result.stderr) or ("exit " .. tostring(result.exitCode))
  end
  return noctalia.json.decode(result.stdout)
end

-- Run F in a callback of its own, each having noctalia's 25 ms CPU budget
-- (DEC-454); at once when the host cannot run it.
local function later(f)
  if not noctalia.runAsync({ "true" }, f) then
    f()
  end
end

-- Run ARGV and hand its reply (the kind's REPLY, else the decoded JSON) to TAKE,
-- unless the panel has been opened again since. A kind with a REPLY also hears
-- of a command that could not start, takes its reply in a second callback, the
-- first having decoded it, and has TAKE told the problem as well as the value
-- (nil), where the others have it shown, prefixed with ARGV, and draw.
local function fetch(argv, take)
  local open = opens
  local reply = kind().reply
  local function onResult(result)
    if open ~= opens then
      return
    end
    local value, err = (reply or decodeReply)(result)
    if reply then
      later(function()
        if open == opens then
          take(value, err)
        end
      end)
      return
    end
    if value == nil then
      problem = table.concat({ table.concat(argv, " "), tostring(err) }, ": ")
    else
      take(value)
    end
    render()
  end
  if not noctalia.runAsync(argv, onResult) and reply then
    onResult({ started = false, argv = argv })
  end
end

-- The rows kind: Flow's state moves by events, and each effect it asks for runs
-- here. APPLY is an event and its effects; STEP also draws.
local function sync()
  local oldView = view
  view = Flow.view(flow)
  if view.items ~= items or view.query ~= query or view.mode == "closed"
    or (oldView and (oldView.mode == "actions") ~= (view.mode == "actions")) then
    ranking = nil
  end
  items, query, problem = view.items, view.query, view.problem
end

local runEffect

local function runEffects(effects)
  for _, effect in effects do
    runEffect(effect)
  end
end

local function apply(event)
  local effects
  flow, effects = Flow.step(flow, event)
  sync()
  runEffects(effects)
end

-- PREP, if any, runs between the two: the query changing resets the selection.
step = function(event, prep)
  apply(event)
  if prep then
    prep()
  end
  render()
end

-- A reply to a fetch: Flow takes it for its ticket. Then, when it replaced the
-- list the user is on with a different one, the selection stays on its row by
-- id (else its place), and the list may grow, never shrink. In the action list
-- the rows are only stored; its return selects the saved id. The same rows with
-- the same problem change nothing drawn.
local function onReply(effect, value, err)
  local before, held, shownProblem = flow.rows, shown[selected], problem
  apply({ type = "reply", slot = effect.slot, ticket = effect.ticket, items = value, problem = err })
  if effect.slot == "rows" and flow.rows ~= before then
    if request.paged then
      if view.mode ~= "actions" and held then
        pendingId = held.id
      end
    elseif not Rows.same(before, flow.rows) then
      pendingId = view.mode ~= "actions" and held and held.id or nil
    elseif problem == shownProblem then
      return
    end
    growList = true
  end
  render()
end

local function startPaged()
  if pagedRunning or not pagedPending then
    return
  end
  local load = pagedPending
  pagedPending = nil
  pagedRunning = true
  Pages.fetch(noctalia, Rows, load.argv, load.before, load.awaited, load.take, function()
    pagedRunning = false
    startPaged()
  end)
end

runEffect = function(effect)
  local what = effect.type
  if what == "fetch" then
    local function take(value, err)
      onReply(effect, value, err)
    end
    if request.querySource and effect.slot == "rows" and query ~= "" then
      local open = opens
      local function search()
        if open == opens and flow and flow.expect.rows == effect.ticket then
          fetch(effect.argv, take)
        end
      end
      if not noctalia.runAsync({ "sleep", SETTLE_S }, search) then
        search()
      end
    elseif request.paged and effect.slot == "rows" then
      local open = opens
      pagedPending = {
        argv = effect.argv, before = flow.rows, take = take,
        awaited = function()
          return open == opens and flow and flow.expect.rows == effect.ticket
        end,
      }
      startPaged()
    else
      fetch(effect.argv, take)
    end
  elseif what == "run" and effect.ticket then
    local open = opens
    runAll({ effect.argv }, function(ok, why, shown)
      if open == opens then
        step({ type = "done", slot = effect.slot, ticket = effect.ticket, ok = ok, problem = not shown and why or nil })
      end
    end)
  elseif what == "run" then
    runAll({ effect.argv })
  elseif what == "close" then
    panel.close()
  elseif what == "notify" then
    noctalia.notify("orrery", effect.text)
  elseif what == "seed" then
    inputs += 1
    seedText = effect.text
  elseif what == "select" then
    pendingId = effect.id
  end
end

local moves = { up = -1, down = 1, ["ctrl+p"] = -1, ["ctrl+n"] = 1 }

-- Fetch the kind's lookup and the source again, keeping the selection on its
-- row, or moving it to the item PENDINGID names.
local function refetch()
  local lookup = kind().lookup
  if lookup then
    fetch(lookup.argv, lookup.take)
  end
  fetch(request.source, function(value)
    loadItems(value)
  end)
end

-- Delete: run the request's DELETE on the selected item, then fetch the
-- source again. The panel stays open, and the selection stays on its row.
local function deleteSelected()
  local item = shown[selected]
  if not (item and request.delete) then
    return
  end
  act(request.delete, item, refetch)
end

-- Ctrl+R: ask for a new name for the selected context, in place of the query.
local function startRename()
  local item = shown[selected]
  if not (kind().rename and item and Destinations.renamable(item)) then
    return
  end
  renaming, renameText = item, ""
  inputs += 1
  render()
end

-- Enter while renaming: rename the context, then show the list again, the query
-- cleared, on the context renamed. A blank name renames nothing.
local function finishRename()
  local item, command = renaming, Destinations.renameCommand(renaming, renameText)
  renaming, renameText, query = nil, nil, ""
  inputs += 1
  render()
  if command then
    pendingId = item.id
    runAll({ command }, refetch)
  end
end

-- What a chord does when the kind's handler does not act.
local defaults = {
  enter = function()
    choose(false)
  end,
  ["shift+enter"] = function()
    choose(true)
  end,
  ["ctrl+r"] = startRename,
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

local function moveSelection(chord)
  selected = Views.active(shown, selected + moves[chord], moves[chord]) or selected
  render()
end

-- Show the selected row's preview in its other form. The one on screen stays
-- until the new one arrives, as on a refresh.
local function togglePreviewText()
  preferText = not preferText
  requestPreview(previewOf)
  render()
end

function onKey(chord, pressed, repeated)
  if not pressed then
    return
  end
  repeated = repeated == true or repeated == "true"
  if chord == "ctrl+t" then
    if commandPreview() and not repeated then
      togglePreviewText()
    end
  elseif flow then
    if not moves[chord] then
      step({ type = "key", chord = chord, repeated = repeated, item = shown[selected] })
    elseif view.input and not searching() then
      moveSelection(chord)
    end
  elseif renaming then
    if chord == "enter" then
      finishRename()
    end
  elseif moves[chord] then
    moveSelection(chord)
  else
    press(chord)
  end
end

function update()
  if flow then
    apply({ type = "tick" })
    if view.mode == "list" and previewing() and previewOf and not previewBusy then
      requestPreview(previewOf)
    end
  end
end

local function closeFlow()
  if flow then
    apply({ type = "close" })
  end
end

function onClose()
  opens += 1
  captures += 1
  previewOf, previewBusy = nil, false
  setPreview(nil)
  closeFlow()
end

function onOpen(context)
  opens += 1
  closeFlow() -- noctalia opens an open panel again with no onClose
  ranking, rankScheduled = nil, false
  pagedPending = nil
  flow, view, seedText, growList = nil, nil, "", nil
  loadViewNames()
  items, shown, query, selected, problem = {}, {}, "", 1, nil
  windowsById, collapsed, listPx = {}, {}, nil
  ctx.names, ctx.current = {}, nil
  treeContext = nil
  pads, renaming, renameText, pendingId = {}, nil, nil, nil
  inputs += 1
  previewOf, previewBusy = nil, false
  setPreview(nil)
  local decoded, err = noctalia.json.decode(context or "")
  request, problem = Request.merge(decoded, DEFAULTS, FLAG_CHORDS)
  local refresh = request and request.kind == "rows" and request.refresh or nil
  panel.setWantsSecondTicks(refresh ~= nil)
  if not request then
    problem = err and ("bad request: " .. tostring(err)) or problem
    render()
    return
  end
  if request.kind == "rows" then
    local effects
    flow, effects = Flow.open(request)
    sync()
    if refresh then
      noctalia.setUpdateInterval(refresh * 1000)
    end
    runEffects(effects)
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
