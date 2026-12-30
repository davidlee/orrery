local check = require("../../check")
local rows = require("../lib/rows")

local function win(over)
  local w = {
    id = "w1", app_id = "foot", title = "~", identifier = "ft-1",
    width = 800, height = 600, focused = false,
    contexts = {"c1", "c2"}, minimised = {"c2"}, attributes = {},
  }
  for k, v in (over or {}) do
    w[k] = v
  end
  return w
end

local function treeWindow(over)
  local it = {
    depth = 1, kind = "window", id = "w3", text = "foot ~", app_id = "foot",
    title = "~", weight = 2.0, focused = false, minimised = false,
  }
  for k, v in (over or {}) do
    it[k] = v
  end
  return it
end

local function treeContainer(over)
  local it = {
    depth = 0, kind = "container", id = "k1", text = "run-h", rule = "run-h",
    params = {widths = {0.25, 0.5}}, focused = false, minimised = false,
  }
  for k, v in (over or {}) do
    it[k] = v
  end
  return it
end

local ctx = {
  names = {c1 = "web", c2 = "work"},
  current = "c1",
  icon = function(appId) return "/icons/" .. appId .. ".svg" end,
  hidden = function() return false end,
}

check.test("window-row-fields-from-window", function()
  local r = rows.windowRow(win(), ctx)
  check.eq(r.icon, "/icons/foot.svg", "icon")
  check.eq(r.glyph, "app-window", "glyph")
  check.eq(r.title, "~", "title")
  check.eq(r.subtitle, "foot", "subtitle")
end)

check.test("window-row-without-icon-lookup-has-no-icon", function()
  local noIconCtx = {names = ctx.names, current = "c1", hidden = ctx.hidden}
  local r = rows.windowRow(win(), noIconCtx)
  check.eq(r.icon, nil, "icon")
end)

check.test("window-title-falls-back-to-app-id-and-id", function()
  local w = win()
  w.title = nil
  check.eq(rows.windowRow(w, ctx).title, "foot", "title absent")
  w.title = ""
  check.eq(rows.windowRow(w, ctx).title, "foot", "title empty")
  w.title = nil
  w.app_id = nil
  check.eq(rows.windowRow(w, ctx).title, "w1", "title and app_id absent")
  check.eq(rows.windowRow(w, ctx).subtitle, "", "subtitle absent app_id")
end)

check.test("window-row-badge-from-context-names-and-focused-mark", function()
  local r = rows.windowRow(win({focused = true}), ctx)
  check.eq(r.badge, "web · work  ●", "badge")
  check.eq(r.muted, false, "muted")
  check.eq(r.badgeColor, nil, "badgeColor")
end)

check.test("window-row-badge-uses-context-id-when-name-is-missing", function()
  local r = rows.windowRow(win({contexts = {"c1", "cx"}, focused = false}), ctx)
  check.eq(r.badge, "web · cx", "badge")
end)

check.test("a-window-no-context-holds-is-orphan", function()
  local r = rows.windowRow(win({contexts = {}}), ctx)
  check.eq(r.muted, true, "muted")
  check.eq(r.badge, "orphan", "badge")
  check.eq(r.badgeColor, "tertiary", "badgeColor")
end)

check.test("a-window-with-absent-contexts-is-orphan", function()
  local w = win()
  w.contexts = nil
  local r = rows.windowRow(w, ctx)
  check.eq(r.muted, true, "muted")
  check.eq(r.badge, "orphan", "badge")
  check.eq(r.badgeColor, "tertiary", "badgeColor")
end)

check.test("a-window-minimised-in-the-current-context-is-minimised", function()
  local r = rows.windowRow(win({minimised = {"c1"}}), ctx)
  check.eq(r.muted, true, "muted")
  check.eq(r.badge, "web · work  minimised", "badge")
  check.eq(r.badgeColor, "secondary", "badgeColor")
end)

check.test("a-window-minimised-only-elsewhere-is-neither", function()
  local r = rows.windowRow(win({minimised = {"c2"}}), ctx)
  check.eq(r.muted, false, "muted")
  check.eq(r.badge, "web · work", "badge")
  check.eq(r.badgeColor, nil, "badgeColor")
end)

check.test("orphan-and-minimised-rows-set-muted-badge-and-badgecolor-the-same-way", function()
  local o = rows.windowRow(win({contexts = {}, focused = true}), ctx)
  check.eq(o.muted, true, "orphan muted")
  check.eq(o.badge, "  ●  orphan", "orphan badge")
  check.eq(o.badgeColor, "tertiary", "orphan badgeColor")

  local m = rows.windowRow(win({minimised = {"c1"}, focused = true}), ctx)
  check.eq(m.muted, true, "minimised muted")
  check.eq(m.badge, "web · work  ●  minimised", "minimised badge")
  check.eq(m.badgeColor, "secondary", "minimised badgeColor")
end)

