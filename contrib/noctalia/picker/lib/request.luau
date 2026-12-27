-- Leaf module: pure functions, loads nothing, holds no state; the panel
-- supplies defaults from its own table.
local M = {}

local function str(v)
  if type(v) == "string" and v ~= "" then
    return v
  end
  return nil
end

local function isArray(t)
  if type(t) ~= "table" then
    return false
  end
  local n = #t
  local count = 0
  for k in t do
    if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then
      return false
    end
    count += 1
  end
  return count == n
end

local function isArg(v)
  return type(v) == "string" and not string.find(v, "\0", 1, true)
end

-- A non-empty argv whose executable is named and whose elements carry no NUL.
local function isCommand(t)
  if not isArray(t) or #t == 0 or t[1] == "" then
    return false
  end
  for _, v in t do
    if not isArg(v) then
      return false
    end
  end
  return true
end

local function isFlag(f, chords, seen)
  if type(f) ~= "table" then
    return false
  end
  local key = str(f.key)
  if not (key and str(f.label) and str(f.arg) and isArg(f.arg)) or seen[key] then
    return false
  end
  if f.on ~= nil and type(f.on) ~= "boolean" then
    return false
  end
  seen[key] = true
  return table.find(chords, key) ~= nil
end

-- Fresh flag tables, or nil when the list is not a valid flag array.
local function mergeFlags(flags, chords)
  if not isArray(flags) then
    return nil
  end
  local seen = {}
  local out = {}
  for i, f in flags do
    if not isFlag(f, chords, seen) then
      return nil
    end
    out[i] = {key = f.key, arg = f.arg, label = f.label, on = f.on == true}
  end
  return out
end

local function pick(value, default)
  if value ~= nil then
    return value
  end
  return default
end

local function refuse(what)
  return nil, "bad request: " .. what
end

-- The request merged over its kind's defaults, or nil and a problem string.
-- flagChords lists the chords a flag may claim; nil admits none.
function M.merge(decoded, defaults, flagChords)
  if type(decoded) ~= "table" then
    return refuse("request is not a table")
  end
  local kind = str(decoded.kind)
  local base = kind and defaults[kind] or nil
  if type(base) ~= "table" then
    return refuse("unknown kind")
  end
  local merged = {
    kind = kind,
    prompt = str(decoded.prompt) or str(base.prompt),
    source = pick(decoded.source, base.source),
    action = pick(decoded.action, base.action),
    delete = pick(decoded.delete, base.delete),
    cancel = decoded.cancel,
    actions = decoded.actions,
    preview = pick(decoded.preview, base.preview),
    refresh = decoded.refresh,
    paged = decoded.paged,
    querySource = decoded.querySource,
    alternate = decoded.alternate,
  }
  for _, field in {"source", "action"} do
    if not isCommand(merged[field]) then
      return refuse(field .. " is not a command")
    end
  end
  for _, field in {"delete", "actions", "alternate", "cancel"} do
    if merged[field] ~= nil and not isCommand(merged[field]) then
      return refuse(field .. " is not a command")
    end
  end
  if merged.querySource ~= nil and (kind ~= "rows" or type(merged.querySource) ~= "boolean"
      or merged.paged or merged.refresh or merged.actions or merged.delete or decoded.flags) then
    return refuse("querySource requires simple rows")
  end
  if merged.alternate and (kind ~= "rows" or merged.actions) then
    return refuse("alternate requires a direct rows action")
  end
  if merged.cancel and kind ~= "rows" then
    return refuse("cancel requires rows")
  end
  if decoded.flags ~= nil then
    merged.flags = mergeFlags(decoded.flags, flagChords or {})
    if not merged.flags then
      return refuse("flags is not an array of {key, arg, label, on?} on free chords")
    end
  end
  if merged.paged ~= nil and (kind ~= "rows" or type(merged.paged) ~= "boolean") then
    return refuse("paged must be a boolean on a rows request")
  end
  local r = merged.refresh
  if r ~= nil and not (type(r) == "number" and r >= 1 and r % 1 == 0) then
    return refuse("refresh is not a whole number of seconds, 1 or more")
  end
  if merged.preview ~= nil then
    if kind == "rows" then
      if merged.preview ~= false and not isCommand(merged.preview) then
        return refuse("preview is not a command")
      end
    elseif type(merged.preview) ~= "boolean" then
      return refuse("preview is not a boolean")
    end
  end
  return merged
end

return M
