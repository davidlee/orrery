local check = require("../../check")
local request = require("../lib/request")
local Destinations = require("../lib/destinations")

local defaults = {
  window = {
    prompt = "Attach a window",
    source = {"orrery", "--json", "windows"},
    action = {"orrery", "attach-window"},
  },
  context = {
    prompt = "Switch context",
    source = {"orrery", "--json", "contexts"},
    action = {"orrery", "switch-context"},
  },
  tree = {
    prompt = "Focus a window",
    source = {"orrery", "--json", "tree"},
    action = {"orrery", "focus-window"},
    delete = {"orrery", "detach-window"},
  },
  rows = { prompt = "Pick" },
}

local FLAG_CHORDS = {"ctrl+h", "ctrl+o"}

local function copy(v)
  if type(v) ~= "table" then
    return v
  end
  local t = {}
  for k, x in v do
    t[k] = copy(x)
  end
  return t
end

local function isRefused(decoded, field)
  local merged, problem = request.merge(decoded, defaults, FLAG_CHORDS)
  check.eq(merged, nil, "merged is nil")
  check.eq(type(problem), "string", "problem is a string")
  check.eq(string.sub(problem, 1, 13), "bad request: ", "problem prefix")
  check.eq(string.find(problem, field, 1, true) ~= nil, true, "problem names " .. field .. ": " .. problem)
end

check.test("window-kind-merges-to-window-defaults", function()
  local merged, problem = request.merge({kind = "window"}, defaults)
  check.eq(problem, nil, "no problem")
  check.eq(merged, {
    kind = "window",
    prompt = "Attach a window",
    source = {"orrery", "--json", "windows"},
    action = {"orrery", "attach-window"},
  }, "merged request")
  check.eq(merged.preview, nil, "preview nil")
end)

check.test("tree-kind-merges-with-its-delete-default", function()
  local merged, problem = request.merge({kind = "tree"}, defaults)
  check.eq(problem, nil, "no problem")
  check.eq(merged, {
    kind = "tree",
    prompt = "Focus a window",
    source = {"orrery", "--json", "tree"},
    action = {"orrery", "focus-window"},
    delete = {"orrery", "detach-window"},
  }, "merged request")
end)

check.test("a-requests-own-action-replaces-the-default", function()
  local merged, problem = request.merge({kind = "window", action = {"orrery", "focus-window", "w1"}}, defaults)
  check.eq(problem, nil, "no problem")
  check.eq(merged.action, {"orrery", "focus-window", "w1"}, "action")
  check.eq(merged.source, {"orrery", "--json", "windows"}, "default source kept")
  check.eq(merged.prompt, "Attach a window", "default prompt kept")
end)

check.test("a-requests-own-prompt-replaces-the-default", function()
  local merged, problem = request.merge({kind = "context", prompt = "Pick a context"}, defaults)
  check.eq(problem, nil, "no problem")
  check.eq(merged.prompt, "Pick a context", "prompt")
end)

check.test("a-requests-own-delete-replaces-the-default", function()
  local merged, problem = request.merge({kind = "tree", delete = {"orrery", "detach-window", "w1"}}, defaults)
  check.eq(problem, nil, "no problem")
  check.eq(merged.delete, {"orrery", "detach-window", "w1"}, "delete")
end)

check.test("preview-true-is-taken", function()
  local merged, problem = request.merge({kind = "window", preview = true}, defaults)
  check.eq(problem, nil, "no problem")
  check.eq(merged.preview, true, "preview true")
  local off = request.merge({kind = "window", preview = false}, defaults)
  check.eq(off.preview, false, "preview false")
end)

check.test("a-string-source-is-refused", function()
  isRefused({kind = "window", source = "orrery --json windows"}, "source")
end)

check.test("a-source-with-a-non-string-element-is-refused", function()
  isRefused({kind = "window", source = {"orrery", 1}}, "source")
end)

check.test("a-source-with-gap-keys-or-map-keys-is-refused", function()
  isRefused({kind = "window", source = {[1] = "orrery", [3] = "--json"}}, "source")
  isRefused({kind = "window", source = {cmd = "orrery"}}, "source")
end)

check.test("an-action-that-is-not-an-array-of-strings-is-refused", function()
  isRefused({kind = "window", action = "orrery attach-window"}, "action")
  isRefused({kind = "window", action = {"orrery", false}}, "action")
end)