check.test("orphan-is-true-for-empty-or-absent-contexts", function()
  check.eq(rows.orphan(win({contexts = {}})), true, "empty contexts")
  local w = win()
  w.contexts = nil
  check.eq(rows.orphan(w), true, "absent contexts")
  check.eq(rows.orphan(win()), false, "has contexts")
end)

check.test("minimised-here-is-true-only-for-the-current-context", function()
  check.eq(rows.minimisedHere(win({minimised = {"c1"}}), ctx), true, "current")
  check.eq(rows.minimisedHere(win({minimised = {"c2"}}), ctx), false, "elsewhere")
  local w = win()
  w.minimised = nil
  check.eq(rows.minimisedHere(w, ctx), false, "absent minimised")
end)

check.test("size-formats-numbers", function()
  check.eq(rows.size(2), "2", "2")
  check.eq(rows.size(0.5), "0.5", "0.5")
  check.eq(rows.size(1 / 3), "0.33", "1/3")
  check.eq(rows.size(0.25), "0.25", "0.25")
  check.eq(rows.size(2.0), "2", "2.0")
  check.eq(rows.size(1.5), "1.5", "1.5")
end)

check.test("params-join-key-value-pairs-with-a-comma", function()
  check.eq(rows.params({ratio = 0.5, widths = {}}), "ratio 0.5, widths none", "two keys")
  check.eq(
    rows.params({widths = {0.25, 0.5}, rule = "tabbed", flag = true}),
    "flag true, rule tabbed, widths 0.25 0.5",
    "typed values sorted by key"
  )
end)

check.test("params-of-empty-table-is-empty-string", function()
  check.eq(rows.params({}), "")
end)

check.test("params-of-non-table-is-nil", function()
  check.eq(rows.params(nil), nil, "nil")
  check.eq(rows.params("null"), nil, "sentinel")
end)

check.test("container-row-title-is-rule-and-subtitle-is-params", function()
  local r = rows.treeRow(treeContainer(), ctx)
  check.eq(r.glyph, "layout-columns", "glyph")
  check.eq(r.title, "run-h", "title")
  check.eq(r.subtitle, "widths 0.25 0.5", "subtitle")
  check.eq(r.depth, 0, "depth")
end)

check.test("container-row-with-empty-widths-param", function()
  local r = rows.treeRow(treeContainer({params = {widths = {}}}), ctx)
  check.eq(r.subtitle, "widths none", "subtitle")
end)

check.test("container-row-with-null-params-has-nil-subtitle", function()
  local it = treeContainer()
  it.params = nil
  local r = rows.treeRow(it, ctx)
  check.eq(r.subtitle, nil, "subtitle")
end)

check.test("tree-window-row-fields", function()
  local r = rows.treeRow(treeWindow(), ctx)
  check.eq(r.icon, "/icons/foot.svg", "icon")
  check.eq(r.glyph, "app-window", "glyph")
  check.eq(r.title, "~", "title")
  check.eq(r.subtitle, "foot", "subtitle")
  check.eq(r.depth, 1, "depth")
end)

check.test("tree-embed-row-is-titled-with-the-name-of-its-context", function()
  local function embed(name)
    return rows.treeRow({depth = 1, kind = "embed", id = "c2", name = name, weight = 1.24}, ctx)
  end
  local r = embed("flakes")
  check.eq(r.glyph, "picture-in-picture", "glyph")
  check.eq(r.title, "flakes", "title")
  check.eq(r.subtitle, "embed", "subtitle")
  check.eq(r.depth, 1, "depth")
  check.eq(r.badge, "×1.24", "badge")
  check.eq(embed(nil).title, "c2", "a context with no name")
end)

check.test("tree-rows-have-no-caret", function()
  check.eq(rows.treeRow(treeContainer(), ctx).caret, nil, "container caret")
  check.eq(rows.treeRow(treeWindow(), ctx).caret, nil, "window caret")
end)

check.test("tree-window-title-falls-back-to-app-id-and-id", function()
  local it = treeWindow({title = "notes"})
  check.eq(rows.treeRow(it, ctx).title, "notes", "title present")
  it.title = nil
  check.eq(rows.treeRow(it, ctx).title, "foot", "title absent")
  it.title = ""
  check.eq(rows.treeRow(it, ctx).title, "foot", "title empty")
  it.title = nil
  it.app_id = nil
  check.eq(rows.treeRow(it, ctx).title, "w3", "title and app_id absent")
end)

