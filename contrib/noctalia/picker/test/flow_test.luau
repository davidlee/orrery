local check = require("../../check")
local Flow = require("../lib/flow")
local Rows = require("../lib/rows")

-- Helpers ------------------------------------------------------------------

local A = { id = "a", title = "Alpha" }
local B = { id = "b", title = "Beta" }
local A_INACTIVE = { id = "a", title = "Alpha", inactive = true }
local ACT1 = { id = "act1", title = "First" }
local ACT2 = { id = "act2", title = "Second" }

local HIDDEN = { key = "ctrl+h", arg = "--hidden", label = "hidden", on = false }
local ALL = { key = "ctrl+o", arg = "--all", label = "all", on = false }

-- A merged request (the shape Request.merge yields); OVER replaces fields.
local function request(over)
  local r = { source = { "src", "--json" }, action = { "act" } }
  for k, v in over or {} do
    r[k] = v
  end
  return r
end

local function copyFlag(f, on)
  return { key = f.key, arg = f.arg, label = f.label, on = on }
end

local function types(effects)
  local out = {}
  for i, e in effects do
    out[i] = e.type
  end
  return out
end

local function only(effects, type)
  for _, e in effects do
    if e.type == type then
      return e
    end
  end
  return nil
end

-- Feeds EVENTS in turn; returns the final state and the last step's effects.
local function feed(state, ...)
  local effects = {}
  for _, ev in { ... } do
    state, effects = Flow.step(state, ev)
  end
  return state, effects
end

local function key(chord, item)
  return { type = "key", chord = chord, repeated = false, item = item }
end

local function repeatedKey(chord, item)
  return { type = "key", chord = chord, repeated = true, item = item }
end

local function query(text)
  return { type = "query", text = text }
end

local function rowsReply(fetch, items)
  return { type = "reply", slot = fetch.slot, ticket = fetch.ticket, items = items }
end

local function failedReply(fetch, problem)
  return { type = "reply", slot = fetch.slot, ticket = fetch.ticket, problem = problem }
end

local function doneOf(run, ok, problem)
  return { type = "done", slot = run.slot, ticket = run.ticket, ok = ok, problem = problem }
end

local TICK = { type = "tick" }
local CLOSE = { type = "close" }

-- A listed state: opened with REQ and the first rows reply applied.
local function listed(req, items)
  local state, effects = Flow.open(req or request())
  return (Flow.step(state, rowsReply(only(effects, "fetch"), items or { A, B })))
end

-- The state after Tab on A: the action list showing, with its fetch.
local function tabbed(state)
  local s, effects = feed(state, key("tab", A))
  return s, only(effects, "fetch")
end

local ACTIONS = { "acts", "--json" }

local function withActions(over)
  local r = request(over)
  r.actions = ACTIONS
  return r
end

local function view(state)
  return Flow.view(state)
end

-- Flow.open ----------------------------------------------------------------

check.test("Flow.open starts in the list with one rows fetch, flags on appended in order", function()
  local req = request({ flags = { copyFlag(HIDDEN, true), copyFlag(ALL, false) } })
  local state, effects = Flow.open(req)
  check.eq(types(effects), { "fetch" }, "one effect")
  check.eq(effects[1].slot, "rows", "the rows slot")
  check.eq(effects[1].argv, { "src", "--json", "--hidden" }, "source plus the flags that are on")
  check.eq(view(state).mode, "list", "the list")
  check.eq(view(state).items, {}, "no rows yet")
  check.eq(view(state).query, "", "empty query")
end)

check.test("Flow.step never mutates the state it is given or the request", function()
  local req = request({ flags = { copyFlag(HIDDEN, false) } })
  local state, effects = Flow.open(req)
  local before = view(state)
  local s1 = Flow.step(state, key("ctrl+h"))
  check.eq(view(state), before, "the old state is unchanged")
  check.eq(view(s1).hint ~= before.hint, true, "the new one differs")
  check.eq(req.source, { "src", "--json" }, "request source untouched")
  check.eq(req.flags[1].on, false, "request flag untouched")
  local fetch = only(effects, "fetch")
  table.insert(fetch.argv, "junk")
  local _, again = Flow.step(state, TICK)
  check.eq(again, {}, "the state is still sound")
end)