check.test("an-unknown-kind-is-refused", function()
  isRefused({kind = "bogus"}, "kind")
  isRefused({}, "kind")
  isRefused({kind = 5}, "kind")
end)

check.test("a-non-table-request-is-refused", function()
  isRefused("window", "request")
  isRefused(42, "request")
  isRefused(nil, "request")
  isRefused(true, "request")
end)

check.test("a-non-boolean-preview-is-refused", function()
  isRefused({kind = "window", preview = "yes"}, "preview")
  isRefused({kind = "window", preview = 1}, "preview")
end)

check.test("a-non-array-delete-is-refused", function()
  isRefused({kind = "window", delete = "orrery detach-window"}, "delete")
  isRefused({kind = "window", delete = {"orrery", 5}}, "delete")
  isRefused({kind = "window", delete = {orrery = "detach-window"}}, "delete")
end)

check.test("unknown-keys-are-ignored", function()
  local merged, problem = request.merge(
    {kind = "window", bogus = 42, identifier = "ft-1", width = 800},
    defaults
  )
  check.eq(problem, nil, "no problem")
  check.eq(merged, {
    kind = "window",
    prompt = "Attach a window",
    source = {"orrery", "--json", "windows"},
    action = {"orrery", "attach-window"},
  }, "only known keys survive")
end)

check.test("arguments-are-not-mutated", function()
  local beforeDefaults = copy(defaults)
  local decoded = {
    kind = "tree",
    prompt = "Choose",
    action = {"orrery", "attach-window"},
    preview = true,
  }
  local beforeDecoded = copy(decoded)
  local merged, problem = request.merge(decoded, defaults)
  check.eq(problem, nil, "no problem")
  check.eq(merged.kind, "tree", "merged kind")
  check.eq(decoded, beforeDecoded, "request unchanged")
  check.eq(defaults, beforeDefaults, "defaults unchanged")
end)

local function rowsRequest(extra)
  local r = {kind = "rows", source = {"orrery", "--json", "rows"}, action = {"orrery", "act"}}
  for k, v in extra do
    r[k] = v
  end
  return r
end

check.test("a-rows-request-merges-with-actions-flags-and-refresh", function()
  local merged, problem = request.merge(rowsRequest({
    actions = {"orrery", "actions"},
    flags = {{key = "ctrl+h", arg = "--hidden", label = "Hidden"}, {key = "ctrl+o", arg = "--old", label = "Old", on = true}},
    refresh = 5,
  }), defaults, FLAG_CHORDS)
  check.eq(problem, nil, "no problem")
  check.eq(merged, {
    kind = "rows",
    prompt = "Pick",
    source = {"orrery", "--json", "rows"},
    action = {"orrery", "act"},
    actions = {"orrery", "actions"},
    flags = {
      {key = "ctrl+h", arg = "--hidden", label = "Hidden", on = false},
      {key = "ctrl+o", arg = "--old", label = "Old", on = true},
    },
    refresh = 5,
  }, "merged request")
end)

check.test("bad-actions-are-refused", function()
  isRefused(rowsRequest({actions = "orrery actions"}), "actions")
  isRefused(rowsRequest({actions = {1, 2}}), "actions")
  isRefused(rowsRequest({actions = {}}), "actions")
end)

check.test("an-empty-command-is-refused", function()
  isRefused(rowsRequest({source = {}}), "source")
  isRefused(rowsRequest({action = {}}), "action")
end)

check.test("an-empty-executable-is-refused", function()
  isRefused(rowsRequest({source = {""}}), "source")
  isRefused(rowsRequest({action = {""}}), "action")
  isRefused(rowsRequest({delete = {""}}), "delete")
  isRefused(rowsRequest({actions = {""}}), "actions")
end)

check.test("a-nul-in-a-later-element-is-refused-for-each-argv-field", function()
  for _, field in {"source", "action", "delete", "actions"} do
    isRefused(rowsRequest({[field] = {"orrery", "a\0b"}}), field)
  end
end)

