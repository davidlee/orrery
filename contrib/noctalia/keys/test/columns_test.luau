local check = require("../../check")
local columns = require("../lib/columns")

local LIMIT = 10

-- A group called HEADING that takes COUNT lines, heading included.
local function group(heading, count, command)
  local rows = {}
  for i = 1, count - columns.HEADING_LINES do
    rows[i] = {command = command or "x", keys = {"k"}}
  end
  return {heading = heading, rows = rows}
end

local function names(groups)
  local out = {}
  for i, g in groups do
    out[i] = g.heading
  end
  return table.concat(out, " ")
end

-- The headings in each column, and of the wide groups.
local function arranged(groups, count, span)
  local layout = columns.arrange(groups, count, span, LIMIT)
  local out = {}
  for i, column in layout.columns do
    out[i] = names(column)
  end
  return out, names(layout.wide)
end

check.test("groups-fill-the-columns-evenly-and-in-order", function()
  check.eq(arranged({group("a", 4), group("b", 4), group("c", 8), group("d", 5), group("e", 3)}, 3, 1),
    {"a b", "c", "d e"})
end)

check.test("a-tall-group-is-not-split", function()
  check.eq(arranged({group("a", 20), group("b", 4), group("c", 4)}, 2, 1), {"a", "b c"})
end)

check.test("a-row-takes-a-line-for-each-key-label", function()
  local tall = {heading = "a", rows = {{command = "x", keys = {"k", "l", "m", "n", "o", "p"}}}}
  check.eq(arranged({tall, group("b", 4), group("c", 4)}, 2, 1), {"a", "b c"})
end)

check.test("a-heading-takes-lines-too", function()
  local groups = {group("a", 3), group("b", 3), group("c", 3), group("d", 3), group("e", 8)}
  check.eq(arranged(groups, 2, 1), {"a b c", "d e"})
end)

check.test("columns-with-no-group-are-there-and-empty", function()
  check.eq(arranged({group("a", 4)}, 3, 1), {"a", "", ""})
  check.eq(arranged({}, 2, 1), {"", ""}, "no groups")
end)

check.test("a-group-with-a-long-command-is-wide", function()
  local _, wide = arranged({group("a", 4, "0123456789"), group("b", 4, "0123456789a")}, 2, 1)
  check.eq(wide, "b", "longer than the limit")
  _, wide = arranged({group("a", 4, "λλλλλλλλλλ")}, 2, 1)
  check.eq(wide, "", "counted in characters, not bytes")
end)

check.test("the-columns-above-the-wide-groups-are-shorter", function()
  local got, wide = arranged({
    group("a", 4), group("b", 4), group("c", 4), group("d", 4), group("e", 4), group("f", 4), group("g", 4),
    group("w", 4, "a long command"),
  }, 3, 2)
  check.eq(got, {"a b c", "d e", "f g"})
  check.eq(wide, "w")
end)

check.done("columns_test")