check.test("argv: flag toggles append the flags that are on, in flags order, fresh each time", function()
  local req = request({ flags = { copyFlag(HIDDEN, false), copyFlag(ALL, false) } })
  local s = listed(req)
  local _, fx = Flow.step(s, key("ctrl+o"))
  check.eq(only(fx, "fetch").argv, { "src", "--json", "--all" }, "all only")
  s = Flow.step(s, key("ctrl+o"))
  local s2, fx2 = Flow.step(s, key("ctrl+h"))
  check.eq(only(fx2, "fetch").argv, { "src", "--json", "--hidden", "--all" }, "flags order, not toggle order")
  local _, fx3 = Flow.step(s2, key("ctrl+o"))
  check.eq(only(fx3, "fetch").argv, { "src", "--json", "--hidden" }, "toggled off again")
  check.eq(req.source, { "src", "--json" }, "request argv never mutated")
end)

check.test("a flag on an empty list fetches", function()
  local req = request({ flags = { copyFlag(HIDDEN, false) } })
  local s = listed(req, {})
  local _, fx = Flow.step(s, key("ctrl+h"))
  check.eq(only(fx, "fetch").argv, { "src", "--json", "--hidden" }, "fetches with no rows and no item")
end)

check.test("unknown chords, up, down and shift+tab in the list do nothing", function()
  local s = listed(request({ actions = ACTIONS }))
  for _, chord in { "up", "down", "x", "shift+tab", "ctrl+z" } do
    local s2, fx = Flow.step(s, key(chord, A))
    check.eq(fx, {}, chord .. " emits nothing")
    check.eq(view(s2), view(s), chord .. " changes nothing")
  end
end)

-- Enter, Tab, Delete: the list ---------------------------------------------

check.test("Enter without actions runs the action with the row id and closes, once", function()
  local s = listed()
  local s2, fx = Flow.step(s, key("enter", A))
  check.eq(types(fx), { "run", "close" }, "run then close")
  check.eq(fx[1].argv, { "act", "a" }, "action ++ id")
  check.eq(fx[1].slot, nil, "no slot")
  check.eq(view(s2).mode, "finished", "finished at once")
  local s3, again = Flow.step(s2, key("enter", A))
  check.eq(again, {}, "a second Enter after commit runs nothing")
  check.eq(view(s3).mode, "finished", "still finished")
end)

check.test("Enter with actions is busy and looks up the first action", function()
  local s = listed(withActions())
  local s2, fx = Flow.step(s, key("enter", A))
  check.eq(view(s2).mode, "busy", "busy")
  check.eq(types(fx), { "fetch" }, "one fetch")
  check.eq(fx[1].slot, "default", "the default slot")
  check.eq(fx[1].argv, { "acts", "--json", "a" }, "actions ++ id")
  local s3, fx3 = Flow.step(s2, rowsReply(fx[1], { ACT1, ACT2 }))
  check.eq(types(fx3), { "run", "close" }, "the first action runs")
  check.eq(fx3[1].argv, { "act", "a", "act1" }, "action ++ row id ++ action id")
  check.eq(view(s3).mode, "finished", "finished")
  local _, again = Flow.step(s3, key("enter", A))
  check.eq(again, {}, "a second Enter runs nothing")
end)

check.test("Enter with an empty, failed or inactive-first lookup returns to the list with a notice", function()
  local cases = {
    { items = {}, text = "no actions for Alpha" },
    { problem = "boom", text = "boom" },
    { items = { { id = "x", inactive = true }, ACT2 }, text = "first action is inactive" },
  }
  for _, c in cases do
    local s = listed(withActions())
    s = Flow.step(s, query("al"))
    local s2, fx = Flow.step(s, key("enter", A))
    local f = only(fx, "fetch")
    local s3, out = Flow.step(s2, { type = "reply", slot = "default", ticket = f.ticket, items = c.items, problem = c.problem })
    check.eq(view(s3).mode, "list", "back in the list")
    check.eq(types(out), { "notify", "seed" }, "notice then seed")
    check.eq(out[1].text, c.text, "the notice")
    check.eq(out[2].text, "al", "the query is seeded back")
    check.eq(view(s3).query, "al", "and kept")
    check.eq(view(s3).input, true, "input is back")
  end
end)

check.test("Enter's notice names the id when the row has no title", function()
  local s = listed(withActions(), { { id = "zz" } })
  local s2, fx = Flow.step(s, key("enter", { id = "zz" }))
  local _, out = Flow.step(s2, rowsReply(only(fx, "fetch"), {}))
  check.eq(out[1].text, "no actions for zz", "falls back to the id")
end)

check.test("Enter, Tab and Delete with no item or an inactive item do nothing", function()
  local s = listed(withActions({ delete = { "del" } }))
  for _, chord in { "enter", "tab", "delete" } do
    for _, item in { false, A_INACTIVE, { id = "" }, { title = "no id" } } do
      local s2, fx = Flow.step(s, key(chord, item or nil))
      check.eq(fx, {}, chord .. " emits nothing")
      check.eq(view(s2), view(s), chord .. " changes nothing")
    end
  end
end)