check.test("tree-window-badge-is-size-of-weight", function()
  check.eq(rows.treeRow(treeWindow({weight = 2.0}), ctx).badge, "×2", "weight 2")
  check.eq(rows.treeRow(treeWindow({weight = 1 / 3}), ctx).badge, "×0.33", "weight 1/3")
  check.eq(rows.treeRow(treeWindow({weight = 1.0}), ctx).badge, "", "weight 1")
  check.eq(rows.treeRow(treeContainer(), ctx).badge, "", "root weight absent")
end)

check.test("tree-window-badge-focused", function()
  check.eq(rows.treeRow(treeWindow({weight = 2.0, focused = true}), ctx).badge, "×2  ●", "weight 2 focused")
  check.eq(rows.treeRow(treeWindow({weight = 1.0, focused = true}), ctx).badge, "  ●", "weight 1 focused")
end)

check.test("context-row", function()
  local c = {id = "c1", position = 1, recency = 2, name = "web", current = false, windows = {"w1"}}
  local r = rows.contextRow(c)
  check.eq(r.glyph, "layout-grid", "glyph")
  check.eq(r.title, "web", "title")
  check.eq(r.subtitle, "1 windows", "subtitle")
  check.eq(r.badge, "1", "badge")
  check.eq(r.muted ~= true, true, "never muted")
  check.eq(r.badgeColor, nil, "badgeColor")
end)

check.test("context-row-without-name-and-current", function()
  local c = {id = "c2", position = 2, recency = 1, name = nil, current = true, windows = {}}
  local r = rows.contextRow(c)
  check.eq(r.title, "context 2", "title")
  check.eq(r.subtitle, "0 windows", "subtitle")
  check.eq(r.badge, "2  ●", "badge")
  check.eq(r.muted ~= true, true, "never muted")
  check.eq(r.badgeColor, nil, "badgeColor")
end)

check.test("only-a-named-context-other-than-the-current-one-can-be-embedded", function()
  check.eq(rows.embeddable({name = "web", current = false}), true, "named")
  check.eq(rows.embeddable({name = "web", current = true}), false, "the current one")
  check.eq(rows.embeddable({current = false}), false, "unnamed")
end)

check.test("a-context-the-current-one-embeds-is-inactive", function()
  local items = rows.embedChoices({
    {id = "c1", name = "web", current = false, embeds = {"c3"}},
    {id = "c2", name = "here", current = true, embeds = {"c1"}},
    {id = "c3", name = "mail", current = false, embeds = {}},
  })
  check.eq(items[1].inactive, true, "embedded here")
  check.eq(items[3].inactive, false, "embedded elsewhere")
end)

check.test("with-no-embeds-field-every-context-is-active", function()
  local items = rows.embedChoices({{id = "c1", name = "web"}, {id = "c2", current = true}})
  check.eq(items[1].inactive, false, "an older orrery")
end)

check.test("an-inactive-context-row-is-greyed-and-says-why", function()
  local r = rows.embedRow({id = "c1", position = 1, name = "web", windows = {}, inactive = true})
  check.eq(r.muted, true, "muted")
  check.eq(r.inactive, true, "inactive")
  check.eq(r.tag, "embedded", "the tag stands apart from the badge")
  check.eq(r.badge, "1", "badge")
  local active = rows.embedRow({id = "c1", position = 1, name = "web", windows = {}, inactive = false})
  check.eq(active.tag, nil, "an active one has no tag")
  check.eq(active.muted ~= true, true, "and is not muted")
end)

check.test("pad-row-says-pad-its-windows-and-whether-shown", function()
  local r = rows.padRow({ name = "notes", id = "p2", shown = true, windows = { "w1" } })
  check.eq(r.title, "notes", "title")
  check.eq(r.subtitle, "pad · 1 windows", "subtitle")
  check.eq(r.badge, "shown", "badge")
  local unmade = rows.padRow({ name = "term", shown = false, windows = {} })
  check.eq(unmade.subtitle, "pad · not made yet", "a defined pad not made")
  check.eq(unmade.badge, "", "not shown")
end)

check.test("create-row-names-what-it-makes", function()
  check.eq(rows.createRow({ create = "context", name = "x" }).title, "New context ‘x’", "context")
  check.eq(rows.createRow({ create = "pad", name = "x" }).title, "New pad ‘x’", "pad")
end)

