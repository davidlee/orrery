-- The keys of the mode that is up. The service opens it with the rows as context:
--   {"keymap":{"name":"resize-mode","exit":"sticky","cancel":["Escape"],"doc":"…"},
--    "rows":[{"keys":["← h"],"command":"grow-left","summary":"…"}]}

local KEYS_PX = 300
local COMMAND_PX = 170

local function str(value)
  return type(value) == "string" and value or ""
end

-- A label in a column of fixed width: a label ignores its own width.
local function cell(px, props)
  return ui.row({ width = px }, { ui.label(props) })
end

local function line(row)
  return ui.row({ gap = 12, align = "center", height = 22 }, {
    cell(KEYS_PX, { text = table.concat(row.keys, "  "), maxLines = 1, fontWeight = "bold" }),
    cell(COMMAND_PX, { text = row.command, maxLines = 1, color = "primary" }),
    ui.label({ text = row.summary, flexGrow = 1, maxLines = 1, fontSize = 11, color = "on_surface_variant" }),
  })
end

local function header(keymap)
  local cancel = keymap.cancel or {}
  return ui.row({ gap = 8, align = "center" }, {
    ui.label({ text = str(keymap.name), fontSize = 15, fontWeight = "bold" }),
    ui.label({ text = str(keymap.exit), fontSize = 11, color = "on_surface_variant" }),
    ui.label({ text = str(keymap.doc), maxLines = 1, fontSize = 12 }),
    ui.label({
      text = #cancel > 0 and "leave: " .. table.concat(cancel, "  ") or "",
      flexGrow = 1,
      textAlign = "end",
      maxLines = 1,
      fontSize = 11,
      color = "on_surface_variant",
    }),
  })
end

function onOpen(context)
  local help, err = noctalia.json.decode(context or "")
  if type(help) ~= "table" or not help.keymap then
    panel.render(ui.label({ text = "bad request: " .. tostring(err or context), color = "error" }))
    return
  end
  local rows = {}
  for _, row in ipairs(help.rows or {}) do
    table.insert(rows, line(row))
  end
  panel.render(ui.column({ padding = 12, gap = 6, align = "stretch" }, {
    header(help.keymap),
    ui.column({ gap = 2, align = "stretch" }, rows),
  }))
end
