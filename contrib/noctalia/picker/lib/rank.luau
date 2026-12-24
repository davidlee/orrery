-- Leaf module: pure functions, loads nothing, holds no state; the panel
-- supplies the text and score functions.
local M = {}

-- The best K of BASE for QUERY, best first, ties in BASE order, and the number
-- of items that match. SCORE(query, text(item)) is a number, or nil for no match.
-- One pass over a sorted window of K, placed by binary search; table.insert's
-- shift runs in C, where a full sort pays noctalia's per-call budget hook on
-- every comparison (DEC-454).
function M.accumulator()
  return { scores = {}, items = {}, count = 0 }
end

-- Visit consecutive ranges in base order, keeping one top-k and count.
function M.add(state, base, query, text, score, k, first, last)
  local scores, out, count = state.scores, state.items, state.count
  for index = first, last do
    local item = base[index]
    local s = score(query, text(item))
    if s then
      count += 1
      local n = #scores
      if n < k or s > scores[n] then
        local lo, hi = 1, n + 1 -- first position whose score is below s
        while lo < hi do
          local mid = (lo + hi) // 2
          if scores[mid] < s then
            hi = mid
          else
            lo = mid + 1
          end
        end
        table.insert(scores, lo, s)
        table.insert(out, lo, item)
        if n == k then
          scores[k + 1], out[k + 1] = nil, nil
        end
      end
    end
  end
  state.count = count
end

function M.top(base, query, text, score, k)
  local state = M.accumulator()
  M.add(state, base, query, text, score, k, 1, #base)
  return state.items, state.count
end

return M