check.test("destination-row-picks-the-row-for-the-item", function()
  check.eq(rows.destinationRow({ create = "pad", name = "x" }).title, "New pad ‘x’", "a new row")
  check.eq(rows.destinationRow({ pad = true, name = "n", windows = {} }).title, "n", "a pad")
  local current = rows.destinationRow({ id = "c1", position = 1, name = "web", current = true, inactive = true })
  check.eq(current.inactive, true, "an inactive context is greyed")
  check.eq(current.tag, "here", "and says why")
end)

-- A fake of noctalia.json.decode: the decoded value for known text, else
-- nil and an error. [] and {} both decode to an empty table, null to a hole.
local function fakeDecode(known)
  return function(text)
    local v = known[text]
    if v == nil then
      return nil, "parse error"
    end
    return v
  end
end

local function sourceOf(text, value)
  return rows.sourceItems(text, fakeDecode({ [text] = value }))
end

check.test("source-rows-text-not-a-list-is-a-problem", function()
  for _, text in {"{}", "null", "\"\"", "\"x\"", "  {\"id\":\"a\"}", ""} do
    local items, problem = sourceOf(text, {})
    check.eq(items, nil, "no items for " .. text)
    check.eq(type(problem), "string", "a problem for " .. text)
  end
end)

check.test("source-rows-undecodable-text-carries-the-decode-error", function()
  local items, problem = rows.sourceItems("[oops", fakeDecode({}))
  check.eq(items, nil, "no items")
  check.eq(string.find(problem, "parse error", 1, true) ~= nil, true, "the decode error")
end)

check.test("source-rows-empty-list-is-empty", function()
  check.eq(sourceOf(" [] ", {}), {}, "empty")
end)

