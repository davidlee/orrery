-- Leaf module: pure functions, loads nothing, holds no state; the panel
-- supplies defaults from its own table.
local M = {}

local function str(v)
  if type(v) == "string" and v ~= "" then
    return v
  end
  return nil
end

local function isStringArray(t)
  if type(t) ~= "table" then
    return false
  end
  local n = #t
  local count = 0
  for k, v in t do
    if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 or type(v) ~= "string" then
      return false
    end
    count += 1
  end
  return count == n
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
function M.merge(decoded, defaults)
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
    preview = pick(decoded.preview, base.preview),
  }
  if not isStringArray(merged.source) then
    return refuse("source is not an array of strings")
  end
  if not isStringArray(merged.action) then
    return refuse("action is not an array of strings")
  end
  if merged.delete ~= nil and not isStringArray(merged.delete) then
    return refuse("delete is not an array of strings")
  end
  if merged.preview ~= nil and type(merged.preview) ~= "boolean" then
    return refuse("preview is not a boolean")
  end
  return merged
end

return M
