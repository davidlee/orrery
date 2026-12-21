local check = require("../../check")
local dest = require("../lib/destinations")

local function contexts()
  return {
    { id = "c1", position = 1, name = "web", current = true, windows = {} },
    { id = "c2", position = 2, name = "work", current = false, windows = {} },
    { id = "c3", position = 3, name = nil, current = false, windows = {} },
  }
end

local function pads()
  return {
    { name = "term", id = nil, defined = true, shown = false, windows = {} },
    { name = "notes", id = "p2", defined = false, shown = true, windows = { "w1" } },
  }
end

check.test("designator-is-the-id-or-a-new-name", function()
  check.eq(dest.designator({ id = "c2" }), "@c2", "an item with an id")
  check.eq(dest.designator({ create = "context", name = "new" }), "new", "a row that makes one")
end)

check.test("send-choices-make-the-current-context-inactive", function()
  local out = dest.sendChoices(contexts())
  check.eq(out[1].inactive, true, "current")
  check.eq(out[2].inactive, false, "another")
end)

check.test("pad-items-are-marked-pads", function()
  local out = dest.padItems(pads())
  check.eq(#out, 2, "count")
  check.eq(out[1].pad, true, "first is a pad")
  check.eq(out[2].name, "notes", "order kept")
end)

check.test("creations-offer-each-kind-for-a-name-nothing-has", function()
  local out = dest.creations("new", { "web", "term" }, { "context", "pad" })
  check.eq(#out, 2, "one row per kind")
  check.eq(out[1].create, "context", "first kind")
  check.eq(out[2].create, "pad", "second kind")
  check.eq(out[1].name, "new", "the name typed")
end)

check.test("creations-offer-nothing-for-an-empty-query-or-a-taken-name", function()
  check.eq(#dest.creations("", { "web" }, { "context" }), 0, "empty query")
  check.eq(#dest.creations("   ", { "web" }, { "context" }), 0, "blank query")
  check.eq(#dest.creations("web", { "web" }, { "context" }), 0, "taken name")
  check.eq(#dest.creations("we", { "web" }, { "context" }), 1, "a prefix is new")
end)

check.test("creations-trim-the-name", function()
  check.eq(dest.creations(" new ", {}, { "context" })[1].name, "new", "trimmed")
end)

check.test("names-are-of-contexts-and-pads-that-have-one", function()
  local names = dest.names(contexts(), pads())
  check.eq(names, { "web", "work", "term", "notes" }, "names")
end)

check.test("commands-send-or-carry-to-a-context", function()
  local c = contexts()[2]
  check.eq(dest.commands(c, false), { { "orrery", "move-to-context", "@c2" } }, "send")
  check.eq(dest.commands(c, true), { { "orrery", "carry-to-context", "@c2" } }, "carry")
  local new = { create = "context", name = "new" }
  check.eq(dest.commands(new, true), { { "orrery", "carry-to-context", "new" } }, "a new one")
end)

check.test("commands-send-or-carry-to-a-pad-by-name", function()
  local rows = {
    { "an existing pad", dest.padItems(pads())[2], "notes" },
    { "a new pad", { create = "pad", name = "scratch" }, "scratch" },
  }
  for _, row in rows do
    local label, item, name = row[1], row[2], row[3]
    check.eq(dest.commands(item, false), { { "orrery", "send-to-pad", name } }, label .. ": send")
    check.eq(dest.commands(item, true), { { "orrery", "carry-to-pad", name } }, label .. ": carry")
  end
end)

check.test("renamable-is-a-context-the-list-holds", function()
  check.eq(dest.renamable(contexts()[2]), true, "a context")
  check.eq(dest.renamable(dest.padItems(pads())[1]), false, "a pad")
  check.eq(dest.renamable({ create = "context", name = "x" }), false, "a new row")
end)

check.test("rename-command-names-the-context-by-id-trimmed", function()
  check.eq(dest.renameCommand(contexts()[2], " home "),
    { "orrery", "rename-context", "home", "@c2" }, "argv")
end)

check.test("rename-command-is-nothing-for-a-blank-name", function()
  check.eq(dest.renameCommand(contexts()[2], "  "), nil, "blank")
  check.eq(dest.renameCommand(contexts()[2], nil), nil, "none typed")
end)

check.done("destinations_test")
