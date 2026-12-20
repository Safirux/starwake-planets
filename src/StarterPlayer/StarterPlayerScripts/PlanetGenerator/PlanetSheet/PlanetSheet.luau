--!strict
--[[
  PlanetSheet · Planet Generator
  Panel de pruebas (dev)

  "Ficha del planeta": the window beside the test panel with every setting of the planet record
  (Phase 4, approved on 21 and 22 nov). Each part of Phase 4 adds its group; 4a.1 brings
  "Relieve", 4a.2 its "Montañas" settings, 4a.3 "Colinas", "Mesetas" and "Dunas", 4a.4
  "Cráteres" and "Cañones", 4b.1 the "Clima" group, 4b.2 the "Biomas" group, 4b.3 its "Nieve",
  "Playas" and "Sombras" settings and 4c.2 its "Materiales": the patches and, for each of the 14
  surfaces, a list of materials typed as names separated by commas (short names such as Grass008 are
  looked up in MaterialService; a name the place does not have is refused). A value changes
  with − and + (fixed steps, snapped to round numbers) or by typing it in its box; a colour (4b.2)
  is typed as a code such as 7A9A50, with a sample beside it. "Aplicar" rebuilds once whatever is running (the panel decides what), so several
  values can change before the planet is generated again: Studio hangs after about 4,600 baked
  meshes per session (05, pending 33). "Valores por defecto" puts every value back.

  The sheet only holds values. Generar, Quadtree, Sobrevuelo, Ciclos and Recorrido take them when
  they start (take), and from then on a value that differs from the one in use shows in yellow
  until it is applied. Relief and climate keys never repeat, so one table holds them all.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local Biomes = require(Shared:WaitForChild("Biomes"))
local Climate = require(Shared:WaitForChild("Climate"))
local Materials = require(Shared:WaitForChild("Materials"))
local Sea = require(Shared:WaitForChild("Sea"))
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))
local PlanetPresets = require(Shared:WaitForChild("PlanetPresets"))
local Relief = require(Shared:WaitForChild("Relief"))
local LabUi = require(script.Parent:WaitForChild("LabUi"))

type Descriptor = Relief.Descriptor

local COLOR = LabUi.COLOR
local HEX = LabUi.HEX
local FONT_REGULAR = LabUi.FONT_REGULAR
local FONT_MEDIUM = LabUi.FONT_MEDIUM
local FONT_BOLD = LabUi.FONT_BOLD
local make = LabUi.make
local addStroke = LabUi.addStroke
local makeButton = LabUi.makeButton
local makeRow = LabUi.makeRow
local makeText = LabUi.makeText
local formatNumber = LabUi.formatNumber
local paint = LabUi.paint
local parseNumber = LabUi.parseNumber

local PlanetSheet = {}

-- ── Settings ──
PlanetSheet.WIDTH = 380
local PADDING = 14
local SCROLL_BAR = 4
local ROW_HEIGHT = 26
local STEP_BUTTON = 26
local VALUE_BOX = 64
local UNIT_WIDTH = 66
local ROW_GAP = 6 -- the row layout's padding (LabUi.makeRow)
-- fold marks (Inconsolata has no triangle arrows)
local OPEN_MARK = LabUi.MINUS .. " "
local CLOSED_MARK = "+ "

