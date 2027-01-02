-- Bar widget: a badge while passthrough is on, when every key goes to the window and
-- orrery looks dead. Hidden otherwise. The service (follow.luau) says which.

local function badge()
  local children = { ui.glyph({ name = "keyboard-off", color = "on_error" }) }
  if not barWidget.isVertical() then
    table.insert(children, ui.label({ text = "PASSTHROUGH", fontWeight = "bold", color = "on_error" }))
  end
  return ui.row({ gap = 6, paddingH = 8, align = "center", fill = "error", radius = 6 }, children)
end

local function show(on)
  if on then
    barWidget.render(badge())
  end
  barWidget.setVisible(on == true)
end

barWidget.setTooltip("orrery: passthrough is on, and every key goes to the window")
noctalia.state.watch("passthrough", show)
-- a bar can come up after the service has spoken
show(noctalia.state.get("passthrough"))
