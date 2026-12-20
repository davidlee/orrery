-- Every key bound at root, in columns under headings. The service opens it with the
-- groups as context:
--   {"groups":[{"heading":"Focus","rows":[{"command":"focus","keys":["Super+← → ↑ ↓"]}]}]}

local Columns = require("./lib/columns.luau")

local COLUMNS = 4
local COLUMN_PX = 465
local COLUMN_GAP = 24
local WIDE_SPAN = 2 -- the columns a wide group takes
local KEYS_PX = 245
local KEYS_GAP = 10
local CHAR_PX = 7.8 -- a command's character, on average: a plugin cannot measure text
local ROW_PX = 24
local FONT = 15

local function line(keys, command)
  return ui.row({ gap = KEYS_GAP, align = "center", height = ROW_PX }, {
    ui.row({ width = KEYS_PX }, { ui.label({ text = keys, maxLines = 1, fontSize = FONT, fontWeight = "bold" }) }),
    ui.label({ text = command, flexGrow = 1, maxLines = 1, fontSize = FONT, color = "on_surface_variant" }),
  })
end

local function groupLines(group)
  local out = {
    ui.row({ height = ROW_PX * Columns.HEADING_LINES, align = "end" }, {
      ui.label({ text = group.heading, fontSize = FONT + 1, fontWeight = "bold", color = "primary" }),
    }),
  }
  for _, row in ipairs(group.rows) do
    for index, keys in ipairs(row.keys) do
      table.insert(out, line(keys, index == 1 and row.command or ""))
    end
  end
  return ui.column({ gap = 0, align = "stretch" }, out)
end

-- GROUPS one under the other, SPAN columns wide.
local function stack(groups, span)
  local out = {}
  for _, group in ipairs(groups) do
    table.insert(out, groupLines(group))
  end
  return ui.column({ gap = 0, align = "stretch", width = span * COLUMN_PX + (span - 1) * COLUMN_GAP }, out)
end

local function sideBySide(children)
  return ui.row({ gap = COLUMN_GAP, align = "start" }, children)
end

function onOpen(context)
  local help, err = noctalia.json.decode(context or "")
  if type(help) ~= "table" or not help.groups then
    panel.render(ui.label({ text = "bad request: " .. tostring(err or context), color = "error" }))
    return
  end
  local limit = math.floor((COLUMN_PX - KEYS_PX - KEYS_GAP) / CHAR_PX)
  local layout = Columns.arrange(help.groups, COLUMNS, WIDE_SPAN, limit)
  local full, short = {}, {}
  for index, groups in ipairs(layout.columns) do
    local above = #layout.wide > 0 and index > COLUMNS - WIDE_SPAN
    table.insert(above and short or full, stack(groups, 1))
  end
  if #layout.wide > 0 then
    table.insert(full, ui.column({ gap = 0, align = "start" }, { sideBySide(short), stack(layout.wide, WIDE_SPAN) }))
  end
  panel.render(ui.column({ padding = 16 }, { sideBySide(full) }))
end