-- On-screen texts of each relief setting, by key of Relief.SETTINGS.
type FieldText = { label: string, unit: string, hint: string }
local RELIEF_TEXTS: { [string]: FieldText } = {
  reliefPercent = {
    label = "Altura del relieve",
    unit = "% del radio",
    hint = "Lo más que sube o baja el suelo desde el nivel del mar.",
  },
  seaPercent = {
    label = "Mar",
    unit = "%",
    hint = "Parte de la superficie por debajo del nivel del mar. En planetas sin líquido son cuencas secas.",
  },
  continentScale = {
    label = "Tamaño de continentes",
    unit = "",
    hint = "Menos: pocos y grandes. Más: muchos y pequeños.",
  },
  warp = {
    label = "Deformación",
    unit = "",
    hint = "0: formas redondas. 1: formas retorcidas.",
  },
  shelfWidth = {
    label = "Plataforma costera",
    unit = "",
    hint = "Menos: costa abrupta. Más: plataforma ancha y poco honda.",
  },
  oceanDepth = {
    label = "Fondo del mar",
    unit = "× relieve",
    hint = "Profundidad del fondo, en fracción de la altura del relieve.",
  },
  landHeight = {
    label = "Altura de la tierra",
    unit = "× relieve",
    hint = "Meseta base de los continentes sobre el mar, en fracción de la altura del relieve.",
  },
  roughness = {
    label = "Relieve suave",
    unit = "",
    hint = "Ondulaciones de todo el planeta. Cerca de la costa forman islas y bahías.",
  },
  mountainHeight = {
    label = "Altura de montañas",
    unit = "× relieve",
    hint = "Cumbres sobre la meseta de la tierra, en fracción de la altura del relieve. 0: sin montañas.",
  },
  mountainCoverage = {
    label = "Cordilleras",
    unit = "% de tierra",
    hint = "Parte de la tierra por donde pasan cordilleras. 0: sin montañas.",
  },
  mountainScale = {
    label = "Tamaño de cordilleras",
    unit = "",
    hint = "Menos: pocas y largas. Más: muchas y cortas.",
  },
  sharpness = {
    label = "Agudeza",
    unit = "",
    hint = "0: crestas redondeadas. 1: crestas muy afiladas.",
  },
  mountainInland = {
    label = "Distancia a la costa",
    unit = "× plataf.",
    hint = "Dónde empiezan las faldas, en anchos de la plataforma costera. Las montañas nunca llegan al mar.",
  },
  hillHeight = {
    label = "Altura de colinas",
    unit = "× relieve",
    hint = "Colinas sobre la meseta de la tierra, en fracción de la altura del relieve. 0: sin colinas.",
  },
  hillCoverage = {
    label = "Colinas",
    unit = "% de tierra",
    hint = "Parte de la tierra con colinas; el resto son llanuras. 0: sin colinas.",
  },
  hillScale = {
    label = "Tamaño de colinas",
    unit = "",
    hint = "Menos: colinas grandes. Más: pequeñas.",
  },
  plateauHeight = {
    label = "Altura de mesetas",
    unit = "× relieve",
    hint = "Cima de las mesetas sobre la meseta de la tierra, en fracción de la altura del relieve. 0: sin mesetas.",
  },
  plateauCoverage = {
    label = "Mesetas",
    unit = "% de tierra",
    hint = "Parte de la tierra con zonas de mesetas. 0: sin mesetas.",
  },
  plateauScale = {
    label = "Tamaño de mesetas",
    unit = "",
    hint = "Menos: mesetas grandes. Más: pequeñas.",
  },
  plateauSteps = {
    label = "Escalones",
    unit = "",
    hint = "Escalones de cada meseta. 0: una sola cima plana con borde empinado.",
  },
  duneHeight = {
    label = "Altura de dunas",
    unit = "studs",
    hint = "Igual en cualquier radio. 0: sin dunas.",
  },
  duneSpacing = {
    label = "Separación de dunas",
    unit = "studs",
    hint = "Distancia entre dos crestas.",
  },
  duneCoverage = {
    label = "Dunas",
    unit = "% de tierra",
    hint = "Parte de la tierra con zonas de dunas; salen solo en Desierto y Estepa fría. 0: sin dunas.",
  },
  craterDensity = {
    label = "Densidad de cráteres",
    unit = "",
    hint = "En tierra y en el fondo del mar. 0: sin cráteres. 1: lleno, como una luna.",
  },
  craterMax = {
    label = "Cráter más grande",
    unit = "studs",
    hint = "Diámetro de los mayores. Cuanto más grandes, más fondo plano y pico central.",
  },
  craterMin = {
    label = "Cráter más pequeño",
    unit = "studs",
    hint = "Diámetro de los menores: cuencos simples con borde.",
  },
  craterDepth = {
    label = "Hondura de cráteres",
    unit = "× diámetro",
    hint = "Profundidad de los pequeños, en fracción de su diámetro. Los más grandes, la mitad.",
  },
  canyonDepth = {
    label = "Hondura de cañones",
    unit = "× relieve",
    hint = "En fracción de la altura del relieve. El fondo nunca baja al nivel del mar. 0: sin cañones.",
  },
  canyonCoverage = {
    label = "Cañones",
    unit = "% de tierra",
    hint = "Parte de la tierra con zonas de cañones. 0: sin cañones.",
  },
  canyonScale = {
    label = "Tamaño de cañones",
    unit = "",
    hint = "Menos: cañones grandes y largos. Más: pequeños.",
  },
  canyonWidth = {
    label = "Anchura de cañones",
    unit = "",
    hint = "Menos: tajos estrechos. Más: valles anchos.",
  },
  canyonSteps = {
    label = "Escalones",
    unit = "",
    hint = "Escalones de las paredes. 0: paredes lisas.",
  },
}

-- On-screen texts of each climate setting, by key of Climate.SETTINGS (Phase 4b.1).
local CLIMATE_TEXTS: { [string]: FieldText } = {
  temperatureMean = {
    label = "Temperatura media",
    unit = "°C",
    hint = "Media de todo el planeta a nivel del mar.",
  },
  equatorPole = {
    label = "Ecuador – polos",
    unit = "°C",
    hint = "Diferencia entre el ecuador y los polos. 0: igual en todo el planeta.",
  },
  altitudeCooling = {
    label = "Frío en altura",
    unit = "°C",
    hint = "Cuánto más frío hace en lo más alto del relieve. Igual en cualquier radio.",
  },
  temperatureNoise = {
    label = "Variación",
    unit = "°C",
    hint = "Manchas más cálidas o más frías, de unos tantos grados.",
  },
  humidityMean = {
    label = "Humedad media",
    unit = "% de tierra",
    hint = "Media de la tierra; sale exacta.",
  },
  seaMoisture = {
    label = "Humedad del mar",
    unit = "",
    hint = "Cuánto más húmeda es la costa que el interior.",
  },
  seaReach = {
    label = "Alcance del mar",
    unit = "× plataf.",
    hint = "A esa distancia de la costa, en anchos de la plataforma costera, el mar aporta la mitad.",
  },
  latitudeBands = {
    label = "Bandas de latitud",
    unit = "",
    hint = "Húmedo en el ecuador, seco hacia 30°, húmedo hacia 60° y seco en los polos. 0: sin bandas.",
  },
  humidityNoise = {
    label = "Variación",
    unit = "%",
    hint = "Manchas más húmedas o más secas.",
  },
  climateScale = {
    label = "Tamaño de manchas",
    unit = "",
    hint = "Menos: manchas grandes. Más: pequeñas. Vale para la temperatura y la humedad.",
  },
}

