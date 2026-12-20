-- Leaf module: pure functions, loads nothing. Where the root panel puts its groups,
-- each { heading, rows }, a row { command, keys }, with a line for each key label.
local M = {}

M.HEADING_LINES = 2 -- a heading and the space above it

-- The lines GROUP takes.
local function lines(group)
  local count = M.HEADING_LINES
  for _, row in ipairs(group.rows) do
    count = count + math.max(1, #row.keys)
  end
  return count
end

-- Whether GROUP has a command longer than LIMIT characters.
local function isWide(group, limit)
  for _, row in ipairs(group.rows) do
    if (utf8.len(row.command) or #row.command) > limit then
      return true
    end
  end
  return false
end

-- GROUPS in order, split over #RESERVED columns that end at about the same line,
-- each with RESERVED[i] lines kept free below it. A group is never split.
local function balance(groups, reserved)
  local left = 0
  for _, group in ipairs(groups) do
    left = left + lines(group)
  end
  for _, size in ipairs(reserved) do
    left = left + size
  end
  local result, column, used = {}, {}, reserved[1]
  left = left - used
  for _, group in ipairs(groups) do
    local size = lines(group)
    local share = (used + left) / (#reserved - #result)
    if #column > 0 and #result < #reserved - 1 and used + size / 2 > share then
      table.insert(result, column)
      column, used = {}, reserved[#result + 1]
      left = left - used
    end
    table.insert(column, group)
    used, left = used + size, left - size
  end
  table.insert(result, column)
  while #result < #reserved do
    table.insert(result, {})
  end
  return result
end

-- GROUPS arranged in COUNT columns: { columns, wide }. WIDE has the groups with a
-- command longer than LIMIT characters, which go below the last SPAN columns, as
-- wide as those together; the other groups are balanced around them.
function M.arrange(groups, count, span, limit)
  local narrow, wide, wideLines = {}, {}, 0
  for _, group in ipairs(groups) do
    if isWide(group, limit) then
      table.insert(wide, group)
      wideLines = wideLines + lines(group)
    else
      table.insert(narrow, group)
    end
  end
  local reserved = {}
  for index = 1, count do
    reserved[index] = index > count - span and wideLines or 0
  end
  return { columns = balance(narrow, reserved), wide = wide }
end

return M