check.test("Tab and Delete do nothing when their field is unset", function()
  local s = listed()
  for _, chord in { "tab", "delete" } do
    local s2, fx = Flow.step(s, key(chord, A))
    check.eq(fx, {}, chord .. " emits nothing")
    check.eq(view(s2).mode, "list", "still the list")
  end
end)

check.test("inactive duplicate: Enter with the inactive of two items sharing an id does nothing, the active one acts", function()
  local s = listed(request(), { A_INACTIVE, A })
  local _, fx = Flow.step(s, key("enter", A_INACTIVE))
  check.eq(fx, {}, "the inactive duplicate is inert")
  local _, fx2 = Flow.step(s, key("enter", A))
  check.eq(types(fx2), { "run", "close" }, "the active one acts")
end)

check.test("a repeated key never toggles a flag, and a repeated Enter, Tab or Delete emits nothing", function()
  local s = listed(withActions({ delete = { "del" }, flags = { copyFlag(HIDDEN, false) } }))
  for _, chord in { "ctrl+h", "enter", "tab", "delete", "x" } do
    local s2, fx = Flow.step(s, repeatedKey(chord, A))
    check.eq(fx, {}, chord .. " repeated emits nothing")
    check.eq(view(s2).hint, view(s).hint, chord .. " repeated toggles nothing")
  end
end)

check.test("a repeated key emits nothing in every mode", function()
  local base = listed(withActions({ delete = { "del" } }))
  local actionsState = tabbed(base)
  local busyState = Flow.step(base, key("enter", A))
  local deletingState = Flow.step(base, key("delete", A))
  local finished = Flow.step(listed(), key("enter", A))
  for name, s in { actions = actionsState, busy = busyState, deleting = deletingState, finished = finished } do
    for _, chord in { "enter", "tab", "shift+tab", "delete" } do
      local s2, fx = Flow.step(s, repeatedKey(chord, A))
      check.eq(fx, {}, name .. " " .. chord .. " repeated")
      check.eq(view(s2).mode, view(s).mode, name .. " mode unchanged")
    end
  end
end)

-- The action list ------------------------------------------------------------

check.test("Tab opens the action list: seeds empty, fetches actions, then Enter runs the selected action", function()
  local s = listed(withActions())
  s = Flow.step(s, query("al"))
  local s2, fx = Flow.step(s, key("tab", A))
  check.eq(types(fx), { "seed", "fetch" }, "seed then fetch")
  check.eq(fx[1].text, "", "the input is emptied")
  check.eq(fx[2].slot, "actions", "the actions slot")
  check.eq(fx[2].argv, { "acts", "--json", "a" }, "actions ++ id")
  check.eq(view(s2).mode, "actions", "actions mode")
  check.eq(view(s2).items, {}, "no actions yet")
  check.eq(view(s2).hint, "Enter run · Tab back", "hint")
  check.eq(view(s2).input and view(s2).clicks, true, "input and clicks on")
  local s3 = Flow.step(s2, rowsReply(fx[2], { ACT1, ACT2 }))
  check.eq(view(s3).items, { ACT1, ACT2 }, "the actions show")
  local s4, out = Flow.step(s3, key("enter", ACT2))
  check.eq(types(out), { "run", "close" }, "run then close")
  check.eq(out[1].argv, { "act", "a", "act2" }, "action ++ row id ++ selected action id")
  check.eq(view(s4).mode, "finished", "finished")
end)

check.test("Enter on an inactive or absent action does nothing", function()
  local s, f = tabbed(listed(withActions()))
  s = Flow.step(s, rowsReply(f, { ACT1 }))
  for _, item in { false, { id = "x", inactive = true } } do
    local s2, fx = Flow.step(s, key("enter", item or nil))
    check.eq(fx, {}, "nothing")
    check.eq(view(s2).mode, "actions", "still the action list")
  end
end)

check.test("a failed actions reply shows an empty list and its problem", function()
  local s, f = tabbed(listed(withActions()))
  local s2, fx = Flow.step(s, failedReply(f, "nope"))
  check.eq(fx, {}, "no effects")
  check.eq(view(s2).items, {}, "no actions")
  check.eq(view(s2).problem, "nope", "the problem")
end)

