local check = require("../../check")
local help = require("../lib/help")

local quiet = {"*passthrough-keymap*"}

local function keymapEvent(name)
  return {event = "keymap", name = name, exit = "sticky", cancel = {"Escape"}}
end

check.test("a-mode-calls-for-the-mode-panel-and-its-own-binds", function()
  local event = keymapEvent("resize-mode")
  check.eq(help.wanted(event, quiet), {panel = "mode", query = "resize-mode", keymap = event})
end)

check.test("root-keys-mode-calls-for-the-root-panel-and-the-root-binds", function()
  local event = keymapEvent("root-keys-mode")
  check.eq(help.wanted(event, quiet), {panel = "root", query = "*root-keymap*", keymap = event})
end)

check.test("a-snapshot-counts-as-its-keymap", function()
  local keymap = {name = "resize-mode"}
  check.eq(help.wanted({event = "snapshot", keymap = keymap}, quiet),
    {panel = "mode", query = "resize-mode", keymap = keymap})
end)

check.test("root-a-quiet-mode-and-no-keymap-call-for-no-help", function()
  check.eq(help.wanted(keymapEvent("*root-keymap*"), quiet), nil, "root")
  check.eq(help.wanted(keymapEvent("*passthrough-keymap*"), quiet), nil, "a quiet mode")
  check.eq(help.wanted(keymapEvent(nil), quiet), nil, "no seat yet")
  check.eq(help.wanted({event = "snapshot"}, quiet), nil, "a snapshot with no keymap")
  check.eq(help.wanted({event = "stopping"}, quiet), nil, "orrery stops")
end)

check.test("passthrough-is-what-the-keymap-says-whatever-its-name", function()
  local keymap = {name = "my-passthrough", passthrough = true}
  check.eq(help.passthrough({event = "keymap", name = keymap.name, passthrough = true}), true, "an event")
  check.eq(help.passthrough({event = "snapshot", keymap = keymap}), true, "already on at a connection")
end)

check.test("passthrough-is-off-in-another-keymap-and-when-orrery-stops", function()
  check.eq(help.passthrough({event = "keymap", name = "resize-mode", passthrough = false}), false, "a mode")
  check.eq(help.passthrough(keymapEvent("resize-mode")), false, "an orrery that does not say")
  check.eq(help.passthrough({event = "snapshot"}), false, "a snapshot with no keymap")
  check.eq(help.passthrough({event = "stopping"}), false, "orrery stops")
  check.eq(help.passthrough({err = "not-running"}), false, "an error")
end)

check.test("the-layout-is-the-rule-of-the-focused-container", function()
  local fact = {container = {id = "r5t8w2z", rule = "share-h"}}
  check.eq(help.layout({event = "focused_container", container = fact.container}), "share-h", "an event")
  check.eq(help.layout({event = "snapshot", focused_container = fact}), "share-h", "at a connection")
end)

check.test("there-is-no-layout-without-a-container-and-when-orrery-stops", function()
  check.eq(help.layout({event = "focused_container"}), nil, "no container")
  check.eq(help.layout({event = "snapshot", focused_container = {}}), nil, "none at a connection")
  check.eq(help.layout({event = "snapshot"}), nil, "an orrery that does not say")
  check.eq(help.layout({event = "stopping"}), nil, "orrery stops")
  check.eq(help.layout({err = "not-running"}), nil, "an error")
end)

check.test("an-event-of-one-thing-says-nothing-of-the-other", function()
  check.eq(help.tellsOf(keymapEvent("resize-mode"), "keymap"), true)
  check.eq(help.tellsOf(keymapEvent("resize-mode"), "focused_container"), false)
  check.eq(help.tellsOf({event = "focused_container"}, "keymap"), false, "or open help would close")
end)

check.test("a-snapshot-a-stop-and-an-error-tell-of-everything", function()
  for _, event in {{event = "snapshot"}, {event = "stopping"}, {err = "not-running"}} do
    check.eq(help.tellsOf(event, "keymap"), true)
    check.eq(help.tellsOf(event, "focused_container"), true)
  end
end)

-- LATEST over a perform that ends only when told to: the function to call with a
-- value, the values performed so far, and the function that ends the last one.
local function held()
  local performed, finish = {}, nil
  local want = help.latest(function(value, done)
    table.insert(performed, value or "none")
    finish = done
  end)
  return want, performed, function() finish() end
end

check.test("latest-starts-nothing-until-the-last-one-ends", function()
  local want, performed, finish = held()
  want("a")
  want("b")
  check.eq(performed, {"a"}, "while a runs")
  finish()
  check.eq(performed, {"a", "b"}, "once a ends")
end)

check.test("latest-skips-what-was-overtaken", function()
  local want, performed, finish = held()
  want("a")
  want("b")
  want(nil)
  finish()
  finish()
  check.eq(performed, {"a", "none"})
end)

check.test("latest-does-nothing-for-what-already-holds", function()
  local want, performed, finish = held()
  want(nil)
  check.eq(performed, {}, "nil holds at the start")
  want("a")
  want("b")
  want("a")
  finish()
  want("a")
  check.eq(performed, {"a"}, "a still holds")
end)

check.test("latest-takes-a-perform-that-ends-at-once", function()
  local performed = {}
  local want = help.latest(function(value, done)
    table.insert(performed, value)
    done()
  end)
  want("a")
  want("b")
  check.eq(performed, {"a", "b"})
end)

check.done("help_test")
