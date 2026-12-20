--!strict
--[[
  LabUi · Planet Generator
  Panel de pruebas (dev)

  Palette, fonts, number format and small UI builders shared by the test panel (PlanetLab) and the
  planet sheet (PlanetSheet). They follow the UI rules (doc 02: palette, Inconsolata,
  1,234.5 number format, minus sign).
]]

local LabUi = {}

-- ── Palette and fonts (doc 02) ──
LabUi.COLOR = table.freeze({
  window = Color3.fromHex("111111"),
  panel = Color3.fromHex("161616"),
  panelHover = Color3.fromHex("1E1E1E"),
  box = Color3.fromHex("282828"),
  outline = Color3.fromHex("3C3C3C"),
  text = Color3.fromHex("A2A2A2"),
  bold = Color3.fromHex("C8C8C8"),
  title = Color3.fromHex("DADADA"),
  dim = Color3.fromHex("7C7C7C"),
  label = Color3.fromHex("8A8A8A"),
  green = Color3.fromHex("64C864"),
  greenBack = Color3.fromHex("192319"),
  greenBorder = Color3.fromHex("3C963C"),
  yellow = Color3.fromHex("DCC850"),
})
LabUi.HEX = table.freeze({
  green = "64C864",
  red = "EE4444",
  yellow = "DCC850",
  title = "DADADA",
  bold = "C8C8C8",
  dim = "7C7C7C",
})

local FONT_FAMILY = "rbxasset://fonts/families/Inconsolata.json"
LabUi.FONT_REGULAR = Font.new(FONT_FAMILY, Enum.FontWeight.Regular)
LabUi.FONT_MEDIUM = Font.new(FONT_FAMILY, Enum.FontWeight.Medium)
LabUi.FONT_BOLD = Font.new(FONT_FAMILY, Enum.FontWeight.Bold)

local COLOR = LabUi.COLOR
local FONT_MEDIUM = LabUi.FONT_MEDIUM

-- ── Text helpers ──
LabUi.MINUS = "−"

local function groupThousands(digits: string): string
  local out = digits
  while true do
    local replaced, count = string.gsub(out, "^(%d+)(%d%d%d)", "%1,%2")
    out = replaced
    if count == 0 then
      break
    end
  end
  return out
end

function LabUi.formatNumber(value: number, decimals: number?): string
  local text = string.format("%." .. tostring(decimals or 0) .. "f", math.abs(value))
  local whole, rest = string.match(text, "^(%d+)(.*)$")
  local result = groupThousands(whole or text) .. (rest or "")
  if value < 0 and tonumber(text) ~= 0 then
    result = LabUi.MINUS .. result
  end
  return result
end

function LabUi.formatSigned(value: number, decimals: number?): string
  local text = LabUi.formatNumber(value, decimals)
  if value >= 0 then
    return "+" .. text
  end
  return text
end

-- Number typed by a person: accepts the minus sign, a comma as decimal mark when there is no
-- point ("0,5") and thousands commas when there is one ("1,234.5"). Nil when it is not a number.
function LabUi.parseNumber(text: string): number?
  local cleaned = string.gsub(string.gsub(text, "%s", ""), LabUi.MINUS, "-")
  if string.find(cleaned, ".", 1, true) then
    cleaned = string.gsub(cleaned, ",", "")
  else
    cleaned = string.gsub(cleaned, ",", ".")
  end
  local value = tonumber(cleaned)
  if value == nil or value ~= value or value == math.huge or value == -math.huge then
    return nil
  end
  return value
end

function LabUi.escapeRich(text: string): string
  return (string.gsub(text, "[<>&\"']", {
    ["<"] = "&lt;",
    [">"] = "&gt;",
    ["&"] = "&amp;",
    ['"'] = "&quot;",
    ["'"] = "&apos;",
  }))
end

function LabUi.paint(hex: string, text: string): string
  return string.format('<font color="#%s">%s</font>', hex, text)
end

-- ── UI helpers ──
function LabUi.make(className: string, props: { [string]: any }): any
  local instance = Instance.new(className)
  for key, value in props do
    if key ~= "Parent" then
      (instance :: any)[key] = value
    end
  end
  if props.Parent then
    instance.Parent = props.Parent
  end
  return instance
