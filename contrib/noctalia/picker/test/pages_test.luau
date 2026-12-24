local check = require("../../check")
local Pages = require("../lib/pages")
local Rows = require("../lib/rows")
local Request = require("../lib/request")
local Flow = require("../lib/flow")

local dir = "/tmp/orrery-picker.aBc123"
local argv = { "list", "a root", "hidden" }

-- Explicitly deliver each command and read callback, as the host would.
local function fixture(before, source)
  local f = { calls = {}, queue = {}, active = true, delivered = 0, done = 0 }
  local host = {
    runAsync = function(args, cb)
      table.insert(f.calls, args)
      if cb then table.insert(f.queue, cb) end
      return true
    end,
    readFileAsync = function(path, cb)
      table.insert(f.calls, path)
      table.insert(f.queue, cb)
      return true
    end,
    json = { decode = function(raw)
      return f.decoded[raw], "invalid JSON"
    end },
  }
  f.decoded = { ["[a]"] = { {id = "a", title = "A"} }, ["[b]"] = { {id = "b"}, {id = "a"} } }
  function f.reply(...)
    local callback = table.remove(f.queue, 1)
    callback(...)
  end
  function f.success(stdout)
    f.reply({exitCode = 0, stdout = stdout})
  end
  Pages.fetch(host, Rows, source or argv, before, function() return f.active end, function(value, problem)
    f.value, f.problem = value, problem
    f.delivered += 1
  end, function() f.done += 1 end)
  return f
end

local function manifest(f, count)
  f.success(dir .. "\n")
  f.success(tostring(count) .. "\n")
end

local function cleaned(f)
  check.eq(f.calls[#f.calls], { "rm", "-rf", "--", dir })
  check.eq(f.done, 1)
  check.eq(#f.queue, 0)
end

check.test("pages-append-in-order-and-deduplicate-across-boundaries", function()
  local f = fixture()
  manifest(f, 2)
  check.eq(f.calls[2], { "list", "a root", "hidden", dir })
  check.eq(f.calls[3], dir .. "/1.json")
  f.reply("[a]")
  check.eq(f.delivered, 0, "no prefix published")
  check.eq(f.calls[4], dir .. "/2.json")
  f.reply("[b]")
  check.eq(f.value, { {id = "a", title = "A"}, {id = "b"}, {id = "a", inactive = true, tag = "duplicate id"} })
  check.eq(f.delivered, 1)
  cleaned(f)
end)

check.test("pages-reuse-identical-snapshot-but-not-a-shorter-one", function()
  local before = { {id = "a", title = "A"}, {id = "b"}, {id = "a", inactive = true, tag = "duplicate id"} }
  local f = fixture(before)
  manifest(f, 2)
  f.reply("[a]")
  f.reply("[b]")
  check.eq(f.value == before, true)
  cleaned(f)
  f = fixture(before)
  manifest(f, 1)
  f.reply("[a]")
  check.eq(f.value, {before[1]})
  check.eq(f.value == before, false)
  cleaned(f)
end)

check.test("pages-no-partial-result-on-read-or-decode-failure", function()
  for _, raw in { false, "[invalid]", "{}" } do
    local f = fixture()
    manifest(f, 2)
    f.reply("[a]")
    f.reply(raw or nil, "missing")
    check.eq(f.value, nil)
    check.eq(string.find(f.problem, "page 2", 1, true) ~= nil, true)
    cleaned(f)
  end
end)

check.test("pages-reject-oversized-page-and-manifest", function()
  local f = fixture()
  manifest(f, 1)
  f.reply(string.rep("a", 256 * 1024 + 1))
  check.eq(f.problem, "page 1: too large")
  cleaned(f)
  f = fixture()
  manifest(f, "not a count")
  check.eq(f.problem, "bad page count")
  cleaned(f)
end)

check.test("pages-zero-is-a-successful-empty-snapshot", function()
  local f = fixture({{id = "a"}})
  manifest(f, 0)
  check.eq(f.value, {})
  check.eq(f.problem, nil)
  cleaned(f)
end)

check.test("pages-superseded-load-cleans-up-without-delivering", function()
  for stage = 1, 3 do
    local f = fixture()
    if stage == 1 then
      f.active = false
      f.success(dir .. "\n")
    elseif stage == 2 then
      f.success(dir .. "\n")
      f.active = false
      f.success("2")
    else
      manifest(f, 2)
      f.active = false
      f.reply("[a]")
    end
    check.eq(f.delivered, 0)
    cleaned(f)
  end
end)

check.test("pages-discard-produced-files-on-command-failure", function()
  local f = fixture()
  f.success(dir .. "\n")
  f.reply({exitCode = 1, stderr = "producer failed"})
  check.eq(f.problem, "producer failed")
  check.eq(f.value, nil)
  cleaned(f)
end)

-- The request the window manager's find-project-file sends (SL-053).
check.test("pages-a-file-picker-request-is-fetched-with-its-hidden-flag", function()
  local request = Request.merge({
    kind = "rows", prompt = "demo", paged = true,
    source = { "/bin/orrery-project-files", "/src/demo" },
    action = { "/bin/orrery", "act-on-file", "/src/demo" },
    actions = { "/bin/orrery", "--json", "file-actions" },
    flags = { { key = "ctrl+h", arg = "hidden", label = "hidden", on = true } },
  }, { rows = { prompt = "Pick" } }, { "ctrl+h" })
  check.eq(request.paged, true)
  local _, effects = Flow.open(request)
  local f = fixture(nil, effects[1].argv)
  manifest(f, 2)
  check.eq(f.calls[2], { "/bin/orrery-project-files", "/src/demo", "hidden", dir })
  f.reply("[a]")
  f.reply("[b]")
  check.eq(#f.value, 3)
  check.eq(f.problem, nil)
  cleaned(f)
end)

check.done("pages_test")