check.test("Tab or Shift+Tab return, seeding the saved query and selecting the saved id", function()
  for _, chord in { "tab", "shift+tab" } do
    local s = listed(withActions())
    s = Flow.step(s, query("al"))
    local s2, f = tabbed(s)
    s2 = Flow.step(s2, query("fi"))
    check.eq(view(s2).query, "fi", "the actions query shows")
    s2 = Flow.step(s2, rowsReply(f, { ACT1 }))
    local s3, fx = Flow.step(s2, key(chord, ACT1))
    check.eq(types(fx), { "seed", "select" }, "seed then select, no refresh")
    check.eq(fx[1].text, "al", "the saved query is reseeded")
    check.eq(fx[2].id, "a", "the saved id is selected")
    check.eq(view(s3).mode, "list", "the list")
    check.eq(view(s3).query, "al", "the saved query")
    check.eq(view(s3).items, { A, B }, "the rows")
  end
end)

check.test("Tab back from an empty action list works", function()
  local s, f = tabbed(listed(withActions()))
  s = Flow.step(s, rowsReply(f, {}))
  local s2, fx = Flow.step(s, key("tab"))
  check.eq(types(fx), { "seed", "select" }, "returns")
  check.eq(view(s2).mode, "list", "the list")
  local s3 = tabbed(listed(withActions()))
  local s4 = Flow.step(s3, key("shift+tab"))
  check.eq(view(s4).mode, "list", "even before the actions arrive")
end)

check.test("empty action list: Enter does nothing", function()
  local s, f = tabbed(listed(withActions()))
  s = Flow.step(s, rowsReply(f, {}))
  local _, fx = Flow.step(s, key("enter"))
  check.eq(fx, {}, "nothing to run")
end)

check.test("flags and Delete do nothing in the action list; a tick too", function()
  local req = withActions({ delete = { "del" }, flags = { copyFlag(HIDDEN, false) }, refresh = 2 })
  local s = tabbed(listed(req))
  for _, ev in { key("ctrl+h", ACT1), key("delete", ACT1), TICK, key("x", ACT1) } do
    local s2, fx = Flow.step(s, ev)
    check.eq(fx, {}, "no effects")
    check.eq(view(s2).mode, "actions", "still the action list")
  end
end)

-- Delete ---------------------------------------------------------------------

check.test("a Delete keeps its row for the preview until the list is back", function()
  local s, fx = Flow.step(listed(request({ delete = { "del" } })), key("delete", A))
  check.eq(s.row, A, "the row being deleted")
  check.eq(Flow.step(s, doneOf(fx[1], true)).row, nil, "none once done")
end)

check.test("Delete runs delete ++ id with a ticket, and its done reloads rows", function()
  local s = listed(request({ delete = { "del", "--yes" } }))
  s = Flow.step(s, query("al"))
  local s2, fx = Flow.step(s, key("delete", A))
  check.eq(types(fx), { "run" }, "one run")
  check.eq(fx[1].slot, "delete", "the delete slot")
  check.eq(fx[1].argv, { "del", "--yes", "a" }, "delete ++ id")
  check.eq(view(s2).mode, "deleting", "deleting")
  check.eq(view(s2).hint, "Deleting…", "hint")
  check.eq(view(s2).input or view(s2).clicks, false, "no input or clicks")
  local s3, out = Flow.step(s2, doneOf(fx[1], true))
  check.eq(types(out), { "seed", "fetch" }, "seed then a rows fetch")
  check.eq(out[1].text, "al", "the query reseeded")
  check.eq(out[2].slot, "rows", "rows slot")
  check.eq(view(s3).mode, "list", "the list")
end)

check.test("a failed Delete notifies, then seeds and reloads", function()
  local s = listed(request({ delete = { "del" } }))
  local s2, fx = Flow.step(s, key("delete", A))
  local _, out = Flow.step(s2, doneOf(fx[1], false, "denied"))
  check.eq(types(out), { "notify", "seed", "fetch" }, "notify, seed, fetch")
  check.eq(out[1].text, "denied", "the problem")
end)

-- The panel has already shown what the command printed, so it passes no problem.
check.test("a failed Delete already reported notifies nothing more, then seeds and reloads", function()
  local s = listed(request({ delete = { "del" } }))
  local s2, fx = Flow.step(s, key("delete", A))
  local _, out = Flow.step(s2, doneOf(fx[1], false))
  check.eq(types(out), { "seed", "fetch" }, "seed, fetch")
end)

-- Busy, deleting, finished -----------------------------------------------------