end

local make = LabUi.make

function LabUi.addStroke(parent: GuiObject, color: Color3): UIStroke
  return make("UIStroke", {
    Color = color,
    Thickness = 1,
    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    Parent = parent,
  })
end

local addStroke = LabUi.addStroke

function LabUi.setButtonEnabled(button: TextButton, enabled: boolean)
  button:SetAttribute("Enabled", enabled)
  button.Active = enabled
  local primary = button:GetAttribute("Primary") == true
  if enabled then
    button.TextColor3 = if primary then COLOR.green else COLOR.bold
  else
    button.TextColor3 = COLOR.dim
  end
end

function LabUi.makeButton(
  parent: Instance,
  text: string,
  size: UDim2,
  primary: boolean,
  order: number,
  onClick: () -> ()
): TextButton
  local base = if primary then COLOR.greenBack else COLOR.panel
  local button: TextButton = make("TextButton", {
    Name = text,
    Text = text,
    Size = size,
    LayoutOrder = order,
    FontFace = FONT_MEDIUM,
    TextSize = 14,
    TextColor3 = if primary then COLOR.green else COLOR.bold,
    BackgroundColor3 = base,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Parent = parent,
  })
  button:SetAttribute("Primary", primary)
  button:SetAttribute("Enabled", true)
  addStroke(button, if primary then COLOR.greenBorder else COLOR.outline)
  button.MouseEnter:Connect(function()
    if button:GetAttribute("Enabled") == true then
      button.BackgroundColor3 = if primary then base:Lerp(COLOR.green, 0.12) else COLOR.panelHover
    end
  end)
  button.MouseLeave:Connect(function()
    button.BackgroundColor3 = base
  end)
  button.Activated:Connect(function()
    if button:GetAttribute("Enabled") == true then
      onClick()
    end
  end)
  return button
end

function LabUi.makeRow(parent: Instance, order: number, height: number): Frame
  local row: Frame = make("Frame", {
    Name = "Row" .. order,
    Size = UDim2.new(1, 0, 0, height),
    BackgroundTransparency = 1,
    LayoutOrder = order,
    Parent = parent,
  })
  make("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = row,
  })
  return row
end

function LabUi.makeText(parent: Instance, order: number, text: string, font: Font, size: number, color: Color3): TextLabel
  return make("TextLabel", {
    Name = "Text" .. order,
    Text = text,
    FontFace = font,
    TextSize = size,
    TextColor3 = color,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true,
    RichText = true,
    BackgroundTransparency = 1,
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    LayoutOrder = order,
    Parent = parent,
  })
end

-- Row of buttons where exactly one is selected. Returns a function that selects by index.
function LabUi.makeToggleRow(
  parent: Instance,
  order: number,
  labels: { string },
  selected: number,
  onSelect: (number) -> ()
): (number) -> ()
  local row = LabUi.makeRow(parent, order, 28)
  local count = #labels
  local buttons: { TextButton } = {}
  local function paintSelection(index: number)
    for i, button in buttons do
      local on = i == index
      button.BackgroundColor3 = if on then COLOR.box else COLOR.panel
      button.TextColor3 = if on then COLOR.title else COLOR.text
      local stroke = button:FindFirstChildOfClass("UIStroke")
      if stroke then
        stroke.Color = if on then COLOR.bold else COLOR.outline
      end
    end
  end
  for i, label in labels do
    local button: TextButton = make("TextButton", {
      Name = label,
      Text = label,
      Size = UDim2.new(1 / count, -6 * (count - 1) / count, 1, 0),
      LayoutOrder = i,
      FontFace = FONT_MEDIUM,
      TextSize = 13,
      BorderSizePixel = 0,
      AutoButtonColor = false,
      Parent = row,
    })
    addStroke(button, COLOR.outline)
    button.Activated:Connect(function()
      paintSelection(i)
      onSelect(i)
    end)
    buttons[i] = button
  end
  paintSelection(selected)
  return paintSelection
end

return table.freeze(LabUi)
