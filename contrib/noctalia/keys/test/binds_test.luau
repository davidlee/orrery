local check = require("../../check")
local binds = require("../lib/binds")

local function item(keys, command, over)
  local it = {keys = keys, command = command, arguments = {}}
  for k, v in (over or {}) do
    it[k] = v
  end
  return it
end

-- The rows of ITEMS' one group.
local function grouped(items)
  local groups = binds.groups(items)
  check.eq(#groups, 1, "one group")
  return groups[1].rows
end

check.test("keys-are-written-as-signs", function()
  check.eq(binds.labels({"Super+Left"}), {"Super+←"}, "an arrow")
  check.eq(binds.labels({"Next"}), {"PgDn"}, "no modifier")
  check.eq(binds.labels({"Super+Ctrl+WheelUp"}), {"Super+Ctrl+Wheel↑"}, "the wheel")
  check.eq(binds.labels({"XF86AudioMute"}), {"AudioMute"}, "a media key")
  check.eq(binds.labels({"Super+F1"}), {"Super+F1"}, "a key with no sign")
end)

check.test("keys-with-the-same-modifiers-share-a-label", function()
  check.eq(binds.labels({"Left", "Super+Left", "Right", "Super+Right"}), {"← →", "Super+← →"})
end)

check.test("a-run-of-digits-is-written-as-its-ends", function()
  check.eq(binds.labels({"Super+1", "Super+2", "Super+3"}), {"Super+1–3"}, "a run")
  check.eq(binds.labels({"1", "2"}), {"1 2"}, "two are no run")
  check.eq(binds.labels({"1", "2", "4"}), {"1 2 4"}, "a gap")
  check.eq(binds.labels({"1", "2", "x"}), {"1 2 x"}, "a letter")
end)

check.test("a-row-has-its-keys-its-call-and-the-first-sentence-of-its-doc", function()
  local rows = binds.rows({
    item({"m"}, "mirror", {doc = "Reverse the\nchildren. Or swap the columns."}),
    item({"x"}, "spawn", {arguments = {"foot", "-e"}, doc = "Run it."}),
  })
  check.eq(rows, {
    {keys = {"m"}, command = "mirror", summary = "Reverse the children."},
    {keys = {"x"}, command = "spawn foot -e", summary = "Run it."},
  })
end)

check.test("rows-that-call-the-same-command-have-no-summary", function()
  local rows = binds.rows({
    item({"h"}, "group-span", {arguments = {"share-h"}, doc = "Group the run."}),
    item({"v"}, "group-span", {arguments = {"share-v"}, doc = "Group the run."}),
  })
  check.eq({rows[1].summary, rows[2].summary}, {"", ""})
end)

check.test("a-bind-to-a-function-has-a-name-and-no-summary", function()
  check.eq(binds.rows({{keys = {"x"}}}), {{keys = {"x"}, command = "λ", summary = ""}})
end)

check.test("binds-that-differ-in-a-side-share-a-row", function()
  check.eq(grouped({item({"Super+Left"}, "focus-left"), item({"Super+Right"}, "focus-right")}),
    {{command = "focus", keys = {"Super+← →"}}}, "a side in the name")
  check.eq(grouped({
    item({"Super+Up"}, "split", {arguments = {"top"}}),
    item({"Super+Down"}, "split", {arguments = {"bottom"}}),
  }), {{command = "split", keys = {"Super+↑ ↓"}}}, "a side as the argument")
end)

check.test("binds-that-differ-in-a-number-share-a-row", function()
  check.eq(grouped({
    item({"Super+1"}, "switch-context", {arguments = {"1"}}),
    item({"Super+2"}, "switch-context", {arguments = {"2"}}),
    item({"Super+3"}, "switch-context", {arguments = {"3"}}),
  }), {{command = "switch-context N", keys = {"Super+1–3"}}})
end)

check.test("binds-that-differ-in-another-argument-keep-a-row-each", function()
  check.eq(grouped({
    item({"Super+F1"}, "toggle-show-tier", {arguments = {"floats"}}),
    item({"Super+F2"}, "toggle-show-tier", {arguments = {"pad"}}),
  }), {
    {command = "toggle-show-tier floats", keys = {"Super+F1"}},
    {command = "toggle-show-tier pad", keys = {"Super+F2"}},
  })
end)

check.test("a-family-of-one-goes-by-its-own-name", function()
  check.eq(grouped({item({"x"}, "focus-left")})[1].command, "focus-left")
end)

check.test("groups-come-in-order-of-first-use-and-no-heading-is-other", function()
  local groups = binds.groups({
    item({"a"}, "promote", {heading = "Layout"}),
    item({"b"}, "spawn"),
    item({"c"}, "demote", {heading = "Layout"}),
  })
  check.eq(groups, {
    {heading = "Layout", rows = {{command = "promote", keys = {"a"}}, {command = "demote", keys = {"c"}}}},
    {heading = "Other", rows = {{command = "spawn", keys = {"b"}}}},
  })
end)

check.test("a-family-does-not-cross-headings", function()
  local groups = binds.groups({
    item({"a"}, "focus-left", {heading = "Focus"}),
    item({"b"}, "focus-right", {heading = "Wheel"}),
  })
  check.eq({groups[1].rows[1].command, groups[2].rows[1].command}, {"focus-left", "focus-right"})
end)

check.done("binds_test")