check.test("keys and queries while busy, deleting or finished emit nothing", function()
  local base = listed(withActions({ delete = { "del" }, flags = { copyFlag(HIDDEN, false) } }))
  local states = {
    busy = Flow.step(base, key("enter", A)),
    deleting = Flow.step(base, key("delete", A)),
    finished = Flow.step(listed(), key("enter", A)),
  }
  for name, s in states do
    for _, ev in { key("enter", A), key("tab", A), key("delete", A), key("ctrl+h"), key("escape"), query("zz") } do
      local s2, fx = Flow.step(s, ev)
      check.eq(fx, {}, name .. " emits nothing")
      check.eq(view(s2), view(s), name .. " changes nothing")
    end
  end
end)

check.test("busy: Flow.view disables input and clicks and shows the lookup hint", function()
  local s = Flow.step(listed(withActions()), key("enter", A))
  local v = view(s)
  check.eq(v.mode, "busy", "busy")
  check.eq(v.input, false, "no input")
  check.eq(v.clicks, false, "no clicks")
  check.eq(v.hint, "Looking up actions…", "hint")
  local f = view(Flow.step(listed(), key("enter", A)))
  check.eq(f.input or f.clicks, false, "finished: neither")
  check.eq(f.hint, "", "finished: no hint")
end)

-- Races ------------------------------------------------------------------------

check.test("ticket: A, B, A flag toggles apply only the last reply", function()
  local s = listed(request({ flags = { copyFlag(HIDDEN, false), copyFlag(ALL, false) } }), { A })
  local s1, f1 = Flow.step(s, key("ctrl+h"))
  local s2, f2 = Flow.step(s1, key("ctrl+o"))
  local s3, f3 = Flow.step(s2, key("ctrl+h"))
  local a, b, c = only(f1, "fetch"), only(f2, "fetch"), only(f3, "fetch")
  check.eq(a.ticket ~= b.ticket and b.ticket ~= c.ticket and a.ticket ~= c.ticket, true, "fresh tickets")
  local s4 = Flow.step(s3, rowsReply(a, { { id = "from-a" } }))
  s4 = Flow.step(s4, rowsReply(b, { { id = "from-b" } }))
  check.eq(view(s4).items, { A }, "stale replies change nothing")
  s4 = Flow.step(s4, rowsReply(c, { B }))
  check.eq(view(s4).items, { B }, "the last applies")
  local s5, fx = Flow.step(s4, rowsReply(c, { A }))
  check.eq(view(s5).items, { B }, "a ticket applies once")
  check.eq(fx, {}, "no effects")
end)

check.test("ticket: Tab, back, Tab applies only the second actions reply", function()
  local s, f1 = tabbed(listed(withActions()))
  s = Flow.step(s, key("tab"))
  local s2, f2 = tabbed(s)
  local s3 = Flow.step(s2, rowsReply(f1, { ACT1 }))
  check.eq(view(s3).items, {}, "the first reply is dropped")
  local s4 = Flow.step(s3, rowsReply(f2, { ACT2 }))
  check.eq(view(s4).items, { ACT2 }, "the second applies")
end)

check.test("ticket: Tab, back, then the first actions reply arrives and is dropped", function()
  local s, f1 = tabbed(listed(withActions()))
  local s2 = Flow.step(s, key("tab"))
  local s3, fx = Flow.step(s2, rowsReply(f1, { ACT1 }))
  check.eq(fx, {}, "no effects")
  check.eq(view(s3), view(s2), "nothing changes")
  local s4 = Flow.step(s3, key("tab", A))
  check.eq(view(s4).items, {}, "the stale actions do not show in the next action list")
end)

check.test("ticket: a refresh reply after a flag toggle is dropped", function()
  local req = request({ flags = { copyFlag(HIDDEN, false) }, refresh = 2 })
  local s = listed(req, { A })
  local s1, f1 = Flow.step(s, TICK)
  local s2, f2 = Flow.step(s1, key("ctrl+h"))
  local s3 = Flow.step(s2, rowsReply(only(f1, "fetch"), { { id = "old" } }))
  check.eq(view(s3).items, { A }, "the refresh reply is dropped")
  local s4 = Flow.step(s3, rowsReply(only(f2, "fetch"), { B }))
  check.eq(view(s4).items, { B }, "the toggle's reply applies")
end)

check.test("a rows reply during the action list is stored and shows on return", function()
  local s = listed(withActions({ refresh = 2 }), { A })
  local s1, fx = Flow.step(s, TICK)
  local s2 = Flow.step(s1, key("tab", A))
  local s3 = Flow.step(s2, rowsReply(only(fx, "fetch"), { A, B }))
  check.eq(view(s3).mode, "actions", "still the action list")
  check.eq(view(s3).items, {}, "the action rows are not replaced")
  local s4 = Flow.step(s3, key("tab"))
  check.eq(view(s4).items, { A, B }, "the stored rows show on return")
end)

