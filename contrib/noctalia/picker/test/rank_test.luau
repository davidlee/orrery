local check = require("../../check")
local rank = require("../lib/rank")

-- Rank.top over items { name, score }; a nil score is no match. The query is unused.
local function text(item)
  return item
end

local function score(_, item)
  return item.score
end

-- 30 items over three score levels, with every third not matching.
local function base()
  local out = {}
  for i = 1, 30 do
    out[i] = { name = i, score = (i % 3 ~= 0) and (i % 3) or nil }
  end
  return out
end

-- The oracle: every match, sorted by score descending then base order.
local function oracle(items)
  local scored = {}
  for index, item in items do
    if item.score then
      table.insert(scored, { item = item, index = index })
    end
  end
  table.sort(scored, function(a, b)
    if a.item.score ~= b.item.score then
      return a.item.score > b.item.score
    end
    return a.index < b.index
  end)
  local out = {}
  for i, s in scored do
    out[i] = s.item
  end
  return out
end

local function names(items)
  local out = {}
  for i, item in items do
    out[i] = item.name
  end
  return out
end

check.test("rank-top-is-the-first-k-of-a-full-stable-sort", function()
  local items = base()
  for _, k in { 1, 7, 12, 19 } do
    local expected = {}
    for i = 1, k do
      expected[i] = oracle(items)[i]
    end
    check.eq(names((rank.top(items, "q", text, score, k))), names(expected))
  end
end)

check.test("rank-top-counts-every-match", function()
  local _, count = rank.top(base(), "q", text, score, 7)
  check.eq(count, 20)
end)

check.test("rank-top-gives-all-matches-ranked-when-fewer-than-k", function()
  local items = base()
  local top, count = rank.top(items, "q", text, score, 50)
  check.eq(names(top), names(oracle(items)))
  check.eq(count, 20)
end)

check.test("rank-top-gives-nothing-for-no-match", function()
  local top, count = rank.top({ { name = 1 }, { name = 2 } }, "q", text, score, 5)
  check.eq(top, {})
  check.eq(count, 0)
end)

check.test("rank-top-keeps-base-order-among-ties-at-the-k-th", function()
  local items = { { name = "a", score = 1 }, { name = "b", score = 1 }, { name = "c", score = 1 } }
  local top = rank.top(items, "q", text, score, 2)
  check.eq(names(top), { "a", "b" })
end)

check.test("rank-batches-agree-with-full-sort-including-ties-across-batches", function()
  local items = {}
  for i = 1, 15001 do
    items[i] = { name = i, score = (i % 7 ~= 0) and (i % 4) or nil }
  end
  local expected = oracle(items)
  for _, size in { 512, 3000 } do
    local state = rank.accumulator()
    for first = 1, #items, size do
      rank.add(state, items, "q", text, score, 80, first, math.min(first + size - 1, #items))
    end
    check.eq(state.count, #expected)
    check.eq(state.items, table.move(expected, 1, 80, 1, {}))
  end
end)

check.done("rank_test")
