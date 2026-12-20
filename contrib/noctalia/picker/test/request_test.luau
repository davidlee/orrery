local check = require("../../check")
local request = require("../lib/request")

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
}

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

local function isRefused(decoded)
  local merged, problem = request.merge(decoded, defaults)
  check.eq(merged, nil, "merged is nil")
  check.eq(type(problem), "string", "problem is a string")
  check.eq(string.sub(problem, 1, 13), "bad request: ", "problem prefix")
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
  isRefused({kind = "window", source = "orrery --json windows"})
end)

check.test("a-source-with-a-non-string-element-is-refused", function()
  isRefused({kind = "window", source = {"orrery", 1}})
end)

check.test("a-source-with-gap-keys-or-map-keys-is-refused", function()
  isRefused({kind = "window", source = {[1] = "orrery", [3] = "--json"}})
  isRefused({kind = "window", source = {cmd = "orrery"}})
end)

check.test("an-action-that-is-not-an-array-of-strings-is-refused", function()
  isRefused({kind = "window", action = "orrery attach-window"})
  isRefused({kind = "window", action = {"orrery", false}})
end)

check.test("an-unknown-kind-is-refused", function()
  isRefused({kind = "bogus"})
  isRefused({})
  isRefused({kind = 5})
end)

check.test("a-non-table-request-is-refused", function()
  isRefused("window")
  isRefused(42)
  isRefused(nil)
  isRefused(true)
end)

check.test("a-non-boolean-preview-is-refused", function()
  isRefused({kind = "window", preview = "yes"})
  isRefused({kind = "window", preview = 1})
end)

check.test("a-non-array-delete-is-refused", function()
  isRefused({kind = "window", delete = "orrery detach-window"})
  isRefused({kind = "window", delete = {"orrery", 5}})
  isRefused({kind = "window", delete = {orrery = "detach-window"}})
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

check.done("request_test")