check.test("close: Enter's reply before close runs its action; close then reply runs nothing", function()
  local s = listed(withActions())
  local s1, fx = Flow.step(s, key("enter", A))
  local lookup = only(fx, "fetch")
  local s2, out = Flow.step(s1, rowsReply(lookup, { ACT1 }))
  check.eq(types(out), { "run", "close" }, "the action ran")
  local s3, after = Flow.step(s2, CLOSE)
  check.eq(after, {}, "close after commit emits no second close")
  check.eq(view(s3).mode, "closed", "closed")
  local c1, none = Flow.step(s1, CLOSE)
  check.eq(none, {}, "close while busy emits nothing")
  local _, late = Flow.step(c1, rowsReply(lookup, { ACT1 }))
  check.eq(late, {}, "the late reply runs nothing")
end)

check.test("close with nothing picked runs cancel once, with nothing appended", function()
  local req = withActions({ cancel = { "gone", "--now" }, delete = { "del" } })
  local list = listed(req)
  for name, s in {
    loading = Flow.open(req),
    list = list,
    actions = Flow.step(list, key("tab", A)),
    busy = Flow.step(list, key("enter", A)),
    deleting = Flow.step(list, key("delete", A)),
  } do
    local closed, fx = Flow.step(s, CLOSE)
    check.eq(fx, { { type = "run", argv = { "gone", "--now" } } }, name)
    check.eq(select(2, Flow.step(closed, CLOSE)), {}, name .. ": closed again")
  end
end)

check.test("close after a pick runs no cancel", function()
  local s = listed(request({ cancel = { "gone" }, alternate = { "new" } }))
  for _, chord in { "enter", "shift+enter" } do
    local _, fx = feed(s, key(chord, A), CLOSE)
    check.eq(fx, {}, chord)
  end
end)

check.test("close: every event after close does nothing", function()
  local s = Flow.step(listed(withActions({ delete = { "del" } })), CLOSE)
  for _, ev in { key("enter", A), key("tab", A), key("delete", A), query("x"), TICK, CLOSE, rowsReply({ slot = "rows", ticket = 1 }, {}) } do
    local s2, fx = Flow.step(s, ev)
    check.eq(fx, {}, "no effects")
    check.eq(view(s2).mode, "closed", "closed")
  end
end)

check.test("slow Delete: a tick and a flag in between are ignored, and the pre-Delete rows reply is dropped", function()
  local req = request({ delete = { "del" }, flags = { copyFlag(HIDDEN, false) }, refresh = 2 })
  local s = listed(req, { A, B })
  local s1, tickFx = Flow.step(s, TICK)
  local s2, del = Flow.step(s1, key("delete", A))
  local run = only(del, "run")
  local s3, t = Flow.step(s2, TICK)
  check.eq(t, {}, "a tick during Delete fetches nothing")
  local s4, fl = Flow.step(s3, key("ctrl+h"))
  check.eq(fl, {}, "a flag during Delete does nothing")
  local s5, late = Flow.step(s4, rowsReply(only(tickFx, "fetch"), { { id = "stale" } }))
  check.eq(late, {}, "the rows reply from before Delete is dropped")
  check.eq(view(s5).items, { A, B }, "the old list is not replaced")
  local s6, out = Flow.step(s5, doneOf(run, true))
  check.eq(types(out), { "seed", "fetch" }, "done reloads")
  local s7 = Flow.step(s6, rowsReply(only(out, "fetch"), { B }))
  check.eq(view(s7).items, { B }, "the reload shows")
  local _, again = Flow.step(s7, doneOf(run, true))
  check.eq(again, {}, "a done applies once")
end)

check.test("close before a Delete is done: its done is dropped, and a fresh Flow.open state is unaffected", function()
  local req = request({ delete = { "del" } })
  local s = listed(req)
  local s1, del = Flow.step(s, key("delete", A))
  local run = only(del, "run")
  local s2 = Flow.step(s1, CLOSE)
  local s3, fx = Flow.step(s2, doneOf(run, true))
  check.eq(fx, {}, "no effects after close")
  check.eq(view(s3).mode, "closed", "closed")
  local fresh = listed(req)
  local fresh2, out = Flow.step(fresh, doneOf(run, true))
  check.eq(out, {}, "the old ticket does nothing to a fresh state")
  check.eq(view(fresh2), view(fresh), "and changes nothing")
end)

