-- Leaf module: pure functions, loads nothing, holds no state; the panel
-- supplies everything through arguments.
local M = {}

local function textOf(v)
  if type(v) == "string" and v ~= "" then
    return v
  end
  return ""
end

-- The linked items without the context line; each item points at its parent.
function M.link(items)
  local out = {}
  local path = {}
  for _, item in items do
    if item.kind ~= "context" then
      item.parent = path[item.depth]
      path[item.depth + 1] = item
      table.insert(out, item)
    end
  end
  return out
end

-- Whether the item can have rows under it: a container, or an embed, which
-- stands for the root of the context it shows.
function M.holdsRows(item)
  return item.kind == "container" or item.kind == "embed"
end

-- Whether the item or any ancestor is minimised.
function M.hiddenByMinimised(item)
  local cur = item
  while cur do
    if cur.minimised == true then
      return true
    end
    cur = cur.parent
  end
  return false
end

-- Whether any ancestor of the item is collapsed.
function M.folded(item, collapsed)
  local cur = item.parent
  while cur do
    if collapsed[cur.id] == true then
      return true
    end
    cur = cur.parent
  end
  return false
end

-- The searchable text of a window (title and app id), an embed (its context's
-- name) or a container (rule).
function M.text(item)
  if item.kind == "window" then
    return textOf(item.title) .. " " .. textOf(item.app_id)
  elseif item.kind == "embed" then
    return textOf(item.name)
  end
  return textOf(item.rule)
end

-- The linked items shown for the query and collapse state, in tree order.
function M.visibleRows(items, query, collapsed, score)
  if query == "" then
    local out = {}
    for _, item in items do
      if not M.folded(item, collapsed) then
        table.insert(out, item)
      end
    end
    return out
  end
  local keep = {}
  for _, item in items do
    if score(query, M.text(item)) then
      local cur = item
      while cur do
        keep[cur] = true
        cur = cur.parent
      end
    end
  end
  local out = {}
  for _, item in items do
    if keep[item] then
      table.insert(out, item)
    end
  end
  return out
end

-- The index of the row selected on open, or nil when there is none.
function M.first(rows, query)
  for i, item in rows do
    if item.kind == "window" and (query ~= "" or item.focused == true) then
      return i
    end
  end
  return nil
end

return M