check.test("source-rows-interior-null-is-an-inactive-bad-row", function()
  local items = sourceOf("[null,{}]", { [2] = { id = "a" } })
  check.eq(#items, 2, "the row and a bad row")
  check.eq(items[1].inactive, true, "the hole is inactive")
  check.eq(items[1].tag, "bad row", "and says why")
  check.eq(items[2].id, "a", "the row is kept")
  check.eq(items[2].inactive, nil, "and active")
end)

check.test("source-rows-trailing-null-is-dropped", function()
  local items = sourceOf("[{},null]", { { id = "a" } })
  check.eq(#items, 1, "one row")
end)

check.test("source-rows-non-table-element-is-a-bad-row", function()
  local items = sourceOf("[1]", { 1 })
  check.eq(items[1].inactive, true, "inactive")
  check.eq(items[1].tag, "bad row", "tagged")
end)

check.test("source-rows-bad-ids-are-inactive-and-tagged", function()
  local items = sourceOf("[...]", { {}, { id = 7 }, { id = "" }, { id = "a\0b" }, { id = "ok" } })
  for i = 1, 4 do
    check.eq(items[i].inactive, true, "row " .. i .. " inactive")
    check.eq(items[i].tag, "bad id", "row " .. i .. " tagged")
    check.eq(items[i].id, nil, "row " .. i .. " has no id to hand on")
  end
  check.eq(items[5].inactive, nil, "a good id stays active")
end)

check.test("source-rows-duplicate-id-is-inactive-and-keeps-its-id", function()
  local items = sourceOf("[...]", { { id = "a", tag = "mine" }, { id = "a", tag = "mine" } })
  check.eq(items[1].inactive, nil, "the first is active")
  check.eq(items[1].tag, "mine", "and keeps its tag")
  check.eq(items[2].inactive, true, "the repeat is inactive")
  check.eq(items[2].tag, "duplicate id", "tagged")
  check.eq(items[2].id, "a", "and shares the id")
end)

check.test("source-rows-keep-contract-fields-only", function()
  local items = sourceOf("[...]", {
    { id = "a", title = "T", subtitle = "S", mark = "m", tag = "g", match = "x", inactive = true, extra = 1, title2 = "z" },
  })
  check.eq(items[1], { id = "a", title = "T", subtitle = "S", mark = "m", tag = "g", match = "x", inactive = true }, "item")
end)

check.test("source-rows-ignore-wrongly-typed-text-fields", function()
  local items = sourceOf("[...]", { { id = "a", title = 3, subtitle = "", tag = {} } })
  check.eq(items[1], { id = "a" }, "item")
end)

check.test("source-rows-row-defaults-title-to-id", function()
  local r = rows.sourceRow({ id = "a/b" })
  check.eq(r.title, "a/b", "title")
  check.eq(r.subtitle, nil, "one line")
  check.eq(r.badge, "", "badge")
  check.eq(r.inactive, nil, "active")
  check.eq(type(r.glyph), "string", "a default glyph")
end)

check.test("source-rows-row-shows-mark-subtitle-and-tag", function()
  local r = rows.sourceRow({ id = "a", title = "T", subtitle = "S", mark = "star", tag = "g" })
  check.eq(r.title, "T", "title")
  check.eq(r.subtitle, "S", "subtitle")
  check.eq(r.glyph, "star", "mark leads")
  check.eq(r.tag, "g", "tag")
end)

check.test("source-rows-inactive-row-is-greyed", function()
  local r = rows.sourceRow({ id = "a", inactive = true, tag = "bad id" })
  check.eq(r.inactive, true, "inactive")
  check.eq(r.muted, true, "muted")
  check.eq(r.tag, "bad id", "tag")
end)

check.test("source-rows-row-without-id-has-a-placeholder-title", function()
  check.eq(type(rows.sourceRow({ inactive = true, tag = "bad row" }).title), "string", "title")
end)

check.test("source-rows-text-prefers-match", function()
  check.eq(rows.sourceText({ id = "a", title = "T", match = "m" }), "m", "match")
end)

check.test("source-rows-text-joins-title-subtitle-and-tag", function()
  check.eq(rows.sourceText({ id = "a", title = "T", subtitle = "S", tag = "g" }), "T S g", "all")
  check.eq(rows.sourceText({ id = "a", tag = "g" }), "a g", "title defaults to id, subtitle skipped")
  check.eq(rows.sourceText({ id = "a" }), "a", "id only")
end)

-- Rows.reply: a host result as rows or a problem. stdoutTruncated and timedOut
-- results are problems even when their text decodes.
local ARGV = { "src", "--x" }
local CAP = 1048576
local goodRows = { { id = "a" }, { id = "b" } }

local function replyOf(result)
  return rows.reply(result, fakeDecode({ ["[ok]"] = goodRows, [("[" .. string.rep(" ", CAP - 1))] = goodRows }))
end

local function problemOf(result)
  local items, problem = replyOf(result)
  check.eq(items, nil, "no rows are applied")
  check.eq(type(problem), "string", "a problem")
  return problem
end

local function has(text, part)
  return string.find(text, part, 1, true) ~= nil
end

check.test("source-rows-reply-start-failure-names-the-argv", function()
  check.eq(problemOf({ started = false, argv = ARGV }), "could not start: src --x", "problem")
end)

check.test("source-rows-reply-non-zero-exit-says-stderr-or-code", function()
  check.eq(problemOf({ exitCode = 2, stdout = "[ok]", stderr = " boom \n" }), "boom", "stderr")
  check.eq(problemOf({ exitCode = 3, stdout = "[ok]", stderr = "" }), "exit 3", "code")
end)

check.test("source-rows-reply-timed-out-is-a-problem-even-when-the-text-decodes", function()
  local p = problemOf({ exitCode = 0, stdout = "[ok]", stderr = "", timedOut = true })
  check.eq(has(p, "timed out") and has(p, "4"), true, "names the timeout and byte count: " .. p)
end)

check.test("source-rows-reply-stdout-truncated-is-a-problem-even-when-the-text-decodes", function()
  local text = "[" .. string.rep(" ", CAP - 1)
  local p = problemOf({ exitCode = 0, stdout = text, stderr = "", stdoutTruncated = true })
  check.eq(has(p, "cut") and has(p, tostring(CAP)), true, "names the cut and byte count: " .. p)
end)

check.test("source-rows-reply-exactly-the-cap-untruncated-gives-rows", function()
  local text = "[" .. string.rep(" ", CAP - 1)
  check.eq(#text, CAP, "the text is the cap")
  local items = replyOf({ exitCode = 0, stdout = text, stderr = "", stdoutTruncated = false })
  check.eq(#items, 2, "its rows")
end)

check.test("source-rows-reply-good-result-gives-rows", function()
  local items = replyOf({ exitCode = 0, stdout = "[ok]", stderr = "" })
  check.eq(#items, 2, "rows")
  check.eq(items[1].id, "a", "first")
end)

check.test("source-rows-same-compares-what-an-item-shows", function()
  local function list(over)
    local a = { id = "a", title = "A", subtitle = "s", mark = "m", tag = "t", match = "x" }
    for k, v in (over or {}) do
      a[k] = v
    end
    return { a, { id = "b" } }
  end
  check.eq(rows.same(list(), list()), true, "equal lists")
  check.eq(rows.same(nil, list()), false, "no previous list")
  check.eq(rows.same(list(), { { id = "a" } }), false, "length")
  for _, field in { "id", "title", "subtitle", "mark", "tag", "match" } do
    check.eq(rows.same(list(), list({ [field] = "other" })), false, field)
  end
  check.eq(rows.same(list(), list({ inactive = true })), false, "inactive")
end)

check.done("rows_test")
