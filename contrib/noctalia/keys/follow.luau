-- Follows the keymap orrery's keys go to and the container that holds the focus. Tells the
-- bar widget (bar.luau) whether the keymap is passthrough, and the container's layout.
-- Shows the keymap's help: the mode panel for a mode, the root panel for root-keys-mode,
-- and none at root or in a quiet mode.
-- The panels are messaged one at a time, so a quick change of mode cannot
-- leave the wrong one up.

local Binds = require("./lib/binds.luau")
local Help = require("./lib/help.luau")

local PLUGIN = "orrery/keys:"

local shown = nil -- the panel that is up
local lastError = nil

-- Run ARGV, then call DONE with the result, also when it cannot start.
local function run(argv, done)
  if not noctalia.runAsync(argv, done) then
    done({ exitCode = -1, stdout = "", stderr = "cannot run " .. argv[1] })
  end
end

local function hide(done)
  if not shown then
    done()
    return
  end
  local panel = shown
  shown = nil
  run({ "noctalia", "msg", "panel-close", PLUGIN .. panel }, done)
end

local function open(help, items, done)
  local context
  if help.panel == "root" then
    context = { groups = Binds.groups(items) }
  else
    context = { keymap = help.keymap, rows = Binds.rows(items) }
  end
  shown = help.panel
  run({ "noctalia", "msg", "panel-open", PLUGIN .. help.panel, noctalia.json.encode(context) }, done)
end

-- Call DONE with the binds of the keymap NAME, or nil when orrery does not say.
local function fetchBinds(name, done)
  run({ "orrery", "--json", "keymap", name }, function(result)
    local items = result.exitCode == 0 and noctalia.json.decode(result.stdout)
    if type(items) ~= "table" then
      noctalia.log("orrery/keys: no binds for " .. name .. ": " .. tostring(result.stderr))
      items = nil
    end
    done(items)
  end)
end

-- Show HELP, or close the panel when it is nil, then call DONE.
local function show(help, done)
  if not help then
    hide(done)
    return
  end
  fetchBinds(help.query, function(items)
    if items then
      open(help, items, done)
    else
      hide(done)
    end
  end)
end

local want = Help.latest(show)

local function onLine(line)
  local event = noctalia.json.decode(line)
  if type(event) ~= "table" then
    return -- blank, or cut short
  end
  if event.err and event.err ~= lastError then
    noctalia.log("orrery/keys: " .. tostring(event.err) .. ": " .. tostring(event.message))
  end
  lastError = event.err or lastError
  if Help.tellsOf(event, "focused_container") then
    noctalia.state.set("layout", Help.layout(event))
  end
  if Help.tellsOf(event, "keymap") then
    noctalia.state.set("passthrough", Help.passthrough(event))
    want(Help.wanted(event, noctalia.getConfig("quiet_modes") or {}))
  end
end

function onExit()
  hide(function() end)
end

noctalia.runStream("exec '" .. noctalia.pluginDir() .. "/follow'", onLine)