-- On-screen texts of each biome setting, by key of Biomes.SETTINGS (Phase 4b.2). An empty hint
-- shows no hint line (the colours after the first).
local BIOME_TEXTS: { [string]: FieldText } = {
  iceLimit = {
    label = "Hielo bajo",
    unit = "°C",
    hint = "Más frío que esto: Hielo.",
  },
  tundraLimit = {
    label = "Tundra hasta",
    unit = "°C",
    hint = "Entre el hielo y esto: Tundra.",
  },
  coldLimit = {
    label = "Frío hasta",
    unit = "°C",
    hint = "Hasta aquí: Taiga, o Estepa fría donde es seco.",
  },
  warmLimit = {
    label = "Cálido desde",
    unit = "°C",
    hint = "Antes, templado: Estepa fría, Pradera o Bosque templado. Desde aquí: Desierto, Sabana o Selva.",
  },
  dryLimit = {
    label = "Seco bajo",
    unit = "%",
    hint = "Estepa fría o Desierto. En lo frío, Taiga desde aquí.",
  },
  wetLimit = {
    label = "Húmedo desde",
    unit = "%",
    hint = "Bosque templado o Selva. Entre seco y húmedo: Pradera o Sabana.",
  },
  temperatureBlend = {
    label = "Paso de temperatura",
    unit = "°C",
    hint = "Ancho de la mezcla entre biomas vecinos.",
  },
  humidityBlend = {
    label = "Paso de humedad",
    unit = "%",
    hint = "Ancho de la mezcla entre biomas vecinos.",
  },
  irregularity = {
    label = "Bordes irregulares",
    unit = "",
    hint = "0: los bordes siguen la temperatura y la humedad tal cual. Más: bordes más torcidos.",
  },
  rockStart = {
    label = "Roca desde",
    unit = "°",
    hint = "Pendiente donde empieza a verse la roca.",
  },
  rockFull = {
    label = "Roca del todo",
    unit = "°",
    hint = "Pendiente desde la que todo es roca.",
  },
  colorVariation = {
    label = "Variación de color",
    unit = "%",
    hint = "Manchas más claras y más oscuras para que nada se vea plano.",
  },
  iceColor = {
    label = "Hielo",
    unit = "",
    hint = "Código de color, como 7A9A50. Los presets traerán sus paletas en la 4e.1.",
  },
  tundraColor = { label = "Tundra", unit = "", hint = "" },
  taigaColor = { label = "Taiga", unit = "", hint = "" },
  coldSteppeColor = { label = "Estepa fría", unit = "", hint = "" },
  grasslandColor = { label = "Pradera", unit = "", hint = "" },
  temperateForestColor = { label = "Bosque templado", unit = "", hint = "" },
  desertColor = { label = "Desierto", unit = "", hint = "" },
  savannaColor = { label = "Sabana", unit = "", hint = "" },
  jungleColor = { label = "Selva", unit = "", hint = "" },
  rockColor = {
    label = "Roca",
    unit = "",
    hint = "Laderas empinadas, en todos los biomas.",
  },
  sandColor = {
    label = "Arena del fondo",
    unit = "",
    hint = "Fondo del mar cerca de la costa.",
  },
  mudColor = {
    label = "Lodo del fondo",
    unit = "",
    hint = "Fondo del mar en lo hondo.",
  },
  -- 4b.3
  snowLimit = {
    label = "Nieve bajo",
    unit = "°C",
    hint = "Más frío que esto: nieve sobre cualquier bioma, solo en tierra.",
  },
  snowBlend = {
    label = "Paso de nieve",
    unit = "°C",
    hint = "Ancho del paso, centrado en el límite: del todo por debajo, nada por encima.",
  },
  snowSlope = {
    label = "Nieve hasta",
    unit = "°",
    hint = "Pendiente desde la que la nieve no se sostiene; se desvanece 5° a cada lado.",
  },
  snowColor = { label = "Nieve", unit = "", hint = "" },
  beachHeight = {
    label = "Altura de playas",
    unit = "studs",
    hint = "Arena en tierra desde el nivel del mar hasta aquí (del todo hasta el 60 %). Igual en cualquier radio. 0: sin playas.",
  },
  beachSlope = {
    label = "Playa hasta",
    unit = "°",
    hint = "Pendiente desde la que no hay arena; se desvanece 5° a cada lado. En las costas heladas, la nieve va encima.",
  },
  beachColor = { label = "Playa", unit = "", hint = "" },
  hollowShade = {
    label = "Sombra en hondonadas",
    unit = "%",
    hint = "Lo más que se oscurecen las hondonadas. 0: sin sombra.",
  },
  ridgeLight = {
    label = "Luz en crestas",
    unit = "%",
    hint = "Lo más que se aclaran las crestas. 0: sin luz.",
  },
  shadeSensitivity = {
    label = "Sensibilidad",
    unit = "",
    hint = "Más: hondonadas y crestas pequeñas ya se marcan. Igual de cerca y de lejos. 0: sin sombras.",
  },
}

-- Subtitles shown above a setting inside its group.
local SUBTITLES: { [string]: string } = {
  mountainHeight = "MONTAÑAS",
  hillHeight = "COLINAS",
  plateauHeight = "MESETAS",
  duneHeight = "DUNAS",
  craterDensity = "CRÁTERES",
  canyonDepth = "CAÑONES",
  temperatureMean = "TEMPERATURA",
  humidityMean = "HUMEDAD",
  climateScale = "LAS DOS",
  iceLimit = "LÍMITES",
  temperatureBlend = "PASO ENTRE BIOMAS",
  rockStart = "ROCA Y VARIACIÓN",
  iceColor = "COLORES",
  sandColor = "FONDO DEL MAR",
  snowLimit = "NIEVE",
  beachHeight = "PLAYAS",
  hollowShade = "SOMBRAS",
  patchSize = "MATERIALES",
}

-- On-screen texts of the numeric material settings (Materials.SETTINGS, Phase 4c.2).
local MATERIAL_TEXTS: { [string]: FieldText } = {
  patchSize = {
    label = "Tamaño de manchas",
    unit = "studs",
    hint = "Manchas de un segundo material dentro de cada cosa. Igual en cualquier radio. Sus bordes se funden en la 4c.3.",
  },
  patchShare = {
    label = "Manchas",
    unit = "%",
    hint = "Parte de cada cosa con el segundo material. 0: sin manchas.",
  },
}

-- Hint under the first material list.
local LIST_HINT = "Materiales del place separados por comas (Grass008, o Grass008_T5 para la baldosa de 5 studs). Cada planeta elige con su semilla uno principal (más probable el primero) y otro para las manchas, y su baldosa de 5, 10 o 20 studs. Si uno no está en el place, se usa el siguiente."
local LIST_LABEL_WIDTH = 118

-- Every setting of the sheet: the relief's, the climate's and the biomes' (keys never repeat).
local ALL_SETTINGS: { Descriptor } = {}
for _, list in { Relief.SETTINGS, Climate.SETTINGS, Biomes.SETTINGS, Materials.SETTINGS, Sea.SETTINGS } do
  for _, entry in list do
    table.insert(ALL_SETTINGS, entry)
  end
end
table.freeze(ALL_SETTINGS)

local COLOR_KEYS = table.clone(Biomes.COLOR_KEYS)
for key in Sea.COLOR_KEYS do COLOR_KEYS[key] = true end