check.test("flags-missing-key-arg-or-label-are-refused", function()
  isRefused(rowsRequest({flags = {{arg = "--a", label = "A"}}}), "flags")
  isRefused(rowsRequest({flags = {{key = "ctrl+h", label = "A"}}}), "flags")
  isRefused(rowsRequest({flags = {{key = "ctrl+h", arg = "--a"}}}), "flags")
  isRefused(rowsRequest({flags = "ctrl+h"}), "flags")
end)

check.test("a-nul-in-a-flag-arg-is-refused", function()
  isRefused(rowsRequest({flags = {{key = "ctrl+h", arg = "--a\0", label = "A"}}}), "flags")
end)

check.test("a-flag-key-twice-is-refused", function()
  local f = {key = "ctrl+h", arg = "--a", label = "A"}
  isRefused(rowsRequest({flags = {f, f}}), "flags")
end)

check.test("a-flag-key-outside-the-flag-chords-is-refused", function()
  isRefused(rowsRequest({flags = {{key = "ctrl+x", arg = "--a", label = "A"}}}), "flags")
  isRefused(rowsRequest({flags = {{key = "enter", arg = "--a", label = "A"}}}), "flags")
end)

check.test("a-non-boolean-flag-on-is-refused", function()
  isRefused(rowsRequest({flags = {{key = "ctrl+h", arg = "--a", label = "A", on = "yes"}}}), "flags")
end)

check.test("a-nil-flagChords-admits-no-flag", function()
  local merged = request.merge(rowsRequest({flags = {{key = "ctrl+h", arg = "--a", label = "A"}}}), defaults, nil)
  check.eq(merged, nil, "refused")
end)

check.test("a-bad-refresh-is-refused", function()
  isRefused(rowsRequest({refresh = 0}), "refresh")
  isRefused(rowsRequest({refresh = 1.5}), "refresh")
  isRefused(rowsRequest({refresh = "5"}), "refresh")
  isRefused(rowsRequest({refresh = -2}), "refresh")
end)

check.test("paged-is-an-optional-rows-only-boolean", function()
  check.eq(request.merge(rowsRequest({paged = true}), defaults).paged, true)
  check.eq(request.merge(rowsRequest({paged = false}), defaults).paged, false)
  isRefused(rowsRequest({paged = "true"}), "paged")
  isRefused({kind = "window", paged = true}, "paged")
end)

-- orrery's visit-project: the context kind over one project's contexts.
check.test("a-context-request-takes-a-projects-own-source-and-action", function()
  local source = {"/abs/orrery", "--json", "project-contexts", "id-demo"}
  local action = {"/abs/orrery", "visit-project-context", "id-demo"}
  local merged, problem = request.merge(
    {kind = "context", prompt = "Visit demo", source = source, action = action, preview = true},
    defaults
  )
  check.eq(problem, nil, "no problem")
  check.eq(merged, {
    kind = "context",
    prompt = "Visit demo",
    source = source,
    action = action,
    preview = true,
  }, "merged request")
end)

-- visit-project-context takes what is typed as a name and only "@" as an id.
check.test("visit-project-context-is-given-a-typed-digit-name-as-it-stands", function()
  local row = Destinations.creations("3", {}, {"context"})[1]
  check.eq(Destinations.designator(row), "3", "a new name")
  check.eq(Destinations.designator({id = "abc", name = "3"}), "@abc", "a chosen row")
end)

check.test("query rows pass the alternate command through only on compatible requests", function()
  local spec = { kind = "rows", source = { "search" }, action = { "visit" },
    querySource = true, alternate = { "new" } }
  local merged = request.merge(spec, defaults, FLAG_CHORDS)
  check.eq(merged.querySource, true, "source gets query")
  check.eq(merged.alternate, { "new" }, "alternate command")
  spec.paged = true
  check.eq(request.merge(spec, defaults, FLAG_CHORDS), nil, "no page directory mixed into query")
  spec.paged, spec.alternate = nil, "bad"
  check.eq(request.merge(spec, defaults, FLAG_CHORDS), nil, "argv required")
end)

check.test("cancel is a command, on a rows request only", function()
  local merged, problem = request.merge(rowsRequest({cancel = {"gone"}}), defaults)
  check.eq(problem, nil, "no problem")
  check.eq(merged.cancel, {"gone"}, "cancel")
  isRefused(rowsRequest({cancel = "gone"}), "cancel")
  isRefused({kind = "window", cancel = {"gone"}}, "cancel")
end)

check.done("request_test")
