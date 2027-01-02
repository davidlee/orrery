-- Bar widget: the icon of the focused container's layout, or, while passthrough is on
-- and orrery looks dead, a badge in its place. Hidden when there is neither. The service
-- (follow.luau) says which.

local ICON = 16

local function badge()
  local children = { ui.glyph({ name = "keyboard-off", color = "on_error" }) }
  if not barWidget.isVertical() then
    table.insert(children, ui.label({ text = "PASSTHROUGH", fontWeight = "bold", color = "on_error" }))
  end
  return ui.row({ gap = 6, paddingH = 8, align = "center", fill = "error", radius = 6 }, children)
end

-- The path of the icon of RULE, a layout rule's name, or nil: a rule of the user's own
-- has none. `just layout-icons` writes the files.
local function iconPath(rule)
  local path = rule and noctalia.pluginDir() .. "/icons/" .. rule .. ".svg"
  return path and noctalia.fileExists(path) and path or nil
end

local function show()
  local rule = noctalia.state.get("layout")
  local icon = iconPath(rule)
  if noctalia.state.get("passthrough") then
    barWidget.setTooltip("orrery: passthrough is on, and every key goes to the window")
    barWidget.render(badge())
    barWidget.setVisible(true)
  elseif icon then
    barWidget.setTooltip("orrery: " .. rule)
    barWidget.render(ui.image({ path = icon, width = ICON, height = ICON, colorize = true }))
    barWidget.setVisible(true)
  else
    barWidget.setVisible(false)
  end
end

noctalia.state.watch("passthrough", show)
noctalia.state.watch("layout", show)
-- a bar can come up after the service has spoken
show()
