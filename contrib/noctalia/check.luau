-- Hand-rolled test helpers for the plugins' pure modules.
local M = {}

local passed, failed = 0, 0

local function render(v, seen)
  local t = type(v)
  if t == "string" then
    return string.format("%q", v)
  elseif t ~= "table" then
    return tostring(v)
  end
  seen = seen or {}
  if seen[v] then
    return "{...}"
  end
  seen[v] = true
  local keys = {}
  for k in v do
    table.insert(keys, k)
  end
  local seq = true
  for _, k in keys do
    if type(k) ~= "number" or k % 1 ~= 0 or k < 1 or k > #keys then
      seq = false
      break
    end
  end
  local parts = {}
  if seq then
    for i = 1, #keys do
      parts[i] = render(v[i], seen)
    end
  else
    table.sort(keys, function(a, b)
      return render(a) < render(b)
    end)
    for _, k in keys do
      table.insert(parts, render(k) .. " = " .. render(v[k], seen))
    end
  end
  seen[v] = nil
  return "{" .. table.concat(parts, ", ") .. "}"
end

local function equal(a, b)
  if type(a) ~= type(b) then
    return false
  end
  if type(a) ~= "table" then
    return a == b
  end
  for k, av in a do
    if not equal(av, b[k]) then
      return false
    end
  end
  for k in b do
    if a[k] == nil then
      return false
    end
  end
  return true
end

function M.test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    passed += 1
    print("ok   " .. name)
  else
    failed += 1
    print("FAIL " .. name .. ": " .. tostring(err))
  end
end

function M.eq(actual, expected, what)
  if equal(actual, expected) then
    return
  end
  error(string.format(
    "%s\n  actual:   %s\n  expected: %s",
    what or "values differ",
    render(actual),
    render(expected)
  ), 0)
end

function M.done(file)
  print(string.format("%s: %d passed, %d failed", file, passed, failed))
  local n = failed
  passed, failed = 0, 0
  if n > 0 then
    error(string.format("%s: %d failed", file, n), 0)
  end
end

return M