check.test("cannot start: a lookup that cannot start ends busy with a notice", function()
  local s = listed(withActions())
  local s1, fx = Flow.step(s, key("enter", A))
  local _, problem = Rows.reply({ started = false, argv = { "acts", "--json", "a" } }, nil)
  local s2, out = Flow.step(s1, failedReply(only(fx, "fetch"), problem))
  check.eq(view(s2).mode, "list", "busy ended")
  check.eq(out[1].text, "could not start: acts --json a", "the problem")
end)

check.test("cannot start: a Delete that cannot start ends deleting with a notice", function()
  local s = listed(request({ delete = { "del" } }))
  local s1, fx = Flow.step(s, key("delete", A))
  local s2, out = Flow.step(s1, doneOf(only(fx, "run"), false, "could not start: del a"))
  check.eq(view(s2).mode, "list", "deleting ended")
  check.eq(out[1].text, "could not start: del a", "the problem")
end)

check.test("cannot start: a rows fetch that cannot start shows the problem and keeps the rows", function()
  local s = listed(request({ refresh = 2 }))
  local s1, fx = Flow.step(s, TICK)
  local _, problem = Rows.reply({ started = false, argv = { "src", "--json" } }, nil)
  local s2 = Flow.step(s1, failedReply(only(fx, "fetch"), problem))
  check.eq(view(s2).problem, "could not start: src --json", "the problem line")
  check.eq(view(s2).items, { A, B }, "rows kept")
end)

-- Refresh, truncation, view ----------------------------------------------------

check.test("tick fetches only in the list with no rows fetch out", function()
  local noRefresh = listed()
  check.eq(select(2, Flow.step(noRefresh, TICK)), {}, "no refresh set: nothing")
  local req = withActions({ refresh = 2, delete = { "del" } })
  local opened, openFx = Flow.open(req)
  local _, out = Flow.step(opened, TICK)
  check.eq(out, {}, "the first fetch is still out")
  local s = Flow.step(opened, rowsReply(only(openFx, "fetch"), { A, B }))
  local s1, fx = Flow.step(s, TICK)
  check.eq(only(fx, "fetch").slot, "rows", "a tick fetches rows")
  check.eq(only(fx, "fetch").argv, { "src", "--json" }, "the request's own argv")
  check.eq(select(2, Flow.step(s1, TICK)), {}, "not while one is out")
  check.eq(select(2, Flow.step(tabbed(s), TICK)), {}, "not in the action list")
  check.eq(select(2, Flow.step(Flow.step(s, key("enter", A)), TICK)), {}, "not while busy")
  check.eq(select(2, Flow.step(Flow.step(s, key("delete", A)), TICK)), {}, "not while deleting")
end)

check.test("a refresh keeps the query and the flags", function()
  local req = request({ flags = { copyFlag(HIDDEN, true) }, refresh = 2 })
  local s = Flow.step(listed(req), query("al"))
  local s1, fx = Flow.step(s, TICK)
  check.eq(only(fx, "fetch").argv, { "src", "--json", "--hidden" }, "flag kept")
  local s2 = Flow.step(s1, rowsReply(only(fx, "fetch"), { A }))
  check.eq(view(s2).query, "al", "query kept")
  check.eq(view(s2).hint, "Enter pick · Ctrl+H hidden ✓", "flag still on")
end)

check.test("return from the action list with refresh set fetches at once, seed and select first", function()
  local req = withActions({ refresh = 2 })
  local s = listed(req)
  local s1, tick = Flow.step(s, TICK)
  local s2 = Flow.step(s1, key("tab", A))
  local s3, fx = Flow.step(s2, key("tab"))
  check.eq(types(fx), { "seed", "select", "fetch" }, "seed, select, fetch")
  check.eq(fx[3].slot, "rows", "rows slot")
  check.eq(fx[3].ticket ~= only(tick, "fetch").ticket, true, "a fresh ticket supersedes the one out")
  local s4 = Flow.step(s3, rowsReply(only(tick, "fetch"), { { id = "old" } }))
  check.eq(view(s4).items, { A, B }, "the superseded reply is dropped")
  local s5 = Flow.step(s4, rowsReply(fx[3], { B }))
  check.eq(view(s5).items, { B }, "the new one applies")
end)