local function defaultValues(): { [string]: number }
  local out = Relief.toValues(Relief.defaults())
  for key, value in Climate.toValues(Climate.defaults()) do
    out[key] = value
  end
  for key, value in Biomes.toValues(Biomes.defaults()) do
    out[key] = value
  end
  for _, entry in Materials.SETTINGS do
    out[entry.key] = entry.default
  end
  for _, entry in Sea.SETTINGS do out[entry.key] = entry.default end
  return out
end

-- Default material lists by list key (Phase 4c.2).
local function defaultLists(): { [string]: string }
  local out: { [string]: string } = {}
  for _, entry in Materials.SURFACES do
    out[Materials.listKey(entry)] = entry.default
  end
  return out
end

-- A list as the sheet shows it: short names.
local function shownList(text: string): string
  local names = Materials.names(text)
  for i, name in names do
    names[i] = Materials.shortName(name)
  end
  return table.concat(names, ", ")
end

-- The values of one list of settings, as a new table.
local function pick(values: { [string]: number }, settings: { Descriptor }): { [string]: number }
  local out: { [string]: number } = {}
  for _, entry in settings do
    out[entry.key] = values[entry.key]
  end
  return out
end

export type Options = {
  rightOffset: number, -- pixels from the screen's right edge to the sheet's right edge
  top: number, -- pixels from the top of the screen
  margin: number, -- space kept free under the sheet
  getRadius: () -> number, -- radius chosen in the panel, for the note in studs
 getSeed: () -> number, -- seed from the panel (empty box receives one)
 setRadius: (number) -> (), -- chooses one of the existing lab radii
  onApply: () -> (),
}

-- Values of the sheet for a planet record (PlanetDefinition.Params.relief, .climate, .biomes and
-- .materials: its numbers and lists, as Materials.toValues gives them).
export type Choice = {
  relief: { [string]: number },
  climate: { [string]: number },
  biomes: { [string]: number },
  materials: { [string]: any },
  sea: { [string]: number },
 world: {preset:string,atmosphere:boolean,flora:boolean},
}

export type Sheet = {
  window: ScrollingFrame,
  -- current values (copies), without marking them as in use
  values: () -> Choice,
  -- current values (copies), marked as the ones in use from now on
  take: () -> Choice,
  -- updates the note in studs (call it when the radius changes)
  refresh: () -> (),
  -- note under the buttons (rich text)
  setNote: (note: string) -> (),
}

