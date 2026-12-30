local check = require("../../check")
local tree = require("../lib/tree")
local rows = require("../lib/rows")

local function score(q, t)
  local i = string.find(string.lower(t), string.lower(q), 1, true)
  return i
end

local function items()
  return {
    {depth = 0, kind = "context", id = "c1", text = "", focused = false, minimised = false},
    {depth = 0, kind = "container", id = "k1", text = "run-h", rule = "run-h",
      params = {widths = {0.25, 0.5}}, focused = false, minimised = false},
    {depth = 1, kind = "window", id = "w3", text = "foot ~", app_id = "foot", title = "~",
      weight = 2.0, focused = true, minimised = false},
    {depth = 1, kind = "container", id = "k2", text = "tabbed", rule = "tabbed",
      params = nil, weight = 1.0, focused = false, minimised = true},
    {depth = 2, kind = "window", id = "w4", text = "emacs notes", app_id = "emacs",
      title = "notes", weight = 1.0, focused = false, minimised = false},
  }
end

local function ids(list)
  local out = {}
  for i, item in list do
    out[i] = item.id
  end
  return out
end

local ctx = {
  names = {c1 = "web"},
  current = "c1",
  hidden = tree.hiddenByMinimised,
}

check.test("link-drops-context-line-and-sets-parents", function()
  local linked = tree.link(items())
  check.eq(ids(linked), {"k1", "w3", "k2", "w4"}, "ids in order")
  check.eq(linked[1].parent, nil, "root parent")
  check.eq(linked[2].parent, linked[1], "w3 parent k1")
  check.eq(linked[3].parent, linked[1], "k2 parent k1")
  check.eq(linked[4].parent, linked[3], "w4 parent k2")
end)

check.test("hidden-by-minimised-sees-an-ancestor", function()
  local linked = tree.link(items())
  check.eq(tree.hiddenByMinimised(linked[4]), true, "w4 inside minimised k2")
  check.eq(tree.hiddenByMinimised(linked[3]), true, "k2 itself minimised")
  check.eq(tree.hiddenByMinimised(linked[2]), false, "w3 not hidden")
  check.eq(tree.hiddenByMinimised(linked[1]), false, "k1 not hidden")
end)

check.test("a-minimised-container-mutes-its-window-but-only-the-container-carries-the-minimised-badge", function()
  local linked = tree.link(items())
  local k2 = rows.treeRow(linked[3], ctx)
  local w3 = rows.treeRow(linked[2], ctx)
  local w4 = rows.treeRow(linked[4], ctx)

  check.eq(k2.muted, true, "container muted")
  check.eq(k2.badge, "minimised", "container badge")
  check.eq(k2.badgeColor, "secondary", "container badgeColor")

  check.eq(w4.muted, true, "window inside minimised container muted")
  check.eq(w4.badge, "", "window carries no minimised badge")
  check.eq(w4.badgeColor, nil, "window has no badgeColor")

  check.eq(w3.muted, false, "window outside minimised container not muted")
end)

check.test("folded-hides-descendants-not-itself", function()
  local linked = tree.link(items())
  check.eq(tree.folded(linked[3], {k2 = true}), false, "k2 not folded by own collapse")
  check.eq(tree.folded(linked[4], {k2 = true}), true, "w4 under collapsed k2")
  check.eq(tree.folded(linked[2], {k2 = true}), false, "w3 under k1")
  check.eq(tree.folded(linked[4], {k2 = false}), false, "false value does not collapse")
  check.eq(tree.folded(linked[2], {k1 = true}), true, "w3 under collapsed k1")
  check.eq(tree.folded(linked[1], {k1 = true}), false, "k1 itself under collapsed k1")
end)

check.test("visible-rows-with-empty-query-hides-what-folded-hides", function()
  local linked = tree.link(items())
  check.eq(ids(tree.visibleRows(linked, "", {}, score)), {"k1", "w3", "k2", "w4"}, "nothing collapsed")
  check.eq(ids(tree.visibleRows(linked, "", {k2 = true}, score)), {"k1", "w3", "k2"}, "k2 collapsed")
  check.eq(ids(tree.visibleRows(linked, "", {k1 = true}, score)), {"k1"}, "k1 collapsed")
end)

check.test("visible-rows-with-a-query-shows-every-match-with-its-ancestors-whatever-is-collapsed", function()
  local linked = tree.link(items())
  local expected = {"k1", "k2", "w4"}
  check.eq(ids(tree.visibleRows(linked, "notes", {}, score)), expected, "not collapsed")
  check.eq(ids(tree.visibleRows(linked, "notes", {k2 = true}, score)), expected, "k2 collapsed")
  check.eq(ids(tree.visibleRows(linked, "notes", {k1 = true, k2 = true}, score)), expected, "k1 and k2 collapsed")
end)

check.test("a-query-matches-a-window-by-title-and-by-app-id-and-a-container-by-rule", function()
  local linked = tree.link(items())
  check.eq(ids(tree.visibleRows(linked, "notes", {}, score)), {"k1", "k2", "w4"}, "window by title")
  check.eq(ids(tree.visibleRows(linked, "emacs", {}, score)), {"k1", "k2", "w4"}, "window by app id")
  check.eq(ids(tree.visibleRows(linked, "tab", {}, score)), {"k1", "k2"}, "container by rule")
end)

check.test("first-with-no-query-is-the-focused-window", function()
  local linked = tree.link(items())
  check.eq(tree.first(tree.visibleRows(linked, "", {}, score), ""), 2, "focused window w3")

  local list = items()
  list[3].focused = false
  local unfocused = tree.link(list)
  check.eq(tree.first(tree.visibleRows(unfocused, "", {}, score), ""), nil, "no focused window")
end)

check.test("first-with-a-query-is-the-first-matching-window", function()
  local linked = tree.link(items())
  local function firstFor(query)
    return tree.first(tree.visibleRows(linked, query, {}, score), query)
  end
  check.eq(firstFor("notes"), 3, "only w4 matches")
  check.eq(firstFor("o"), 2, "w3 and w4 match, first is w3")
  check.eq(firstFor("tab"), nil, "only a container matches")
end)

-- A host whose tree shows the context "flakes" beside a window.
local function embedding()
  return tree.link({
    {depth = 0, kind = "context", id = "c1", text = ""},
    {depth = 0, kind = "container", id = "k1", text = "share-h", rule = "share-h"},
    {depth = 1, kind = "window", id = "w3", text = "foot ~", app_id = "foot", title = "~"},
    {depth = 1, kind = "embed", id = "c2", text = "embed", name = "flakes"},
    {depth = 2, kind = "window", id = "w4", text = "emacs notes", app_id = "emacs", title = "notes"},
  })
end

check.test("a-container-and-an-embed-hold-rows-and-a-window-does-not", function()
  local linked = embedding()
  check.eq(tree.holdsRows(linked[1]), true, "container")
  check.eq(tree.holdsRows(linked[2]), false, "window")
  check.eq(tree.holdsRows(linked[3]), true, "embed")
end)

check.test("an-embed-folds-and-a-query-matches-its-name", function()
  local linked = embedding()
  check.eq(ids(tree.visibleRows(linked, "", {c2 = true}, score)), {"k1", "w3", "c2"}, "folded")
  check.eq(ids(tree.visibleRows(linked, "flakes", {}, score)), {"k1", "c2"}, "by its name")
  check.eq(ids(tree.visibleRows(linked, "notes", {c2 = true}, score)), {"k1", "c2", "w4"}, "a window in it")
end)

check.done("tree_test")