check.test("tick: a failed refresh keeps the rows, shows the problem, and the next tick retries", function()
  local req = request({ refresh = 2 })
  local s = listed(req)
  local s1, fx = Flow.step(s, TICK)
  local s2 = Flow.step(s1, failedReply(only(fx, "fetch"), "exit 3"))
  check.eq(view(s2).problem, "exit 3", "the problem")
  check.eq(view(s2).items, { A, B }, "rows kept")
  local s3, retry = Flow.step(s2, TICK)
  check.eq(only(retry, "fetch").slot, "rows", "the next tick fetches again")
  local s4 = Flow.step(s3, rowsReply(only(retry, "fetch"), { A, B }))
  check.eq(view(s4).problem, nil, "an identical successful reply clears the problem")
  check.eq(view(s4).items, { A, B }, "rows the same")
end)

check.test("Rows.reply: a stdoutTruncated or timedOut result applies no rows even when it decodes", function()
  local function decode()
    return { { id = "a" } }
  end
  for _, flag in { "stdoutTruncated", "timedOut" } do
    local result = { started = true, exitCode = 0, stdout = "[{\"id\":\"a\"}]" }
    result[flag] = true
    local items, problem = Rows.reply(result, decode)
    check.eq(items, nil, flag .. ": no items")
    local state, effects = Flow.open(request())
    local s = Flow.step(state, { type = "reply", slot = "rows", ticket = only(effects, "fetch").ticket, items = items, problem = problem })
    check.eq(view(s).items, {}, flag .. ": no rows applied")
    check.eq(type(view(s).problem), "string", flag .. ": a problem shows")
  end
  local s, fx = Flow.open(request())
  local ok = Rows.reply({ started = true, exitCode = 0, stdout = "[ok]" }, function()
    return { { id = "g" } }
  end)
  s = Flow.step(s, { type = "reply", slot = "rows", ticket = only(fx, "fetch").ticket, items = ok })
  check.eq(view(s).items, { { id = "g" } }, "a clean result applies")
end)

check.test("Flow.view: the list hint names the keys and marks the flags that are on", function()
  local req = withActions({
    delete = { "del" },
    flags = { copyFlag(HIDDEN, true), copyFlag(ALL, false) },
  })
  local s = listed(req)
  check.eq(view(s).hint, "Enter pick · Tab actions · Delete remove · Ctrl+H hidden ✓ · Ctrl+O all", "full hint")
  s = Flow.step(s, key("ctrl+o"))
  check.eq(view(s).hint, "Enter pick · Tab actions · Delete remove · Ctrl+H hidden ✓ · Ctrl+O all ✓", "both on")
  check.eq(view(listed()).hint, "Enter pick", "bare hint")
  local v = view(s)
  check.eq(v.input and v.clicks, true, "input and clicks in the list")
end)

check.test("Flow.view: closed shows an empty hint and a problem on open failure", function()
  local s = Flow.step(listed(), CLOSE)
  check.eq(view(s).hint, "", "no hint")
  local o, fx = Flow.open(request())
  local s2 = Flow.step(o, failedReply(only(fx, "fetch"), "exit 1"))
  check.eq(view(s2).problem, "exit 1", "the problem line")
  check.eq(view(s2).items, {}, "no rows")
end)

check.test("query: the list query is kept while the action list shows its own", function()
  local s = listed(withActions())
  s = Flow.step(s, query("al"))
  local s1 = tabbed(s)
  check.eq(view(s1).query, "", "the actions query starts empty")
  s1 = Flow.step(s1, query("zz"))
  check.eq(view(s1).query, "zz", "typed")
  local s2, fx = Flow.step(s1, key("tab"))
  check.eq(fx[1].text, "al", "seed carries the saved list query")
  check.eq(view(s2).query, "al", "and the view shows it")
end)

check.test("query sources invalidate old picks and keep only the latest answer", function()
  local s, initial = Flow.open(request({ querySource = true, alternate = { "new" } }))
  check.eq(initial[1].argv, { "src", "--json", "" }, "recent pages")
  local recent = Flow.step(s, rowsReply(initial[1], { A }))
  local pending, first = Flow.step(recent, query("a"))
  check.eq(Flow.view(pending).items, {}, "old selection cleared")
  local nextState, second = Flow.step(pending, query("-two words"))
  check.eq(second[1].argv, { "src", "--json", "-two words" }, "single argument")
  local ready = Flow.step(nextState, rowsReply(second[1], { B }))
  local current = Flow.step(ready, rowsReply(first[1], { A }))
  check.eq(Flow.view(current).items, { B }, "late answer ignored")
  local _, normal = Flow.step(current, key("enter", B))
  local _, alternate = Flow.step(current, key("shift+enter", B))
  check.eq(normal[1].argv, { "act", "b" }, "direct pick")
  check.eq(alternate[1].argv, { "new", "b" }, "alternate pick")
end)

check.done("flow_test")