function PlanetSheet.build(gui: ScreenGui, options: Options): Sheet
  local values: { [string]: number } = defaultValues()
  local inUse: { [string]: number }? = nil
  local lists: { [string]: string } = defaultLists() -- material lists by list key (4c.2)
  local listsInUse: { [string]: string }? = nil
  local listBoxes: { [string]: TextBox } = {}
  local boxes: { [string]: TextBox } = {}
  local swatches: { [string]: Frame } = {} -- colour samples (4b.2)
  local extraNote = ""
 local randomMode=false
 local presetId:string?=nil

  -- anchored at the top, left of the panel; it scrolls when it is taller than the screen
  local window: ScrollingFrame = make("ScrollingFrame", {
    Name = "Sheet",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -options.rightOffset, 0, options.top),
    Size = UDim2.fromOffset(PlanetSheet.WIDTH, 200),
    CanvasSize = UDim2.fromOffset(0, 0),
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ScrollBarThickness = SCROLL_BAR,
    ScrollBarImageColor3 = COLOR.outline,
    -- the bar sits in the right padding: with an inset, wrapped texts were measured at one width
    -- and drawn at another, and long hints overlapped the next row (22 nov)
    VerticalScrollBarInset = Enum.ScrollBarInset.None,
    ElasticBehavior = Enum.ElasticBehavior.Never,
    BackgroundColor3 = COLOR.window,
    BackgroundTransparency = 0.04,
    BorderSizePixel = 0,
    Parent = gui,
  })
  addStroke(window, COLOR.outline)
  make("UIPadding", {
    PaddingTop = UDim.new(0, PADDING),
    PaddingBottom = UDim.new(0, PADDING),
    PaddingLeft = UDim.new(0, PADDING),
    PaddingRight = UDim.new(0, PADDING + SCROLL_BAR),
    Parent = window,
  })
  local layout: UIListLayout = make("UIListLayout", {
    Padding = UDim.new(0, 7),
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = window,
  })
  local function resize()
    local content = layout.AbsoluteContentSize.Y + PADDING * 2
    local camera = Workspace.CurrentCamera
    local maxHeight = math.max(200, camera.ViewportSize.Y - GuiService:GetGuiInset().Y - options.top - options.margin)
    window.CanvasSize = UDim2.fromOffset(0, content)
    window.Size = UDim2.fromOffset(PlanetSheet.WIDTH, math.min(content, maxHeight))
  end
  layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resize)
  Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)

  local order = 0
  local function nextOrder(): number
    order += 1
    return order
  end

  -- Header
  local header = makeRow(window, nextOrder(), 20)
  make("TextLabel", {
    Text = "FICHA DEL PLANETA",
    FontFace = FONT_BOLD,
    TextSize = 15,
    TextColor3 = COLOR.title,
    TextXAlignment = Enum.TextXAlignment.Left,
    BackgroundTransparency = 1,
    Size = UDim2.new(1, -96, 1, 0),
    LayoutOrder = 1,
    Parent = header,
  })
  make("TextLabel", {
    Text = "generador v" .. PlanetDefinition.GENERATOR_VERSION,
    FontFace = FONT_MEDIUM,
    TextSize = 12,
    TextColor3 = COLOR.dim,
    TextXAlignment = Enum.TextXAlignment.Right,
    BackgroundTransparency = 1,
    Size = UDim2.new(0, 90, 1, 0),
    LayoutOrder = 2,
    Parent = header,
  })
  makeText(
    window,
    nextOrder(),
    "Ajustes del generador. Generar, Quadtree, Sobrevuelo, Ciclos y Recorrido usan estos valores al empezar. Cambia varios y pulsa Aplicar para rehacer de una vez lo que esté en marcha.",
    FONT_REGULAR,
    12,
    COLOR.dim
  )

  -- ── Values ──
  local stateNote: TextLabel
  local studsNote: TextLabel
  local climateNote: TextLabel

  local function pendingCount(): number
    local used = inUse
    if used == nil then
      return 0
    end
    local count = 0
    for _, entry in ALL_SETTINGS do
      if used[entry.key] ~= values[entry.key] then
        count += 1
      end
    end
    local usedLists = listsInUse
    if usedLists then
      for key, text in lists do
        if usedLists[key] ~= text then
          count += 1
        end
      end
    end
    return count
  end

  local function updateState()
    local pending = pendingCount()
    local lines: { string } = {}
    if pending > 0 then
      table.insert(
        lines,
        paint(
          HEX.yellow,
          string.format(
            "%d %s sin aplicar (en amarillo).",
            pending,
            if pending == 1 then "cambio" else "cambios"
          )
        )
      )
    end
    if extraNote ~= "" then
      table.insert(lines, extraNote)
    end
    stateNote.Text = table.concat(lines, "\n")
    stateNote.Visible = #lines > 0
  end

  -- Text of a value in its box: a colour code for the colours (4b.2), a number for the rest.
  local function shownText(entry: Descriptor): string
    if COLOR_KEYS[entry.key] then
      return Biomes.colorCode(values[entry.key])
    end
    return formatNumber(values[entry.key], entry.decimals)
  end

  -- A typed value, or nil when the text is not one.
  local function parsed(entry: Descriptor, text: string): number?
    if COLOR_KEYS[entry.key] then
      return Biomes.parseColorCode(text)
    end
    return parseNumber(text)
  end

  local function show(entry: Descriptor)
    local box = boxes[entry.key]
    if box == nil then
      return
    end
    box.Text = shownText(entry)
    local used = inUse
    local changed = used ~= nil and used[entry.key] ~= values[entry.key]
    box.TextColor3 = if changed then COLOR.yellow else COLOR.title
    local swatch = swatches[entry.key]
    if swatch then
      swatch.BackgroundColor3 = Color3.fromHex(Biomes.colorCode(values[entry.key]))
    end
  end

  local function showList(key: string)
    local box = listBoxes[key]
    if box == nil then
      return
    end
    box.Text = shownList(lists[key])
    local used = listsInUse
    box.TextColor3 = if used ~= nil and used[key] ~= lists[key] then COLOR.yellow else COLOR.title
  end

  local function showAll()
    for _, entry in ALL_SETTINGS do
      show(entry)
    end
    for key in listBoxes do
      showList(key)
    end
  end

  local function updateNotes()
    local radius = options.getRadius()
    local relief = radius * values.reliefPercent / 100
    local text = string.format(
      "Con radio %s: el suelo sube o baja como mucho %s studs. La tierra base queda a %s studs sobre el mar y el fondo del mar a %s studs de hondo.",
      formatNumber(radius),
      formatNumber(relief),
      formatNumber(values.landHeight * relief),
      formatNumber(values.oceanDepth * relief)
    )
    if values.mountainHeight > 0 and values.mountainCoverage > 0 then
      text ..= string.format(
        " Las cumbres más altas llegan a unos %s studs sobre el mar.",
        formatNumber(Relief.limit(values.landHeight + values.mountainHeight) * relief)
      )
    else
      text ..= " Sin montañas."
    end
    local shapes: { string } = {}
    if values.hillHeight > 0 and values.hillCoverage > 0 then
      table.insert(shapes, string.format("colinas de hasta %s studs", formatNumber(values.hillHeight * relief)))
    end
    if values.plateauHeight > 0 and values.plateauCoverage > 0 then
      table.insert(
        shapes,
        if values.plateauSteps > 0
          then string.format(
            "mesetas de %s studs en %s escalones de %s",
            formatNumber(values.plateauHeight * relief),
            formatNumber(values.plateauSteps),
            formatNumber(values.plateauHeight * relief / values.plateauSteps)
          )
          else string.format("mesetas de %s studs", formatNumber(values.plateauHeight * relief))
      )
    end
    if values.duneHeight > 0 and values.duneCoverage > 0 then
      table.insert(
        shapes,
        string.format("dunas de %s studs cada %s", formatNumber(values.duneHeight), formatNumber(values.duneSpacing))
      )
    end
    if values.canyonDepth > 0 and values.canyonCoverage > 0 then
      table.insert(shapes, string.format("cañones de hasta %s studs de hondo", formatNumber(values.canyonDepth * relief)))
    end
    if #shapes > 0 then
      local sentence = table.concat(shapes, ", ")
      text ..= " Sobre la tierra: " .. sentence .. "."
    end
    if values.craterDensity > 0 then
      local low = math.min(values.craterMin, values.craterMax)
      local high = math.max(values.craterMin, values.craterMax)
      -- the largest crater one face cell can hold (Relief: CRATER_FILL 0.3 of a quarter turn)
      local limit = 0.3 * math.pi * radius
      text ..= string.format(
        " Cráteres de %s a %s studs de diámetro: los pequeños de %s studs de hondo, los grandes de %s.",
        formatNumber(math.min(low, limit)),
        formatNumber(math.min(high, limit)),
        formatNumber(values.craterDepth * math.min(low, limit)),
        formatNumber(values.craterDepth * math.min(high, limit) / 2)
      )
      if high > limit then
        text ..= string.format(" Con este radio no caben de más de %s studs.", formatNumber(limit))
      end
    else
      text ..= " Sin cráteres."
    end
    studsNote.Text = text

    -- climate (equator and poles at sea level; Climate.extremes)
    local climate = Climate.sanitize(pick(values, Climate.SETTINGS))
    local equator, poles = Climate.extremes(climate)
    climateNote.Text = string.format(
      "A nivel del mar, el ecuador ronda los %s °C y los polos los %s °C. Lo más alto del relieve (%s studs sobre el mar con radio %s) es %s °C más frío. Para verlo, COLOR «Temperatura» o «Humedad» en el panel.",
      formatNumber(equator),
      formatNumber(poles),
      formatNumber(relief),
      formatNumber(radius),
      formatNumber(climate.altitudeCooling)
    )
    updateState()
  end

  local function setValue(entry: Descriptor, raw: number)
  randomMode=false
  presetId=nil
    local factor = 10 ^ entry.decimals
    values[entry.key] = math.clamp(math.round(raw * factor) / factor, entry.min, entry.max)
    show(entry)
    updateNotes()
  end

  -- One step up or down, snapped to the step grid (a typed value goes back to round numbers).
  local function step(entry: Descriptor, direction: number)
    local moved = values[entry.key] + direction * entry.step
    local snapped = math.round((moved - entry.min) / entry.step) * entry.step + entry.min
    setValue(entry, snapped)
  end

  -- A typed material list (4c.2): every name has to be in the place. Takes it, or puts the old one
  -- back with a note naming what is missing.
  local function commitList(key: string, text: string)
    local full: { string } = {}
    local missing: { string } = {}
    for _, name in Materials.names(text) do
      local found = Materials.lookup(name)
      if found then
        table.insert(full, found)
      else
        table.insert(missing, name)
      end
    end
    if #missing > 0 then
      extraNote = paint(HEX.yellow, "No están en el place: " .. table.concat(missing, ", ") .. ". La lista no cambió.")
    else
      lists[key] = table.concat(full, ", ")
    end
    showList(key)
    updateState()
  end

  -- Takes any value still being typed (a box that has not lost the focus yet).
  local function commitTyped()
    for _, entry in ALL_SETTINGS do
      local box = boxes[entry.key]
      if box then
        local typed = parsed(entry, box.Text)
        if typed and box.Text ~= shownText(entry) then
          setValue(entry, typed)
        else
          show(entry)
        end
      end
    end
    for key, box in listBoxes do
      if box.Text ~= shownList(lists[key]) then
        commitList(key, box.Text)
      end
    end
  end

  -- ── Groups and fields ──
  local function makeGroup(title: string, description: string): Frame
    local groupHeader: TextButton = make("TextButton", {
      Name = "Group" .. title,
      Text = OPEN_MARK .. title,
      FontFace = FONT_BOLD,
      TextSize = 11,
      TextColor3 = COLOR.label,
      TextXAlignment = Enum.TextXAlignment.Left,
      BackgroundTransparency = 1,
      AutoButtonColor = false,
      Size = UDim2.new(1, 0, 0, 16),
      LayoutOrder = nextOrder(),
      Parent = window,
    })
    local body: Frame = make("Frame", {
      Name = title,
      Size = UDim2.new(1, 0, 0, 0),
      AutomaticSize = Enum.AutomaticSize.Y,
      BackgroundTransparency = 1,
      LayoutOrder = nextOrder(),
      Parent = window,
    })
    make("UIListLayout", {
      Padding = UDim.new(0, 4),
      SortOrder = Enum.SortOrder.LayoutOrder,
      Parent = body,
    })
    makeText(body, 0, description, FONT_REGULAR, 12, COLOR.dim)
    groupHeader.Activated:Connect(function()
      body.Visible = not body.Visible
      groupHeader.Text = (if body.Visible then OPEN_MARK else CLOSED_MARK) .. title
      groupHeader.TextColor3 = if body.Visible then COLOR.label else COLOR.bold
    end)
    groupHeader.MouseEnter:Connect(function()
      groupHeader.TextColor3 = COLOR.title
    end)
    groupHeader.MouseLeave:Connect(function()
      groupHeader.TextColor3 = if body.Visible then COLOR.label else COLOR.bold
    end)
    return body
  end

  -- Each setting takes three layout places: a subtitle (when it has one), its row and its hint.
  local function makeField(parent: Instance, index: number, entry: Descriptor, text: FieldText)
    local subtitle = SUBTITLES[entry.key]
    if subtitle then
      local label = makeText(parent, index * 3, subtitle, FONT_BOLD, 11, COLOR.label)
      label.RichText = false
      label.Name = "Subtitle" .. index
    end
    local row = makeRow(parent, index * 3 + 1, ROW_HEIGHT)
    local fixed = STEP_BUTTON * 2 + VALUE_BOX + UNIT_WIDTH + ROW_GAP * 4
    local isColor = COLOR_KEYS[entry.key] == true
    make("TextLabel", {
      Name = "Label",
      Text = text.label,
      FontFace = FONT_MEDIUM,
      TextSize = 12,
      TextColor3 = COLOR.bold,
      TextXAlignment = Enum.TextXAlignment.Left,
      TextTruncate = Enum.TextTruncate.AtEnd,
      BackgroundTransparency = 1,
      Size = UDim2.new(1, -fixed, 1, 0),
      LayoutOrder = 1,
      Parent = row,
    })
    if isColor then
      -- a colour: its sample where the − goes, and no steps
      local swatch: Frame = make("Frame", {
        Name = "Sample",
        Size = UDim2.fromOffset(STEP_BUTTON, ROW_HEIGHT),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        LayoutOrder = 2,
        Parent = row,
      })
      addStroke(swatch, COLOR.outline)
      swatches[entry.key] = swatch
    else
      makeButton(row, LabUi.MINUS, UDim2.fromOffset(STEP_BUTTON, ROW_HEIGHT), false, 2, function()
        step(entry, -1)
      end)
    end
    local box: TextBox = make("TextBox", {
      Name = entry.key,
      Text = "",
      ClearTextOnFocus = false,
      FontFace = FONT_MEDIUM,
      TextSize = 13,
      TextColor3 = COLOR.title,
      TextXAlignment = Enum.TextXAlignment.Center,
      BackgroundColor3 = COLOR.panel,
      BorderSizePixel = 0,
      Size = UDim2.fromOffset(VALUE_BOX, ROW_HEIGHT),
      LayoutOrder = 3,
      Parent = row,
    })
    addStroke(box, COLOR.outline)
    if isColor then
      make("Frame", {
        Name = "Spacer",
        Size = UDim2.fromOffset(STEP_BUTTON, ROW_HEIGHT),
        BackgroundTransparency = 1,
        LayoutOrder = 4,
        Parent = row,
      })
    else
      makeButton(row, "+", UDim2.fromOffset(STEP_BUTTON, ROW_HEIGHT), false, 4, function()
        step(entry, 1)
      end)
    end
    make("TextLabel", {
      Name = "Unit",
      Text = text.unit,
      FontFace = FONT_REGULAR,
      TextSize = 12,
      TextColor3 = COLOR.dim,
      TextXAlignment = Enum.TextXAlignment.Left,
      BackgroundTransparency = 1,
      Size = UDim2.fromOffset(UNIT_WIDTH, ROW_HEIGHT),
      LayoutOrder = 5,
      Parent = row,
    })
    if text.hint ~= "" then
      local hint = makeText(parent, index * 3 + 2, text.hint, FONT_REGULAR, 11, COLOR.dim)
      hint.Name = "Hint" .. index
    end
    box.FocusLost:Connect(function()
      local typed = parsed(entry, box.Text)
      if typed then
        setValue(entry, typed)
      else
        show(entry)
      end
    end)
    boxes[entry.key] = box
  end

  -- A material list (4c.2): its surface's name and a wide box with the names, separated by commas.
  local function makeListField(parent: Instance, index: number, surface: Materials.Surface, hint: string)
    local key = Materials.listKey(surface)
    local row = makeRow(parent, index * 3 + 1, ROW_HEIGHT)
    make("TextLabel", {
      Name = "Label",
      Text = surface.name,
      FontFace = FONT_MEDIUM,
      TextSize = 12,
      TextColor3 = COLOR.bold,
      TextXAlignment = Enum.TextXAlignment.Left,
      TextTruncate = Enum.TextTruncate.AtEnd,
      BackgroundTransparency = 1,
      Size = UDim2.fromOffset(LIST_LABEL_WIDTH, ROW_HEIGHT),
      LayoutOrder = 1,
      Parent = row,
    })
    local box: TextBox = make("TextBox", {
      Name = key,
      Text = "",
      ClearTextOnFocus = false,
      FontFace = FONT_MEDIUM,
      TextSize = 12,
      TextColor3 = COLOR.title,
      TextXAlignment = Enum.TextXAlignment.Left,
      ClipsDescendants = true,
      BackgroundColor3 = COLOR.panel,
      BorderSizePixel = 0,
      Size = UDim2.new(1, -(LIST_LABEL_WIDTH + ROW_GAP), 0, ROW_HEIGHT),
      LayoutOrder = 2,
      Parent = row,
    })
    addStroke(box, COLOR.outline)
    make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = box })
    if hint ~= "" then
      local hintLabel = makeText(parent, index * 3 + 2, hint, FONT_REGULAR, 11, COLOR.dim)
      hintLabel.Name = "Hint" .. index
    end
    box.FocusLost:Connect(function()
      commitList(key, box.Text)
    end)
    listBoxes[key] = box
  end

  -- Relief (4a.1)
  local reliefGroup = makeGroup(
    "RELIEVE",
    "Continentes, costa, fondo del mar, montañas, colinas, mesetas, dunas, cráteres y cañones. El nivel del mar es siempre el radio base."
  )
  for index, entry in Relief.SETTINGS do
    local text = RELIEF_TEXTS[entry.key]
    if text then
      makeField(reliefGroup, index, entry, text)
    end
  end
  studsNote = makeText(reliefGroup, #Relief.SETTINGS * 3 + 3, "", FONT_REGULAR, 12, COLOR.text)
  studsNote.Name = "Studs"

  -- Climate (4b.1)
  local climateGroup = makeGroup(
    "CLIMA",
    "Temperatura y humedad de cada punto, para los biomas de la 4b.2. No cambian el relieve ni el mar. Los polos van en un eje sacado de la semilla."
  )
  for index, entry in Climate.SETTINGS do
    local text = CLIMATE_TEXTS[entry.key]
    if text then
      makeField(climateGroup, index, entry, text)
    end
  end
  climateNote = makeText(climateGroup, #Climate.SETTINGS * 3 + 3, "", FONT_REGULAR, 12, COLOR.text)
  climateNote.Name = "Climate"

  -- Biomes (4b.2)
  local biomeGroup = makeGroup(
    "BIOMAS",
    "Nueve biomas por temperatura y humedad, con mezcla suave, roca en las laderas empinadas, nieve donde hace frío, playas junto al mar, sombras en las hondonadas, arena y lodo bajo el mar y el material de cada cosa. Las dunas solo salen en Desierto y Estepa fría. Para verlo, COLOR «Biomas» en el panel."
  )
  for index, entry in Biomes.SETTINGS do
    local text = BIOME_TEXTS[entry.key]
    if text then
      makeField(biomeGroup, index, entry, text)
    end
  end
  -- materials (4c.2), after the biome settings in the same group
  local nextIndex = #Biomes.SETTINGS
  for _, entry in Materials.SETTINGS do
    nextIndex += 1
    local text = MATERIAL_TEXTS[entry.key]
    if text then
      makeField(biomeGroup, nextIndex, entry, text)
    end
  end
  for surfaceIndex, surface in Materials.SURFACES do
    nextIndex += 1
    makeListField(biomeGroup, nextIndex, surface, if surfaceIndex == 1 then LIST_HINT else "")
  end

  local seaGroup=makeGroup("LÍQUIDO","Agua, lava, tóxico o exótico al nivel del radio base, incluidos los cráteres bajos. La profundidad regula el color y la transparencia. Las olas pierden altura junto a la orilla.")
 local seaTexts={
 seaEnabled={label="Mostrar líquido",unit="0 / 1",hint="0 oculta la superficie líquida. 1 la activa."},
 seaLiquidType={label="Tipo de líquido",unit="0–4",hint="0 ninguno, 1 agua, 2 lava, 3 tóxico, 4 exótico. Pulsa Aplicar para regenerar."},
 seaShallowColor={label="Color de orilla",unit="",hint="Color del agua poco profunda."},
 seaDeepColor={label="Agua profunda",unit="",hint="Color del agua en profundidad."},
 lavaShallowColor={label="Lava somera",unit="",hint="Color de la lava cerca de la orilla."},
 lavaDeepColor={label="Lava profunda",unit="",hint="Color de la lava en profundidad."},
 toxicShallowColor={label="Tóxico somero",unit="",hint="Color del líquido tóxico cerca de la orilla."},
 toxicDeepColor={label="Tóxico profundo",unit="",hint="Color del líquido tóxico en profundidad."},
 exoticShallowColor={label="Exótico somero",unit="",hint="Color del líquido exótico cerca de la orilla."},
 exoticDeepColor={label="Exótico profundo",unit="",hint="Color del líquido exótico en profundidad."},
 seaDepthRange={label="Transición de color",unit="studs",hint="Profundidad donde alcanza el color y la opacidad del mar profundo."},
 seaShallowOpacity={label="Opacidad de orilla",unit="0–1",hint="0 transparente. 1 opaco."},
 seaDeepOpacity={label="Opacidad profunda",unit="0–1",hint="Opacidad máxima del agua."},
 seaReflectance={label="Reflejo del cielo",unit="0–0.5",hint="Intensidad del reflejo de la superficie."},
 seaWaveHeight={label="Altura de olas",unit="studs",hint="Amplitud máxima. Las orillas y bordes de los trozos permanecen fijos."},
 seaWaveLength={label="Longitud de olas",unit="studs",hint="Separación de las ondas principales."},
 seaWaveSpeed={label="Velocidad de olas",unit="studs/s",hint="Velocidad de propagación de las ondas."},
 seaWaveDistance={label="Alcance de olas",unit="studs",hint="Se animan hasta 16 trozos cercanos, con transición por distancia."},
 seaBottomLayersDepth={label="Capas en el fondo",unit="studs",hint="Profundidad máxima de las capas adicionales. Se desvanecen al acercarse al límite."},
 }
 for index,entry in Sea.SETTINGS do makeField(seaGroup,index,entry,seaTexts[entry.key]) end

 -- Phase 4e.1: select a complete editable starting sheet. Applying still regenerates only once.
 local presetGroup=makeGroup("PRESETS","Diez fichas iniciales. Elegir una carga sus valores en amarillo; pulsa Aplicar para regenerar. La semilla y el radio se conservan.")
 for index,preset in PlanetPresets.LIST do
  local row=makeRow(presetGroup,index,ROW_HEIGHT)
  local selected=preset
  makeButton(row,selected.name,UDim2.new(1,0,1,0),false,1,function()
   randomMode=false
   presetId=selected.id
   values=PlanetPresets.apply(defaultValues(),selected.id)
   lists=defaultLists()
   extraNote=paint(HEX.yellow,"Preset «"..selected.name.."» listo. Pulsa Aplicar para usarlo.")
   showAll()
   updateNotes()
  end)
 end
 local function syncRandom()
  local seed=options.getSeed()
  local selected
  values,selected=PlanetPresets.random(defaultValues(),seed)
  presetId=selected.id
  lists=defaultLists()
  options.setRadius(PlanetPresets.radius(selected,seed))
  showAll()
  updateNotes()
  return seed,selected
 end
 local randomRow=makeRow(presetGroup,#PlanetPresets.LIST+1,ROW_HEIGHT)
 makeButton(randomRow,"Aleatorio desde la semilla",UDim2.new(1,0,1,0),false,1,function()
  randomMode=true
  local seed,selected=syncRandom()
  extraNote=paint(HEX.yellow,"Modo aleatorio activo: semilla "..tostring(seed).." → «"..selected.name.."». Se recalcula al generar. Pulsa Aplicar.")
  updateState()
 end)
  -- Actions
  local half = UDim2.new(0.5, -3, 1, 0)
  local actions = makeRow(window, nextOrder(), 32)
  makeButton(actions, "Aplicar", half, true, 1, function()
    commitTyped()
    options.onApply()
  end)
  makeButton(actions, "Valores por defecto", half, false, 2, function()
  randomMode=false
  presetId=nil
    values = defaultValues()
    lists = defaultLists()
    extraNote = paint(HEX.dim, "Valores por defecto puestos. Pulsa Aplicar para usarlos ahora.")
    showAll()
    updateNotes()
  end)
  stateNote = makeText(window, nextOrder(), "", FONT_REGULAR, 12, COLOR.text)
  stateNote.Name = "State"

  showAll()
  updateNotes()
  task.defer(resize)

  -- the material settings for the record: the two numbers and the lists by list key
  local function materialChoice(): { [string]: any }
    local out: { [string]: any } = pick(values, Materials.SETTINGS)
    for key, text in lists do
      out[key] = text
    end
    return out
  end
 local function worldChoice(): {preset:string,atmosphere:boolean,flora:boolean}
  local preset=presetId and PlanetPresets.get(presetId)
  if not preset then return {preset="custom",atmosphere=true,flora=true} end
  local traits=PlanetPresets.traits(preset)
  return {preset=preset.id,atmosphere=traits.atmosphere,flora=traits.flora}
 end

  return {
    window = window,
    values = function(): Choice
   if randomMode then syncRandom() end
      return {
        relief = pick(values, Relief.SETTINGS),
        climate = pick(values, Climate.SETTINGS),
        biomes = pick(values, Biomes.SETTINGS),
        materials = materialChoice(),
        sea = pick(values, Sea.SETTINGS),
      }
    end,
    take = function(): Choice
      commitTyped()
   if randomMode then syncRandom() end
      inUse = table.clone(values)
      listsInUse = table.clone(lists)
      extraNote = ""
      showAll()
      updateState()
      return {
        relief = pick(values, Relief.SETTINGS),
        climate = pick(values, Climate.SETTINGS),
        biomes = pick(values, Biomes.SETTINGS),
        materials = materialChoice(),
        sea = pick(values, Sea.SETTINGS),
      }
    end,
    refresh = updateNotes,
    setNote = function(note: string)
      extraNote = note
      updateState()
    end,
  }
end

return table.freeze(PlanetSheet)
