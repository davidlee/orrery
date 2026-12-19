-- Leaf module: pure functions, loads nothing, holds no state; the panel
-- supplies lookups in ctx.
local M = {}

-- The views offered for the given items.
function M.served(views, items)
  local out = {}
  local first = items[1]
  for _, view in views do
    if not view.field or first == nil or type(first[view.field]) == "number" then
      table.insert(out, view)
    end
  end
  return out
end

-- The items accepted by the view, sorted by its field when it has one.
function M.apply(view, items, ctx)
  if view == nil then
    return items
  end
  local out = {}
  for _, item in items do
    if not view.keep or view.keep(item, ctx) then
      table.insert(out, item)
    end
  end
  local field = view.field
  if field then
    table.sort(out, function(a, b)
      return a[field] < b[field]
    end)
  end
  return out
end

return M
