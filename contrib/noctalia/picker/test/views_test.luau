local check = require("../../check")
local views = require("../lib/views")
local rows = require("../lib/rows")

local contextViews = {
  {name = "sequence", field = "position"},
  {name = "recent", field = "recency", start = 2},
}

local windowViews = {
  {name = "orphans", keep = rows.orphan},
  {name = "minimised", keep = rows.minimisedHere},
}

local function contexts()
  return {
    {id = "c1", position = 1, recency = 2, name = "web", current = false, windows = {"w1"}},
    {id = "c2", position = 2, recency = 1, name = "work", current = true, windows = {}},
    {id = "c3", position = 3, recency = 3, name = nil, current = false, windows = {}},
  }
end

local function windows()
  return {
    {id = "w1", app_id = "foot", title = "~", identifier = "ft-1",
      width = 800, height = 600, focused = false,
      contexts = {"c1", "c2"}, minimised = {"c1"}, attributes = {}},
    {id = "w2", app_id = "emacs", title = "notes", identifier = "em-1",
      width = 800, height = 600, focused = true,
      contexts = {}, minimised = {}, attributes = {}},
    {id = "w3", app_id = "mpv", title = "film", identifier = "mp-1",
      width = 800, height = 600, focused = false,
      contexts = {"c1"}, minimised = {"c2"}, attributes = {}},
  }
end

local ctx = {
  names = {c1 = "web", c2 = "work"},
  current = "c1",
  icon = function(appId) return "/icons/" .. appId .. ".svg" end,
  hidden = function() return false end,
}

local function viewNames(list)
  local out = {}
  for i, view in list do
    out[i] = view.name
  end
  return out
end

local function itemIds(list)
  local out = {}
  for i, item in list do
    out[i] = item.id
  end
  return out
end

check.test("apply-of-recent-sorts-contexts-by-recency", function()
  local items = contexts()
  local sorted = views.apply(contextViews[2], items, ctx)
  check.eq(itemIds(sorted), {"c2", "c1", "c3"}, "sorted by recency")
  check.eq(itemIds(items), {"c1", "c2", "c3"}, "input order unchanged")
end)

check.test("a-view-whose-field-the-items-lack-is-not-served", function()
  check.eq(views.served(contextViews, windows()), {}, "windows lack position and recency")
end)

check.test("a-view-whose-field-is-not-a-number-is-not-served", function()
  local items = {{id = "c1", position = "1", recency = false}}
  check.eq(views.served(contextViews, items), {}, "string and boolean fields")
end)

check.test("served-returns-only-the-views-the-first-item-serves", function()
  local partial = {{id = "c1", position = 1}}
  check.eq(viewNames(views.served(contextViews, partial)), {"sequence"}, "position only")
  check.eq(viewNames(views.served(contextViews, contexts())), {"sequence", "recent"}, "both fields")
end)

check.test("a-view-with-no-field-is-always-served", function()
  check.eq(viewNames(views.served(windowViews, windows())), {"orphans", "minimised"}, "windows")
  check.eq(viewNames(views.served(windowViews, contexts())), {"orphans", "minimised"}, "contexts")
end)

check.test("every-view-is-served-when-there-are-no-items", function()
  local all = {contextViews[1], contextViews[2], windowViews[1], windowViews[2]}
  check.eq(viewNames(views.served(all, {})), {"sequence", "recent", "orphans", "minimised"}, "all views")
end)

check.test("apply-of-nil-view-returns-items-unchanged", function()
  local items = contexts()
  check.eq(views.apply(nil, items, ctx), items)
end)

check.test("apply-of-a-view-with-no-keep-or-field-keeps-all-items", function()
  local kept = views.apply({name = "all"}, windows(), ctx)
  check.eq(itemIds(kept), {"w1", "w2", "w3"})
end)

check.test("orphans-keeps-only-orphans", function()
  local kept = views.apply(windowViews[1], windows(), ctx)
  check.eq(itemIds(kept), {"w2"})
end)

check.test("minimised-keeps-only-windows-minimised-in-the-current-context", function()
  local kept = views.apply(windowViews[2], windows(), ctx)
  check.eq(itemIds(kept), {"w1"})
end)

check.test("stepping-passes-over-inactive-items", function()
  local items = {{inactive = true}, {}, {inactive = true}, {inactive = true}, {}}
  check.eq(views.active(items, 1, 1), 2, "down from the top")
  check.eq(views.active(items, 3, 1), 5, "down over two")
  check.eq(views.active(items, 4, -1), 2, "up over two")
  check.eq(views.active(items, 5, 1), 5, "an active one stays")
  check.eq(views.active(items, 1, -1), nil, "none above")
  check.eq(views.active(items, 6, 1), nil, "past the end")
end)

check.done("views_test")
