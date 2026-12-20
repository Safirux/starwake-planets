--!strict
--[[
  PlanetLab · Planet Generator
  Panel de pruebas (dev)

  Test panel, opened and closed with F6. On-screen texts are in Spanish and follow the
  UI rules (doc 02: palette, Inconsolata, 1,234.5 number format, minus sign).

  Phase 1: seed, radius, detail, colour and atmosphere; Generate, Clear, View planet and Check.
  Phase 2: memory tests. "Ciclos" builds and clears the whole planet N times; "Recorrido" sends a
  point around the planet while chunks are built ahead and released behind. Each test ends with a
  report in a read-only box (select it and copy with Ctrl + C) that is also printed to the console.

  While the panel is open the mouse is free (as with Z); closing it puts the mouse back.
  The planet views (orbit around the planet, or following the route) set the player's
  "FreecamActive" attribute while they are on: it is the signal the shoulder camera and the flight
  system already use to hand over the camera and pause their own input (approved on 15 nov). If
  another system clears that attribute (the Freecam closing, for example), the view ends.

  "Atmósfera: Sin" sets the Atmosphere density to 0 on this player's screen only; "Con" puts back
  the value it had.

  Phase 4: the planet sheet ("Ficha del planeta", PlanetSheet) sits to the left of the panel with
  every generator setting. Each action takes its values when it starts; "Aplicar" rebuilds once
  what is running (quadtree, route or whole planet) with the new values. Phase 4b.1 adds the
  climate debug colours ("Temperatura" and "Humedad", a second row of the colour choice) and the
  climate line of the reports; 4b.2 the ground's own colour ("Biomas", the colour at start) and
  the biome line, with the share of the land each biome takes.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("PlanetGenerator"):WaitForChild("Config"))

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local Biomes = require(Shared:WaitForChild("Biomes"))
local Materials = require(Shared:WaitForChild("Materials"))
local Climate = require(Shared:WaitForChild("Climate"))
local MeshBuilder = require(Shared:WaitForChild("MeshBuilder"))
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))
local PlanetField = require(Shared:WaitForChild("PlanetField"))
local Seeds = require(Shared:WaitForChild("Seeds"))
local MeshBudget = require(script.Parent:WaitForChild("MeshBudget"))
local PlanetBuilder = require(script.Parent:WaitForChild("PlanetBuilder"))
local PlanetRuntime = require(script.Parent:WaitForChild("PlanetRuntime"))
local RouteTest = require(script.Parent:WaitForChild("RouteTest"))
local TerrainLOD = require(script.Parent:WaitForChild("TerrainLOD"))
local LabUi = require(script.Parent:WaitForChild("LabUi"))
local PlanetSheet = require(script.Parent:WaitForChild("PlanetSheet"))
local PlanetWalkSession = require(script.Parent:WaitForChild("PlanetWalkSession"))
local PlanetWorldClient = require(script.Parent:WaitForChild("PlanetWorldClient"))
local OrbitalPlanet = require(script.Parent:WaitForChild("OrbitalPlanet"))

type ColorMode = MeshBuilder.ColorMode
type BuildResult = PlanetBuilder.BuildResult
type CheckResult = PlanetBuilder.CheckResult
type CyclesReport = PlanetBuilder.CyclesReport
type Definition = PlanetDefinition.Definition
type MemorySnapshot = PlanetRuntime.MemorySnapshot
type FrameReport = PlanetRuntime.FrameReport
type RouteStats = RouteTest.RouteStats
type RouteSummary = RouteTest.RouteSummary
type Lod = TerrainLOD.TerrainLOD
type LodStats = TerrainLOD.Stats
type LodCheck = TerrainLOD.CheckReport
type LodSummary = TerrainLOD.Summary

local player = Players.LocalPlayer

local PlanetLab = {}

-- ── Settings ──
local TOGGLE_KEY = Enum.KeyCode.F6
local CAMERA_BIND_NAME = "PlanetGenLabCamera"
local FREECAM_ATTRIBUTE = "FreecamActive"
local FLIGHT_ATTRIBUTE = "FlightActive"
local ORBIT_DRAG_SPEED = 0.005 -- radians per pixel
local ZOOM_STEP = 0.12
local ORBIT_START_YAW = 0.7
local ORBIT_START_PITCH = -0.45
local FOLLOW_HEIGHT = 500 -- studs above the route point (times the zoom)
local FOLLOW_BACK = 800 -- studs behind it
local FOLLOW_AHEAD = 700 -- the camera looks this far ahead of it
local WINDOW_WIDTH = 380
local WINDOW_MARGIN = 24
local WINDOW_PADDING = 14
local WINDOW_GAP = 12 -- between the panel and the planet sheet
-- Phase 3 flight ("Sobrevuelo"): same great circle as the route test, through the top of the planet
local FLIGHT_SIDE_X, FLIGHT_SIDE_Z = -0.6, 0.8
local FLIGHT_ALTITUDES: { number } = { 20, 300, 3000 }
local FLIGHT_LOOK_AHEAD = 400

-- Detail grids offered (all about 196,608 triangles). Phase 1 approved 4 × 4.
type DetailOption = { level: number, cells: number, label: string }
local DETAIL_OPTIONS: { DetailOption } = {
  { level = 2, cells = 32, label = "4 × 4" },
  { level = 3, cells = 16, label = "8 × 8" },
  { level = 4, cells = 8, label = "16 × 16" },
  { level = 5, cells = 4, label = "32 × 32" },
}
-- Coarsest grid whose chunks all stay under 2,048 studs, measured on 15 nov (seed 123456789):
-- R 4,000 -> 4 × 4 (largest chunk 1,642) · R 10,000 -> 16 × 16 (1,180) · R 22,000 -> 32 × 32 (1,384)
-- Choosing a radius selects this grid (Miguel, 15 nov); a finer one can still be picked by hand.
local MIN_DETAIL_FOR_RADIUS: { [number]: number } = { [4000] = 1, [10000] = 3, [22000] = 4 }
local CYCLE_OPTIONS: { number } = { 3, 5, 10 }

-- Moments the frame-time watches tag (on-screen labels)
local PHASE_LABELS: { [string]: string } = {
  build = "al armar",
  fingerprint = "al calcular la huella",
  clear = "al borrar",
  settle = "esperando",
  startup = "al arrancar",
  running = "en marcha",
  load = "al cargar",
}
local PHASE_ORDER: { string } = { "build", "fingerprint", "clear", "settle", "startup", "load", "running" }

-- ── Palette and fonts (doc 02, shared with the planet sheet: LabUi) ──
local COLOR = LabUi.COLOR
local HEX = LabUi.HEX
local FONT_REGULAR = LabUi.FONT_REGULAR
local FONT_MEDIUM = LabUi.FONT_MEDIUM
local FONT_BOLD = LabUi.FONT_BOLD

-- ── State ──
local selectedRadius = PlanetDefinition.TEST_RADII[1]
local selectedDetail = 1
local selectedCycles = CYCLE_OPTIONS[2]
local selectedSpeed = RouteTest.SPEEDS[2]
local selectedSplit = TerrainLOD.DEFAULT_SPLIT_FACTOR
local selectedAltitude = FLIGHT_ALTITUDES[2]
local lod: Lod? = nil
local sceneLod: Lod? = nil -- canonical server planet while flying outside the F6 lab
local orbital: any = nil -- distant preview, owned by the current quadtree
local serverDefinition: Definition? = nil -- opt-in server snapshot; local F6 sheet stays independent
local lodToken = 0
local walkSession: any = nil
local lastLodCheck: LodCheck? = nil
local flight = { angle = 0, radial = nil :: number? }
local colorMode: ColorMode = "biomes"
local materialsOff = false -- quadtree without MaterialVariants (Phase 4c.3 switch)
local overlaysOff = false -- quadtree without second layers (Phase 4c.3 switch)
local atmosphereOff = false
local savedAtmosphere: { [Atmosphere]: number } = {}
local panelOpen = false
local savedMouse: { behavior: Enum.MouseBehavior, icon: boolean }? = nil
local started = false

type CameraMode = "none" | "orbit" | "follow" | "flight"
type CameraState = {
  mode: CameraMode,
  ownsAttribute: boolean,
  dragging: boolean,
  yaw: number,
  pitch: number,
  distance: number,
  minDistance: number,
  maxDistance: number,
  followScale: number,
  savedCameraType: Enum.CameraType,
  savedCFrame: CFrame,
  attributeConnection: RBXScriptConnection?,
}
local view: CameraState = {
  mode = "none",
  ownsAttribute = false,
  dragging = false,
  yaw = ORBIT_START_YAW,
  pitch = ORBIT_START_PITCH,
  distance = 0,
  minDistance = 0,
  maxDistance = 0,
  followScale = 1,
  savedCameraType = Enum.CameraType.Custom,
  savedCFrame = CFrame.identity,
  attributeConnection = nil,
}

type Status = { header: string, progress: string, build: { string }, check: { string }, test: { string }, note: string }
local status: Status = { header = "", progress = "", build = {}, check = {}, test = {}, note = "" }

type Ui = {
  gui: ScreenGui,
  seedBox: TextBox,
  seedNote: TextLabel,
  detailNote: TextLabel,
  statusLabel: TextLabel,
  reportLabel: TextLabel,
  reportBox: TextBox,
  generateButton: TextButton,
  clearButton: TextButton,
  viewButton: TextButton,
  checkButton: TextButton,
  cyclesButton: TextButton,
  routeButton: TextButton,
  lodButton: TextButton,
  lodCheckButton: TextButton,
  flightButton: TextButton,
  walkButton: TextButton,
  serverButton: TextButton,
  selectRadius: (number) -> (),
  selectDetail: (number) -> (),
  sheet: PlanetSheet.Sheet,
}
local ui: Ui? = nil

-- ── Text helpers (LabUi) ──
local formatNumber = LabUi.formatNumber
local formatSigned = LabUi.formatSigned
local escapeRich = LabUi.escapeRich
local paint = LabUi.paint

local function gridLabel(definition: Definition): string
  local side = 2 ^ definition.chunkLevel
  return string.format("%s × %s", formatNumber(side), formatNumber(side))
end

-- Relief of the planet record (generator v2), short for headers.
local function reliefSummary(definition: Definition): string
  return string.format(
    "relieve ±%s studs (%s %%) · mar %s %%",
    formatNumber(definition.reliefHeight),
    formatNumber(definition.relief.reliefPercent, 1),
    formatNumber(definition.seaMeasured * 100, 1)
  )
end

-- Every relief setting, for the reports.
local function reliefReportLine(definition: Definition): string
  local relief = definition.relief
  return string.format(
    "Relieve: altura %s %% del radio (±%s studs) · mar %s %% (medido %s %%) · continentes %s · deformación %s · plataforma %s · fondo %s · tierra %s · relieve suave %s · montañas %s, cordilleras %s %%, tamaño %s, agudeza %s, distancia a la costa %s · colinas %s, %s %%, tamaño %s · mesetas %s, %s %%, tamaño %s, %s escalones · dunas %s studs cada %s, %s %% · cráteres %s, %s a %s studs, hondura %s · cañones %s, %s %%, tamaño %s, anchura %s, %s escalones",
    formatNumber(relief.reliefPercent, 1),
    formatNumber(definition.reliefHeight),
    formatNumber(relief.seaPercent),
    formatNumber(definition.seaMeasured * 100, 1),
    formatNumber(relief.continentScale, 2),
    formatNumber(relief.warp, 2),
    formatNumber(relief.shelfWidth, 2),
    formatNumber(relief.oceanDepth, 2),
    formatNumber(relief.landHeight, 2),
    formatNumber(relief.roughness, 2),
    formatNumber(relief.mountainHeight, 2),
    formatNumber(relief.mountainCoverage),
    formatNumber(relief.mountainScale, 2),
    formatNumber(relief.sharpness, 2),
    formatNumber(relief.mountainInland, 2),
    formatNumber(relief.hillHeight, 2),
    formatNumber(relief.hillCoverage),
    formatNumber(relief.hillScale, 1),
    formatNumber(relief.plateauHeight, 2),
    formatNumber(relief.plateauCoverage),
    formatNumber(relief.plateauScale, 1),
    formatNumber(relief.plateauSteps),
    formatNumber(relief.duneHeight),
    formatNumber(relief.duneSpacing),
    formatNumber(relief.duneCoverage),
    formatNumber(relief.craterDensity, 2),
    formatNumber(relief.craterMin),
    formatNumber(relief.craterMax),
    formatNumber(relief.craterDepth, 2),
    formatNumber(relief.canyonDepth, 2),
    formatNumber(relief.canyonCoverage),
    formatNumber(relief.canyonScale, 1),
    formatNumber(relief.canyonWidth, 2),
    formatNumber(relief.canyonSteps)
  )
end

-- Every climate setting, for the reports (Phase 4b.1).
local function climateReportLine(definition: Definition): string
  local climate = definition.climate
  local equator, poles = Climate.extremes(climate)
  local measured = definition.humidityMeasured
  return string.format(
    "Clima: media %s °C (ecuador %s, polos %s) · frío en altura %s °C · variación %s °C · humedad media %s %% (%s) · humedad del mar %s, alcance %s · bandas %s · variación %s %% · manchas %s",
    formatNumber(climate.temperatureMean),
    formatNumber(equator),
    formatNumber(poles),
    formatNumber(climate.altitudeCooling),
    formatNumber(climate.temperatureNoise),
    formatNumber(climate.humidityMean),
    if measured then "medida " .. formatNumber(measured * 100, 1) .. " %" else "sin tierra",
    formatNumber(climate.seaMoisture, 2),
    formatNumber(climate.seaReach, 2),
    formatNumber(climate.latitudeBands, 2),
    formatNumber(climate.humidityNoise),
    formatNumber(climate.climateScale, 1)
  )
end

-- Every biome setting and the share of the land each biome takes, for the reports (Phase 4b.2;
-- snow, beaches and shading from 4b.3). The colours go in the order of Biomes.SETTINGS.
local function biomeReportLine(definition: Definition): string
  local biomes = definition.biomes
  local shares: { string } = {}
  local colors: { string } = {}
  for id, biome in Biomes.LIST do
    table.insert(shares, string.format("%s %s %%", biome.name, formatNumber(definition.biomeShares[id] * 100, 1)))
  end
  for _, entry in Biomes.SETTINGS do
    if Biomes.COLOR_KEYS[entry.key] then
      table.insert(colors, Biomes.colorCode(Biomes.get(biomes, entry.key)))
    end
  end
  return string.format(
    "Biomas: hielo bajo %s, tundra hasta %s, frío hasta %s, cálido desde %s °C · seco bajo %s %%, húmedo desde %s %% · paso %s °C y %s %% · bordes %s · roca %s° a %s° · variación %s %% · nieve bajo %s °C (paso %s), hasta %s° · playas hasta %s studs, hasta %s° · sombras %s %% y luz %s %%, sensibilidad %s · colores %s · tierra: %s",
    formatNumber(biomes.iceLimit),
    formatNumber(biomes.tundraLimit),
    formatNumber(biomes.coldLimit),
    formatNumber(biomes.warmLimit),
    formatNumber(biomes.dryLimit),
    formatNumber(biomes.wetLimit),
    formatNumber(biomes.temperatureBlend, 1),
    formatNumber(biomes.humidityBlend),
    formatNumber(biomes.irregularity, 1),
    formatNumber(biomes.rockStart),
    formatNumber(biomes.rockFull),
    formatNumber(biomes.colorVariation),
    formatNumber(biomes.snowLimit),
    formatNumber(biomes.snowBlend, 1),
    formatNumber(biomes.snowSlope),
    formatNumber(biomes.beachHeight),
    formatNumber(biomes.beachSlope),
    formatNumber(biomes.hollowShade),
    formatNumber(biomes.ridgeLight),
    formatNumber(biomes.shadeSensitivity, 1),
    table.concat(colors, " "),
    table.concat(shares, ", ")
  )
end

-- The planet's materials, for the reports (Phase 4c.2): the patches and, for each surface, the
-- main material and the patch material the seed picked (with its tile), as the place resolves them.
local function materialReportLine(definition: Definition): string
  local settings = definition.materials
  local parts: { string } = {}
  for id, surface in Materials.SURFACES do
    local pick = definition.materialLayers.picks[id]
    local _, main = Materials.resolve(pick.mainCandidates)
    local _, patch = Materials.resolve(pick.patchCandidates)
    table.insert(
      parts,
      string.format(
        "%s %s (manchas %s)",
        surface.name,
        if main ~= "" then Materials.shortName(main) else "plástico",
        if patch ~= "" then Materials.shortName(patch) else "plástico"
      )
    )
  end
  return string.format(
    "Materiales: manchas de %s studs, %s %% · %s",
    formatNumber(settings.patchSize),
    formatNumber(settings.patchShare),
    table.concat(parts, " · ")
  )
end

-- ── UI helpers (LabUi) ──
local make = LabUi.make
local addStroke = LabUi.addStroke
local setButtonEnabled = LabUi.setButtonEnabled
local makeButton = LabUi.makeButton
local makeRow = LabUi.makeRow
local makeText = LabUi.makeText
local makeToggleRow = LabUi.makeToggleRow

-- ── Status ──
local SeaRenderer = require(script.Parent.SeaRenderer)
local function seaStatus(): string
 local s=SeaRenderer.stats()
 return string.format("Líquido: %d trozos · %d pendientes en pantalla · %d para cambio de detalle · %d esperando presupuesto · %d triángulos · %d horneados · %d fallidos",s.shown,s.pending,s.detailPending,s.budgetBlocked,s.triangles,s.baked,s.failed)
end
local function renderStatus()
  local current = ui
  if current == nil then
    return
  end
  local parts: { string } = {}
  if status.header ~= "" then
    table.insert(parts, paint(HEX.title, status.header))
  end
  if status.progress ~= "" then
    table.insert(parts, status.progress)
  end
  for _, list in { status.build, status.check, status.test } do
    for _, line in list do
      table.insert(parts, line)
    end
  end
  if status.header ~= "" then table.insert(parts,seaStatus()) end
  if status.note ~= "" then
    table.insert(parts, paint(HEX.yellow, status.note))
  end
  current.statusLabel.Text = if #parts > 0
    then table.concat(parts, "\n")
    else paint(HEX.dim, "Sin planeta. Elige semilla y radio, y pulsa Generar.")
end

local function setNote(text: string)
  status.note = text
  renderStatus()
end

local function resetStatus()
  status.header = ""
  status.progress = ""
  status.build = {}
  status.check = {}
  status.test = {}
  status.note = ""
end

local refreshButtons: () -> ()
local function stopWalk(reason: string?)
 local session=walkSession
 walkSession=nil
 if session then session:stop(reason) end
 if refreshButtons then refreshButtons() end
end

local function describeBuild(result: BuildResult): { string }
  local lines: { string } = {}
  table.insert(
    lines,
    string.format("Listo en %s s (cálculo %s s)", formatNumber(result.seconds, 1), formatNumber(result.generateSeconds, 2))
  )
  table.insert(
    lines,
    string.format(
      "%s de %s trozos dibujados · %s triángulos · trozo más grande %s studs",
      formatNumber(result.built),
      formatNumber(result.total),
      formatNumber(result.triangles),
      formatNumber(result.maxExtent)
    )
  )
  if result.tooLarge > 0 then
    table.insert(
      lines,
      paint(
        HEX.red,
        string.format(
          "%s trozos sin dibujar: pasan de %s studs, el máximo de Roblox por malla. Elige más trozos por cara.",
          formatNumber(result.tooLarge),
          formatNumber(MeshBuilder.MAX_EXTENT)
        )
      )
    )
  end
  if result.failed > 0 then
    table.insert(
      lines,
      paint(HEX.red, string.format("%s trozos fallaron (%s)", formatNumber(result.failed), escapeRich(result.firstError or "sin detalle")))
    )
  end
  table.insert(
    lines,
    string.format(
      "Memoria %s MB (%s → %s MB)",
      formatSigned(result.memoryAfterMb - result.memoryBeforeMb, 1),
      formatNumber(result.memoryBeforeMb),
      formatNumber(result.memoryAfterMb)
    )
  )
  local frames = result.frames
  if frames then
    table.insert(
      lines,
      string.format(
        "Cuadro más lento %s ms · de más de 50 ms: %s",
        formatNumber(frames.maxMs),
        formatNumber(frames.over50)
      )
    )
  end
  table.insert(
    lines,
    string.format(
      "Huella del planeta %s · de la superficie %s",
      paint(HEX.bold, result.planetFingerprint),
      paint(HEX.bold, result.surfaceFingerprint)
    )
  )
  return lines
end

local function describeCheck(result: CheckResult): { string }
  local lines: { string } = {}
  local seams = result.seams
  if seams.unmatched == 0 and seams.maxGapData == 0 then
    table.insert(lines, paint(HEX.green, "Bordes: cerrados, sin huecos"))
  else
    table.insert(
      lines,
      paint(
        HEX.red,
        string.format(
          "Bordes: %s puntos sin pareja · separación máxima %s studs",
          formatNumber(seams.unmatched),
          formatNumber(seams.maxGapData, 6)
        )
      )
    )
  end
  table.insert(
    lines,
    string.format(
      "%s puntos de borde compartidos · separación en los datos %s · en la malla máx. %s studs",
      formatNumber(seams.sharedPoints),
      formatNumber(seams.maxGapData, if seams.maxGapData == 0 then 0 else 6),
      formatNumber(seams.maxGapMesh, 4)
    )
  )
  if result.surfaceSame then
    table.insert(lines, paint(HEX.green, "Repetible: sí, la superficie sale igual (" .. result.surfaceFingerprint .. ")"))
  else
    table.insert(lines, paint(HEX.red, "Repetible: no, la superficie salió distinta (" .. result.surfaceFingerprint .. ")"))
  end
  if result.planetSame then
    table.insert(lines, paint(HEX.green, "Misma semilla, mismo planeta: sí (" .. result.planetFingerprint .. ")"))
  else
    table.insert(lines, paint(HEX.red, "Misma semilla, mismo planeta: no (" .. result.planetFingerprint .. ")"))
  end
  table.insert(lines, paint(HEX.dim, string.format("Comprobado en %s s", formatNumber(result.seconds, 2))))
  return lines
end

-- ── Reports (plain text, to copy) ──
local function placeName(): string
  return if RunService:IsStudio() then "Studio" else "servidor real"
end

local function tagChanges(from: MemorySnapshot, to: MemorySnapshot): string
  type Change = { name: string, delta: number }
  local changes: { Change } = {}
  for name, value in to.tags do
    local delta = value - (from.tags[name] or 0)
    if math.abs(delta) >= 0.5 then
      table.insert(changes, { name = name, delta = delta })
    end
  end
  table.sort(changes, function(a: Change, b: Change): boolean
    return math.abs(a.delta) > math.abs(b.delta)
  end)
  if #changes == 0 then
    return "ninguno de 0.5 MB o más"
  end
  local parts: { string } = {}
  for i = 1, math.min(#changes, 8) do
    parts[i] = changes[i].name .. " " .. formatSigned(changes[i].delta, 1)
  end
  return table.concat(parts, " · ")
end

local function phaseLabel(phase: string): string
  return PHASE_LABELS[phase] or phase
end

-- Two lines on frame times: overall, and frames over 50 ms by moment.
local function framesText(frames: FrameReport): string
  local parts: { string } = {}
  for _, phase in PHASE_ORDER do
    local entry = frames.phases[phase]
    if entry and entry.frames > 0 then
      table.insert(
        parts,
        string.format("%s %s (el más lento %s ms)", phaseLabel(phase), formatNumber(entry.over50), formatNumber(entry.maxMs))
      )
    end
  end
  return string.format(
    "Cuadros: %s en %s s (%s por segundo) · el más lento %s ms (%s) · de más de 50 ms: %s · de más de 100 ms: %s\nDe más de 50 ms por momento: %s",
    formatNumber(frames.frames),
    formatNumber(frames.seconds, 1),
    formatNumber(frames.frames / math.max(frames.seconds, 0.001)),
    formatNumber(frames.maxMs),
    phaseLabel(frames.maxPhase),
    formatNumber(frames.over50),
    formatNumber(frames.over100),
    if #parts > 0 then table.concat(parts, " · ") else "ninguno"
  )
end

local function cyclesReportText(report: CyclesReport): string
  local definition = report.definition
  local lines: { string } = {
    "Planet Generator · Prueba de ciclos (Fase 2)",
    string.format(
      "Planeta %s · radio %s · %s trozos por cara (%s × %s celdas) · %s trozos · generador v%d",
      Seeds.format(definition.seed),
      formatNumber(definition.radius),
      gridLabel(definition),
      formatNumber(definition.cellsPerChunk),
      formatNumber(definition.cellsPerChunk),
      formatNumber(PlanetDefinition.chunkCount(definition)),
      definition.generatorVersion
    ),
    reliefReportLine(definition),
    climateReportLine(definition),
    biomeReportLine(definition),
    materialReportLine(definition),
    string.format("Lugar: %s · %s", placeName(), os.date("%Y-%m-%d %H:%M")),
    string.format("Memoria al empezar: %s MB", formatNumber(report.startMemory.total, 1)),
  }
  for _, row in report.rows do
    table.insert(
      lines,
      string.format(
        "Ciclo %d: armado en %s s · %s trozos · memoria con el planeta %s MB · tras borrarlo %s MB · cuadro más lento %s ms (%s) · de más de 50 ms: %s",
        row.cycle,
        formatNumber(row.seconds, 1),
        formatNumber(row.built),
        formatNumber(row.memoryBuiltMb, 1),
        formatNumber(row.memoryClearedMb, 1),
        formatNumber(row.frames.maxMs),
        phaseLabel(row.frames.maxPhase),
        formatNumber(row.frames.over50)
      )
    )
  end
  table.insert(
    lines,
    string.format(
      "Memoria al terminar: %s MB (%s MB desde el principio)",
      formatNumber(report.endMemory.total, 1),
      formatSigned(report.endMemory.total - report.startMemory.total, 1)
    )
  )
  table.insert(lines, "Cambios por etiqueta desde el principio: " .. tagChanges(report.startMemory, report.endMemory))
  if #report.rows > 0 then
    table.insert(lines, framesText(report.frames))
  end
  table.insert(
    lines,
    string.format(
      "Caché de datos: %s trozos, %s MB de %s MB · reutilizados %s · calculados %s",
      formatNumber(report.cache.entries),
      formatNumber(report.cache.bytes / 1048576, 1),
      formatNumber(report.cache.maxBytes / 1048576),
      formatNumber(report.cache.hits),
      formatNumber(report.cache.misses)
    )
  )
  table.insert(
    lines,
    string.format(
      "Presupuesto al terminar: %s de %s triángulos en uso · mallas vivas %d · rechazos de Roblox %s",
      formatNumber(report.budget.bakedTriangles),
      formatNumber(report.budget.maxBakedTriangles),
      report.budget.liveMeshes,
      formatNumber(report.budget.robloxRefusals)
    )
  )
  if report.firstError then
    table.insert(lines, "Primer error: " .. report.firstError)
  end
  if report.cancelled then
    table.insert(lines, "Prueba cancelada antes de terminar.")
  end
  return table.concat(lines, "\n")
end

local function routeReportText(summary: RouteSummary): string
  local f = summary.final
  local definition = summary.definition
  local lines: { string } = {
    "Planet Generator · Prueba de recorrido (Fase 2)",
    string.format(
      "Planeta %s · radio %s · trozos de unos %s studs (nivel %d, %s × %s celdas) · radio de carga %s studs · generador v%d",
      Seeds.format(definition.seed),
      formatNumber(definition.radius),
      formatNumber(f.chunkSize),
      definition.chunkLevel,
      formatNumber(definition.cellsPerChunk),
      formatNumber(definition.cellsPerChunk),
      formatNumber(f.loadRadius),
      definition.generatorVersion
    ),
    reliefReportLine(definition),
    climateReportLine(definition),
    biomeReportLine(definition),
    materialReportLine(definition),
    string.format("Lugar: %s · %s", placeName(), os.date("%Y-%m-%d %H:%M")),
    string.format(
      "Velocidad %s studs/s · duración %s s · distancia %s studs",
      formatNumber(f.speed),
      formatNumber(f.seconds, 1),
      formatNumber(f.distance)
    ),
    string.format(
      "Trozos armados %s · liberados %s · cancelados antes de armarse %s · fallidos %s",
      formatNumber(f.built),
      formatNumber(f.released),
      formatNumber(f.cancelled),
      formatNumber(f.failed)
    ),
    string.format(
      "Máximo en cola %s · ritmo medio %s trozos/s",
      formatNumber(f.maxPending),
      formatNumber(summary.averageChunksPerSecond, 1)
    ),
    string.format(
      "Triángulos en pantalla: máximo %s (tope %s) · esperas por presupuesto %s · rechazos de Roblox %s",
      formatNumber(f.maxTriangles),
      formatNumber(MeshBudget.stats().maxBakedTriangles),
      formatNumber(f.budgetWaits),
      formatNumber(f.robloxRefusals)
    ),
    string.format(
      "Memoria: al empezar %s MB · máxima %s MB · al terminar %s MB (%s MB)",
      formatNumber(summary.startMemory.total, 1),
      formatNumber(f.memoryPeakMb, 1),
      formatNumber(summary.endMemory.total, 1),
      formatSigned(summary.endMemory.total - summary.startMemory.total, 1)
    ),
    "Cambios por etiqueta desde el principio: " .. tagChanges(summary.startMemory, summary.endMemory),
    framesText(summary.frames),
    string.format(
      "Caché de datos al terminar: %s trozos, %s MB de %s MB (se queda para reutilizar; no pasa del tope)",
      formatNumber(summary.cache.entries),
      formatNumber(summary.cache.bytes / 1048576, 1),
      formatNumber(summary.cache.maxBytes / 1048576)
    ),
  }
  if summary.firstError then
    table.insert(lines, "Primer error: " .. summary.firstError)
  end
  return table.concat(lines, "\n")
end

-- ── Quadtree texts (Phase 3) ──
local function formatFactor(value: number): string
  return if value % 1 == 0 then formatNumber(value) else formatNumber(value, 1)
end

local function cellSizeAt(definition: Definition, level: number): number
  return math.pi / 2 * definition.radius / (2 ^ level * definition.cellsPerChunk)
end

local function levelsText(stats: LodStats): string
  local parts: { string } = {}
  for _, entry in stats.levels do
    if entry.shown > 0 then
      if entry.cells < TerrainLOD.CELLS then
        table.insert(
          parts,
          string.format("%d con %d×%d: %s", entry.level, entry.cells, entry.cells, formatNumber(entry.shown))
        )
      else
        table.insert(parts, string.format("%d: %s", entry.level, formatNumber(entry.shown)))
      end
    end
  end
  return if #parts > 0 then table.concat(parts, " · ") else "ninguno"
end

-- Chunks built per level since the start: baked, and written into the sealed ring (Phase 3b).
local function builtLevelsText(stats: LodStats): string
  local parts: { string } = {}
  for _, entry in stats.levels do
    if entry.baked + entry.ring > 0 then
      local name = if entry.cells < TerrainLOD.CELLS
        then string.format("%d con %d×%d", entry.level, entry.cells, entry.cells)
        else tostring(entry.level)
      if entry.ring > 0 then
        table.insert(
          parts,
          string.format("%s: %s horneados + %s en el anillo", name, formatNumber(entry.baked), formatNumber(entry.ring))
        )
      else
        table.insert(parts, string.format("%s: %s", name, formatNumber(entry.baked)))
      end
    end
  end
  return if #parts > 0 then table.concat(parts, " · ") else "ninguno"
end

local function ringText(stats: LodStats): string
  if not TerrainLOD.USE_SEALED_RING then
    return "anillo sellado apagado"
  end
  if not stats.ringReady then
    return "anillo sellado sin preparar" .. (if stats.ringFailure then " (" .. stats.ringFailure .. ")" else "")
  end
  return string.format(
    "anillo sellado: %s de %s en uso (como mucho %s) · %s reescrituras",
    formatNumber(stats.ringInUse),
    formatNumber(stats.ringSlots),
    formatNumber(stats.ringMaxInUse),
    formatNumber(stats.ringWrites)
  )
end

-- Hidden parts kept for reuse (Phase 3b).
local function keptText(stats: LodStats): string
  if not TerrainLOD.KEEP_HIDDEN then
    return "piezas guardadas: apagado"
  end
  return string.format(
    "guardadas %s ocultas (%s triángulos) · reutilizadas %s · soltadas %s",
    formatNumber(stats.kept),
    formatNumber(stats.keptTriangles),
    formatNumber(stats.reuses),
    formatNumber(stats.letGo)
  )
end

-- Materials and second layers on screen (Phase 4c.3).
local function overlayText(stats: LodStats): string
  if not stats.materialsOn then
    return "Materiales: apagados (sin capas)"
  end
  if not stats.overlaysOn then
    return "Materiales: con · capas de material: apagadas"
  end
  return string.format(
    "Capas de material: %s a la vista (%s triángulos) · trozos cercanos con capas %s de %s · %s cargando · %s horneadas · %s en el anillo · %s soltadas para hacer sitio%s",
    formatNumber(stats.overlaysShown),
    formatNumber(stats.overlayTriangles),
    formatNumber(stats.layeredShown),
    formatNumber(stats.nearShown),
    formatNumber(stats.overlayLoading),
    formatNumber(stats.overlayBaked),
    formatNumber(stats.overlayRing),
    formatNumber(stats.overlaysLetGo),
    if stats.overlayFailed > 0 then string.format(" · %s fallidas", formatNumber(stats.overlayFailed)) else ""
  )
end

-- The same for the report, with the most at once (state of the switches when it stopped).
local function overlayReportLine(f: LodStats): string
  return string.format(
    "Materiales %s · capas de material %s · como mucho %s capas a la vista · %s horneadas y %s en el anillo · %s soltadas para hacer sitio · %s fallidas · al parar, trozos cercanos con capas %s de %s",
    if f.materialsOn then "con" else "sin",
    if f.materialsOn and f.overlaysOn then "con" else "sin",
    formatNumber(f.maxOverlaysShown),
    formatNumber(f.overlayBaked),
    formatNumber(f.overlayRing),
    formatNumber(f.overlaysLetGo),
    formatNumber(f.overlayFailed),
    formatNumber(f.layeredShown),
    formatNumber(f.nearShown)
  )
end

local function lodHeader(definition: Definition): string
  local minLevel, maxLevel = TerrainLOD.levelsFor(definition.radius, definition.reliefHeight)
  return string.format(
    "Quadtree · planeta %s · radio %s · %s · niveles %d a %d (celdas de %s a %s studs; lejos, el nivel %d con %d a %d celdas por lado)",
    Seeds.format(definition.seed),
    formatNumber(definition.radius),
    reliefSummary(definition),
    minLevel,
    maxLevel,
    formatNumber(cellSizeAt(definition, minLevel) * TerrainLOD.CELLS / TerrainLOD.COARSE_CELLS, 1),
    formatNumber(cellSizeAt(definition, maxLevel), 1),
    minLevel,
    TerrainLOD.COARSE_CELLS,
    TerrainLOD.CELLS / 2
  )
end

-- Chunk data computed in parallel (Phase 4a.1), with colours for the panel or plain for reports.
local function workersText(rich: boolean): string
  local scheduled = PlanetRuntime.scheduler:stats()
  local function warnPaint(text: string): string
    return if rich then paint(HEX.yellow, text) else text
  end
  if scheduled.workersReady == 0 then
    return warnPaint("hilos de cálculo sin preparar: se calcula en el hilo principal")
  end
  local text = string.format(
    "%s hilos de cálculo listos · %s calculando · %s trozos calculados en paralelo",
    formatNumber(scheduled.workersReady),
    formatNumber(scheduled.computing),
    formatNumber(scheduled.workerChunks)
  )
  if scheduled.workerFailures > 0 then
    text ..= " · "
      .. warnPaint(string.format("%s en el hilo principal por un fallo", formatNumber(scheduled.workerFailures)))
  end
  return text
end

local function describeLod(stats: LodStats): { string }
  local budget = MeshBudget.stats()
  return {
    string.format(
      "Distancia de cambio ×%s · cámara a %s studs del suelo · horizonte a %s studs (suelo de %s a %s)%s",
      formatFactor(stats.splitFactor),
      formatNumber(stats.focusAltitude),
      if stats.horizon == math.huge then "∞" else formatNumber(stats.horizon),
      formatSigned(stats.minGround),
      formatSigned(stats.maxGround),
      if stats.cut > 0
        then " · "
          .. paint(
            HEX.yellow,
            string.format(
              "tope de %s trozos: %s lejanos sin dibujar, más allá de %s studs",
              formatNumber(TerrainLOD.MAX_ALIVE),
              formatNumber(stats.cut),
              formatNumber(stats.cutDistance)
            )
          )
        else ""
    ),
    string.format(
      "En pantalla %s trozos (%s triángulos de %s) · por nivel %s",
      formatNumber(stats.shown),
      formatNumber(stats.triangles),
      formatNumber(budget.maxBakedTriangles),
      levelsText(stats)
    ),
    string.format(
      "Cargando %s · esperando su grupo %s%s · %s · %s cambios/s",
      formatNumber(stats.loading),
      formatNumber(stats.waiting),
      if stats.heldBack > 0
        then " · " .. paint(HEX.yellow, string.format("detalle frenado por el tope %s", formatNumber(stats.heldBack)))
        else "",
      if stats.holes > 0
        then paint(HEX.yellow, string.format("zonas sin dibujar %s", formatNumber(stats.holes)))
        else "sin zonas vacías",
      formatNumber(stats.swapsPerSecond, 1)
    ),
    string.format(
      "Horneados %s (%s por minuto, capas incluidas) · %s · %s",
      formatNumber(stats.baked),
      formatNumber(stats.bakedPerMinute),
      ringText(stats),
      keptText(stats)
    ),
    overlayText(stats),
    workersText(true),
    string.format(
      "%s · cuadro más lento %s ms · de más de 50 ms: %s",
      if stats.loadSeconds
        then string.format("cargado en %s s", formatNumber(stats.loadSeconds :: number, 1))
        else "cargando…",
      formatNumber(stats.frames.maxMs),
      formatNumber(stats.frames.over50)
    ),
    paint(
      HEX.dim,
      string.format(
        "Árbol: %s nodos · actualización %s ms (la más lenta %s ms)",
        formatNumber(stats.nodes),
        formatNumber(stats.updateMs, 1),
        formatNumber(stats.maxUpdateMs, 1)
      )
    ),
  }
end

local function describeLodCheck(report: LodCheck, loaded: boolean): { string }
  local lines: { string } = {}
  if report.holes == 0 and report.overlaps == 0 then
    table.insert(
      lines,
      paint(HEX.green, string.format("Cobertura: sin huecos ni solapes (%s trozos en pantalla)", formatNumber(report.shown)))
    )
  else
    table.insert(
      lines,
      paint(
        if loaded then HEX.red else HEX.yellow,
        string.format(
          "Cobertura: %s zonas sin dibujar · %s solapes (%s trozos en pantalla)%s",
          formatNumber(report.holes),
          formatNumber(report.overlaps),
          formatNumber(report.shown),
          if loaded then "" else " · todavía está cargando"
        )
      )
    )
    for _, note in report.holeNotes do
      table.insert(lines, paint(HEX.dim, "Sin dibujar: " .. note))
    end
  end
  table.insert(
    lines,
    string.format(
      "Salto entre niveles: hasta %s studs con un nivel de diferencia y %s con dos · faldones de %s a %s studs",
      formatNumber(report.gapOneLevel, 2),
      formatNumber(report.gapTwoLevels, 2),
      formatNumber(report.minSkirt, 1),
      formatNumber(report.maxSkirt, 1)
    )
  )
  if report.skirtsShort == 0 then
    table.insert(lines, paint(HEX.green, "Faldones: tapan todos los saltos"))
  else
    table.insert(
      lines,
      paint(
        HEX.yellow,
        string.format("%s trozos con el faldón más corto que su salto de dos niveles", formatNumber(report.skirtsShort))
      )
    )
  end
  table.insert(lines, paint(HEX.dim, string.format("Comprobado en %s s", formatNumber(report.seconds, 2))))
  return lines
end

local function lodReportText(summary: LodSummary): string
  local f = summary.final
  local definition = summary.definition
  local lines: { string } = {
    "Planet Generator · Prueba de quadtree (Fase 3)",
    string.format(
      "Planeta %s · radio %s · niveles %d a %d (celdas de %s a %s studs) · %d × %d celdas por trozo (lejos, el nivel %d con %d a %d) con faldones · distancia de cambio ×%s · generador v%d",
      Seeds.format(definition.seed),
      formatNumber(definition.radius),
      f.minLevel,
      f.maxLevel,
      formatNumber(cellSizeAt(definition, f.minLevel) * TerrainLOD.CELLS / TerrainLOD.COARSE_CELLS, 1),
      formatNumber(cellSizeAt(definition, f.maxLevel), 1),
      definition.cellsPerChunk,
      definition.cellsPerChunk,
      f.minLevel,
      TerrainLOD.COARSE_CELLS,
      TerrainLOD.CELLS / 2,
      formatFactor(f.splitFactor),
      definition.generatorVersion
    ),
    reliefReportLine(definition),
    climateReportLine(definition),
    biomeReportLine(definition),
    materialReportLine(definition),
    string.format("Lugar: %s · %s", placeName(), os.date("%Y-%m-%d %H:%M")),
    string.format(
      "Duración %s s · todo cargado por primera vez %s",
      formatNumber(f.seconds, 1),
      if f.loadSeconds
        then string.format("a los %s s", formatNumber(f.loadSeconds :: number, 1))
        else "nunca (siguió cargando)"
    ),
    string.format(
      "Trozos armados %s · puestos en pantalla %s · cancelados %s · fallidos %s",
      formatNumber(f.built),
      formatNumber(f.swaps),
      formatNumber(f.cancelled),
      formatNumber(f.failed)
    ),
    string.format(
      "Horneados %s (%s por minuto, %s de ellos capas) · %s · %s (como mucho %s a la vez)",
      formatNumber(f.baked),
      formatNumber(f.bakedPerMinute),
      formatNumber(f.overlayBaked),
      ringText(f),
      keptText(f),
      formatNumber(f.maxKept)
    ),
    overlayReportLine(f),
    "Cálculo en paralelo: " .. workersText(false),
    "Armados por nivel: " .. builtLevelsText(f),
    string.format(
      "En pantalla: máximo %s trozos y %s triángulos (tope %s) · al parar %s trozos y %s zonas sin dibujar",
      formatNumber(f.maxShown),
      formatNumber(f.maxTriangles),
      formatNumber(MeshBudget.stats().maxBakedTriangles),
      formatNumber(f.shown),
      formatNumber(f.holes)
    ),
    string.format(
      "Memoria: al empezar %s MB · al terminar %s MB (%s MB)",
      formatNumber(summary.startMemory.total, 1),
      formatNumber(summary.endMemory.total, 1),
      formatSigned(summary.endMemory.total - summary.startMemory.total, 1)
    ),
    string.format(
      "Árbol al parar: %s nodos · actualización más lenta %s ms",
      formatNumber(f.nodes),
      formatNumber(f.maxUpdateMs, 1)
    ),
    string.format(
      "Tope de %s trozos: %s · suelo del planeta de %s a %s studs",
      formatNumber(TerrainLOD.MAX_ALIVE),
      if f.maxCut > 0
        then string.format("se llegó, hasta %s trozos lejanos sin dibujar", formatNumber(f.maxCut))
        else "no se llegó",
      formatSigned(f.minGround),
      formatSigned(f.maxGround)
    ),
    string.format(
      "Detalle frenado por el tope de triángulos: %s",
      if f.maxHeldBack > 0
        then string.format("sí, hasta %s divisiones esperando sitio", formatNumber(f.maxHeldBack))
        else "nunca"
    ),
    "Cambios por etiqueta desde el principio: " .. tagChanges(summary.startMemory, summary.endMemory),
    framesText(summary.frames),
  }
  local check = lastLodCheck
  if check then
    table.insert(
      lines,
      string.format(
        "Última comprobación: %s zonas sin dibujar · %s solapes · salto entre niveles hasta %s studs (un nivel) y %s (dos) · faldones de %s a %s studs · faldones cortos %s",
        formatNumber(check.holes),
        formatNumber(check.overlaps),
        formatNumber(check.gapOneLevel, 2),
        formatNumber(check.gapTwoLevels, 2),
        formatNumber(check.minSkirt, 1),
        formatNumber(check.maxSkirt, 1),
        formatNumber(check.skirtsShort)
      )
    )
  end
  return table.concat(lines, "\n")
end

local function describeRoute(stats: RouteStats): { string }
  local budget = MeshBudget.stats()
  return {
    string.format(
      "Recorrido · %s studs/s · %s s · %s studs recorridos",
      formatNumber(stats.speed),
      formatNumber(stats.seconds, 1),
      formatNumber(stats.distance)
    ),
    string.format(
      "En pantalla %s trozos (%s triángulos de %s) · en cola %s · %s trozos/s",
      formatNumber(stats.shown),
      formatNumber(stats.triangles),
      formatNumber(budget.maxBakedTriangles),
      formatNumber(stats.pending),
      formatNumber(stats.chunksPerSecond, 1)
    ),
    string.format(
      "Armados %s · liberados %s · cancelados %s · memoria %s MB",
      formatNumber(stats.built),
      formatNumber(stats.released),
      formatNumber(stats.cancelled),
      formatNumber(stats.memoryMb)
    ),
    string.format(
      "Cuadro más lento %s ms · de más de 50 ms: %s",
      formatNumber(stats.slowestFrameMs),
      formatNumber(stats.framesOver50)
    ),
  }
end

local function showReport(text: string)
  text ..= "\n" .. seaStatus()
  local current = ui
  if current then
    current.reportBox.Text = text
    current.reportBox.Visible = true
    current.reportLabel.Visible = true
  end
  print("[Planets]\n" .. text)
end

-- ── Mouse ──
local function freeMouse()
  UserInputService.MouseBehavior = Enum.MouseBehavior.Default
  UserInputService.MouseIconEnabled = true
end

-- ── Atmosphere (this player's screen only) ──
local function applyAtmosphere()
  if atmosphereOff then
    for _, child in Lighting:GetChildren() do
      if child:IsA("Atmosphere") and savedAtmosphere[child] == nil then
        savedAtmosphere[child] = child.Density
        child.Density = 0
      end
    end
  else
    for atmosphere, density in savedAtmosphere do
      if atmosphere.Parent then
        atmosphere.Density = density
      end
    end
    table.clear(savedAtmosphere)
  end
end

-- ── Planet views (orbit and route follow) ──
local function activeDefinition(): Definition?
  local current = lod
  if current then
    return current.definition
  end
  return RouteTest.getDefinition() or PlanetBuilder.getDefinition()
end

local function fitOrbit(resetDistance: boolean)
  local definition = activeDefinition()
  if definition == nil then
    return
  end
  local camera = Workspace.CurrentCamera
  local outer = definition.radius + definition.reliefHeight
  local fit = outer / math.sin(math.rad(camera.FieldOfView) / 2) * 1.08
  view.minDistance = outer + math.max(50, definition.radius * 0.02)
  view.maxDistance = fit * 4
  if resetDistance or view.distance == 0 then
    view.distance = fit
  end
  view.distance = math.clamp(view.distance, view.minDistance, view.maxDistance)
end

local stopCamera: () -> ()

-- Camera of the flight over the quadtree: along the great circle, at the chosen height over the
-- ground (smoothed), looking ahead and a little down.
local function flightPose(definition: Definition, deltaTime: number): CFrame
  flight.angle += selectedSpeed * deltaTime / definition.radius
  local c, s = math.cos(flight.angle), math.sin(flight.angle)
  local dx, dy, dz = FLIGHT_SIDE_X * s, c, FLIGHT_SIDE_Z * s
  local fx, fy, fz = FLIGHT_SIDE_X * c, -s, FLIGHT_SIDE_Z * c
  local ground = definition.radius + PlanetField.heightAt(definition, dx, dy, dz)
  local target = ground + selectedAltitude
  local radial = flight.radial or target
  radial += (target - radial) * math.min(1, deltaTime * 4)
  radial = math.max(radial, ground + 3)
  flight.radial = radial
  local up = Vector3.new(dx, dy, dz)
  local forward = Vector3.new(fx, fy, fz)
  local position = Vector3.new(
    definition.centerX + dx * radial,
    definition.centerY + dy * radial,
    definition.centerZ + dz * radial
  )
  local drop = math.min(selectedAltitude, FLIGHT_LOOK_AHEAD) * 0.5
  return CFrame.lookAt(position, position + forward * FLIGHT_LOOK_AHEAD - up * drop, up)
end

local function updateCamera(deltaTime: number)
  local camera = Workspace.CurrentCamera
  if view.mode == "flight" then
    local current = lod
    if current then
      camera.CameraType = Enum.CameraType.Scriptable
      camera.CFrame = flightPose(current.definition, math.min(deltaTime, 0.1))
      return
    end
    view.mode = "orbit"
    fitOrbit(true)
  end
  if view.mode == "follow" then
    local point, forward, up = RouteTest.getView()
    if point and forward and up then
      local scale = view.followScale
      local position = point + up * (FOLLOW_HEIGHT * scale) - forward * (FOLLOW_BACK * scale)
      camera.CameraType = Enum.CameraType.Scriptable
      camera.CFrame = CFrame.lookAt(position, point + forward * (FOLLOW_AHEAD * scale), up)
      return
    end
    -- the route ended: look at the planet from orbit
    view.mode = "orbit"
    fitOrbit(true)
  end
  local definition = activeDefinition()
  if definition == nil then
    -- nothing left to look at (between two cycles there is briefly no planet: keep waiting)
    if not PlanetBuilder.isCycling() then
      task.defer(stopCamera)
    end
    return
  end
  if view.dragging then
    local delta = UserInputService:GetMouseDelta()
    view.yaw -= delta.X * ORBIT_DRAG_SPEED
    view.pitch = math.clamp(view.pitch - delta.Y * ORBIT_DRAG_SPEED, -1.5, 1.5)
  end
  camera.CameraType = Enum.CameraType.Scriptable
  camera.CFrame = CFrame.new(definition.centerX, definition.centerY, definition.centerZ)
    * CFrame.fromEulerAnglesYXZ(view.pitch, view.yaw, 0)
    * CFrame.new(0, 0, view.distance)
end

local function endDrag()
  if view.dragging then
    view.dragging = false
    if panelOpen then
      freeMouse()
    end
  end
end

stopCamera = function()
  if view.mode == "none" then
    return
  end
  view.mode = "none"
  RunService:UnbindFromRenderStep(CAMERA_BIND_NAME)
  local connection = view.attributeConnection
  if connection then
    connection:Disconnect()
    view.attributeConnection = nil
  end
  endDrag()
  local camera = Workspace.CurrentCamera
  camera.CFrame = view.savedCFrame
  camera.CameraType = view.savedCameraType
  if view.ownsAttribute then
    view.ownsAttribute = false
    player:SetAttribute(FREECAM_ATTRIBUTE, false)
    -- The shoulder camera locks the mouse again when it takes the camera back; the panel needs it free.
    task.defer(function()
      if panelOpen then
        freeMouse()
      end
    end)
  end
  if refreshButtons then
    refreshButtons()
  end
end

local function startCamera(mode: CameraMode)
  if walkSession then stopWalk() end
  if view.mode ~= "none" then
    view.mode = mode
    if mode == "orbit" then
      fitOrbit(view.distance == 0)
    end
    refreshButtons()
    return
  end
  if activeDefinition() == nil then
    setNote("Genera un planeta primero.")
    return
  end
  if player:GetAttribute(FLIGHT_ATTRIBUTE) == true then
    setNote("Sal de la nave para usar la vista del planeta.")
    return
  end
  if player:GetAttribute(FREECAM_ATTRIBUTE) == true then
    setNote("Cierra la cámara libre para usar la vista del planeta.")
    return
  end
  local camera = Workspace.CurrentCamera
  view.mode = mode
  view.savedCameraType = camera.CameraType
  view.savedCFrame = camera.CFrame
  view.ownsAttribute = true
  player:SetAttribute(FREECAM_ATTRIBUTE, true)
  if mode == "orbit" then
    fitOrbit(view.distance == 0)
  end
  RunService:BindToRenderStep(CAMERA_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, updateCamera)
  view.attributeConnection = player:GetAttributeChangedSignal(FREECAM_ATTRIBUTE):Connect(function()
    if view.mode ~= "none" and player:GetAttribute(FREECAM_ATTRIBUTE) ~= true then
      -- another system took the attribute back: leave it as it is
      view.ownsAttribute = false
      stopCamera()
    end
  end)
  setNote("")
  refreshButtons()
end

-- ── Actions ──
local function currentDetail(): DetailOption
  return DETAIL_OPTIONS[selectedDetail]
end

local function updateDetailNote()
  local current = ui
  if current == nil then
    return
  end
  local detail = currentDetail()
  local chunks = 6 * 4 ^ detail.level
  local text = string.format(
    "Trozos por cara · %s × %s celdas por trozo · %s trozos · %s triángulos",
    formatNumber(detail.cells),
    formatNumber(detail.cells),
    formatNumber(chunks),
    formatNumber(chunks * detail.cells * detail.cells * 2)
  )
  local minimum = MIN_DETAIL_FOR_RADIUS[selectedRadius]
  if minimum and selectedDetail < minimum then
    text ..= "\n"
      .. paint(
        HEX.yellow,
        string.format(
          "Con radio %s Roblox solo acepta desde %s: cada malla debe medir menos de %s studs.",
          formatNumber(selectedRadius),
          DETAIL_OPTIONS[minimum].label,
          formatNumber(MeshBuilder.MAX_EXTENT)
        )
      )
  end
  current.detailNote.Text = text
end

local function updateSeedNote()
  local current = ui
  if current == nil then
    return
  end
  local seed, hashed = Seeds.fromText(current.seedBox.Text)
  if seed == nil then
    current.seedNote.Text = "Vacía: se usará una semilla aleatoria."
  elseif hashed then
    local typed = string.match(current.seedBox.Text, "^%s*(.-)%s*$") or ""
    current.seedNote.Text = string.format("«%s» → semilla %s", escapeRich(typed), Seeds.format(seed))
  else
    current.seedNote.Text = "Número de 0 a 4294967295, o cualquier texto."
  end
end

-- Seed from the box (a random one when it is empty, written back into the box).
local function chosenSeed(): number
  local current = ui :: Ui
  local seed = Seeds.fromText(current.seedBox.Text)
  if seed == nil then
    local fresh = Seeds.random()
    current.seedBox.Text = Seeds.format(fresh)
    return fresh
  end
  return seed
end

-- Relief and climate values of the planet sheet, marked there as the ones in use from now on.
local function chosenSettings(): PlanetSheet.Choice?
  local current = ui
  return if current then current.sheet.take() else nil
end

local function chosenDefinition(): Definition
  local seed = chosenSeed()
  local settings = chosenSettings()
 local detail = currentDetail() -- random mode may select a different radius/detail
  return PlanetDefinition.new({
    seed = seed,
    radius = selectedRadius,
    chunkLevel = detail.level,
    cellsPerChunk = detail.cells,
    relief = if settings then settings.relief else nil,
    climate = if settings then settings.climate else nil,
    biomes = if settings then settings.biomes else nil,
    materials = if settings then settings.materials else nil,
    sea = if settings then settings.sea else nil,
  world=if settings then settings.world else nil,
  })
end

local function planetHeader(definition: Definition): string
  return string.format(
    "Planeta %s · radio %s · %s · %s trozos por cara · generador v%d",
    Seeds.format(definition.seed),
    formatNumber(definition.radius),
    reliefSummary(definition),
    gridLabel(definition),
    definition.generatorVersion
  )
end

-- The normal flight scene owns a separate canonical quadtree; F6 lab work takes priority.
local function stopSceneLod()
  local current = sceneLod
  sceneLod = nil
  if current then current:destroy() end
end

-- Stops the quadtree at once, without a report.
local function abortLod()
  stopWalk()
  local current = lod
  if current then
    lod = nil
    lodToken += 1
    current:destroy()
    if view.mode == "flight" then
      stopCamera()
    end
  end
end

local function onGenerate()
  if ui == nil then
    return
  end
  abortLod()
  serverDefinition = nil
  RouteTest.abort()
  local definition = chosenDefinition()
  resetStatus()
  status.header = planetHeader(definition)
  status.progress = "Generando…"
  renderStatus()
  local mode = colorMode
  task.spawn(function()
    local result = PlanetBuilder.build(definition, mode, function(done: number, total: number)
      status.progress = string.format("Generando… %s / %s trozos", formatNumber(done), formatNumber(total))
      renderStatus()
    end)
    if result.cancelled then
      return
    end
    status.progress = ""
    status.build = describeBuild(result)
    renderStatus()
    if view.mode == "orbit" then
      fitOrbit(true)
    end
    refreshButtons()
  end)
  refreshButtons()
end

local function onClear()
  abortLod()
  serverDefinition = nil
  RouteTest.abort()
  PlanetBuilder.clear()
  stopCamera()
  resetStatus()
  status.note = "Planeta borrado."
  renderStatus()
  refreshButtons()
end

local function onView()
  if view.mode ~= "none" then
    stopCamera()
  else
    startCamera("orbit")
  end
end

local function onCheck()
  status.check = { "Comprobando…" }
  status.note = ""
  renderStatus()
  task.spawn(function()
    local result = PlanetBuilder.check(function(done: number, total: number)
      status.check = { string.format("Comprobando… %s / %s trozos", formatNumber(done), formatNumber(total)) }
      renderStatus()
    end)
    if result == nil or result.cancelled then
      status.check = {}
    else
      status.check = describeCheck(result)
    end
    renderStatus()
    refreshButtons()
  end)
  refreshButtons()
end

local function onCycles()
  serverDefinition = nil
  if ui == nil then
    return
  end
  abortLod()
  RouteTest.abort()
  if view.mode == "follow" then
    stopCamera()
  end
  local definition = chosenDefinition()
  local cycles = selectedCycles
  resetStatus()
  status.header = planetHeader(definition)
  status.test = { string.format("Ciclos: %d vueltas, preparando…", cycles) }
  renderStatus()
  local mode = colorMode
  task.spawn(function()
    local report = PlanetBuilder.runCycles(
      definition,
      mode,
      cycles,
      function(cycle: number, total: number, phase: "build" | "clear", done: number, chunks: number)
        if phase == "build" then
          status.test = {
            string.format(
              "Ciclo %d de %d · armando %s / %s trozos",
              cycle,
              total,
              formatNumber(done),
              formatNumber(chunks)
            ),
          }
        else
          status.test = {
            string.format(
              "Ciclo %d de %d · borrado, esperando %s s antes de medir",
              cycle,
              total,
              formatNumber(PlanetBuilder.SETTLE_SECONDS)
            ),
          }
        end
        renderStatus()
        refreshButtons()
      end
    )
    if report.cancelled and #report.rows == 0 then
      refreshButtons()
      return
    end
    local change = report.endMemory.total - report.startMemory.total
    status.test = {
      paint(
        if report.cancelled then HEX.yellow else HEX.green,
        string.format(
          "Ciclos %s: %d de %d · memoria %s → %s MB (%s MB)",
          if report.cancelled then "cancelados" else "terminados",
          #report.rows,
          report.cycles,
          formatNumber(report.startMemory.total, 1),
          formatNumber(report.endMemory.total, 1),
          formatSigned(change, 1)
        )
      ),
      paint(HEX.dim, "El informe completo está abajo."),
    }
    renderStatus()
    showReport(cyclesReportText(report))
    refreshButtons()
  end)
  refreshButtons()
end

local function onRoute()
  serverDefinition = nil
  if ui == nil then
    return
  end
  if RouteTest.isRunning() then
    status.test = { string.format("Parando el recorrido y esperando %s s antes de medir…", formatNumber(RouteTest.SETTLE_SECONDS)) }
    renderStatus()
    task.spawn(function()
      local summary = RouteTest.stop()
      if view.mode ~= "none" and PlanetBuilder.getDefinition() == nil then
        stopCamera()
      end
      if summary then
        status.test = {
          paint(
            HEX.green,
            string.format(
              "Recorrido terminado: %s trozos armados y %s liberados · memoria %s → %s MB",
              formatNumber(summary.final.built),
              formatNumber(summary.final.released),
              formatNumber(summary.startMemory.total, 1),
              formatNumber(summary.endMemory.total, 1)
            )
          ),
          paint(HEX.dim, "El informe completo está abajo."),
        }
        showReport(routeReportText(summary))
      else
        status.test = {}
      end
      renderStatus()
      refreshButtons()
    end)
    refreshButtons()
    return
  end

  abortLod()
  PlanetBuilder.clear()
  local seed = chosenSeed()
  local level = RouteTest.levelFor(selectedRadius)
  resetStatus()
  status.header = string.format(
    "Recorrido · planeta %s · radio %s · trozos de unos %s studs (%s × %s por cara)",
    Seeds.format(seed),
    formatNumber(selectedRadius),
    formatNumber(RouteTest.chunkSizeFor(selectedRadius, level)),
    formatNumber(2 ^ level),
    formatNumber(2 ^ level)
  )
  status.test = { "Empezando…" }
  renderStatus()
  RouteTest.start(seed, selectedRadius, chosenSettings(), colorMode, selectedSpeed, function(stats: RouteStats)
    status.test = describeRoute(stats)
    renderStatus()
  end)
  startCamera("follow")
  refreshButtons()
end

-- ── Quadtree actions (Phase 3) ──
local function startLod(): Lod
  stopSceneLod()
  RouteTest.abort()
  PlanetBuilder.clear()
  if view.mode == "follow" then
    stopCamera()
  end
  local definition: Definition
  if serverDefinition then
    definition = serverDefinition
  else
    local seed = chosenSeed()
    local settings = chosenSettings()
    definition = PlanetDefinition.new({
      seed = seed,
      radius = selectedRadius,
      chunkLevel = 0,
      cellsPerChunk = TerrainLOD.CELLS,
      relief = if settings then settings.relief else nil,
      climate = if settings then settings.climate else nil,
      biomes = if settings then settings.biomes else nil,
      materials = if settings then settings.materials else nil,
      sea = if settings then settings.sea else nil,
    })
  end
  local current = TerrainLOD.new(definition, PlanetRuntime.scheduler, PlanetRuntime.rootFolder(), colorMode, function(): Vector3
    local session=walkSession
    return if session and session.focus then session.focus else Workspace.CurrentCamera.CFrame.Position
  end, selectedSplit, { materials = not materialsOff, overlays = not overlaysOff })
  lod = current
  lastLodCheck = nil
  lodToken += 1
  local myToken = lodToken
  resetStatus()
  status.header = lodHeader(definition)
  status.test = { "Empezando…" }
  renderStatus()
  task.spawn(function()
    while lod == current and myToken == lodToken do
      status.test = describeLod(current:stats())
      renderStatus()
      task.wait(0.25)
    end
  end)
  refreshButtons()
  return current
end

local function stopLodWithReport()
  stopWalk()
  local current = lod
  if current == nil then
    return
  end
  lod = nil
  lodToken += 1
  if view.mode == "flight" then
    stopCamera()
  end
  status.test = {
    string.format("Parando el quadtree y esperando %s s antes de medir…", formatNumber(TerrainLOD.SETTLE_SECONDS)),
  }
  renderStatus()
  task.spawn(function()
    local summary = current:stop()
    status.test = {
      paint(
        HEX.green,
        string.format(
          "Quadtree parado: %s trozos armados, máximo %s en pantalla · memoria %s → %s MB",
          formatNumber(summary.final.built),
          formatNumber(summary.final.maxShown),
          formatNumber(summary.startMemory.total, 1),
          formatNumber(summary.endMemory.total, 1)
        )
      ),
      paint(HEX.dim, "El informe completo está abajo."),
    }
    renderStatus()
    showReport(lodReportText(summary))
    refreshButtons()
  end)
  refreshButtons()
end

local function onQuadtree()
  if lod then
    stopLodWithReport()
  else
    startLod()
  end
end

local function onLodCheck()
  local current = lod
  if current == nil then
    return
  end
  status.check = { "Comprobando el quadtree…" }
  renderStatus()
  task.spawn(function()
    local report = current:check()
    lastLodCheck = report
    if lod == current then
      status.check = describeLodCheck(report, current:stats().loaded)
      renderStatus()
    end
  end)
end

local function onFlight()
  if walkSession then stopWalk() end
  if view.mode == "flight" then
    stopCamera()
    return
  end
  if lod == nil then
    startLod()
  end
  flight.angle = 0
  flight.radial = nil
  startCamera("flight")
end

-- Opt-in walking test at the +Y surface of the current planet.
local function onWalk()
 if walkSession then
  stopWalk("Caminata planetaria detenida.")
  return
 end
 if view.mode~="none" then stopCamera() end
 local current=lod or startLod()
 local session: any
 session=PlanetWalkSession.new(current,function() return panelOpen end,function(message: string)
  if walkSession==session and not session.running then walkSession=nil end
  setNote(message)
  refreshButtons()
 end)
 walkSession=session
 if not session:start() then walkSession=nil end
 refreshButtons()
end

-- Opt-in source switch: only the server owns the canonical sheet.
local function onServerPlanet()
 if serverDefinition then
  abortLod()
  serverDefinition=nil
  if view.mode=="orbit" then stopCamera() end
  setNote("Modo local: F6 vuelve a usar tu semilla y tu ficha.")
 else
  local snapshot,definition,err=PlanetWorldClient.read()
  if not definition then setNote(err or "No hay planeta del servidor");return end
  abortLod()
  serverDefinition=definition
  startLod()
  if view.mode=="orbit" then fitOrbit(false) end
  setNote(string.format("Servidor · revisión %d · %s · semilla %s. La ficha de la izquierda sigue siendo local.",
   snapshot.revision,snapshot.planets[1].name,Seeds.format(definition.seed)))
 end
 refreshButtons()
end

-- "Aplicar" in the planet sheet: rebuilds once what is running with the sheet's values. The
-- quadtree is replaced in the same frame, so a flight keeps going over the new surface.
local function onApply()
  if serverDefinition then
    if ui then ui.sheet.setNote(paint(HEX.yellow, "Planeta del servidor: la ficha local no puede modificarlo. Vuelve a modo local para aplicar.")) end
    return
  end
  if walkSession then stopWalk() end
  local current = ui
  if current == nil then
    return
  end
  local sheet = current.sheet
  if PlanetBuilder.isChecking() or PlanetBuilder.isCycling() then
    sheet.setNote(paint(HEX.yellow, "Espera a que termine la prueba en marcha y vuelve a pulsar Aplicar."))
    return
  end
  if lod then
    local old = lod :: Lod
    lod = nil
    lodToken += 1
    old:destroy()
    startLod()
    if view.mode == "orbit" then
      fitOrbit(false)
    end
    sheet.setNote(paint(HEX.green, "Aplicado: el quadtree se rehace con los valores nuevos."))
  elseif RouteTest.isRunning() then
    RouteTest.abort()
    onRoute()
    sheet.setNote(paint(HEX.green, "Aplicado: el recorrido empieza de nuevo con los valores nuevos."))
  elseif PlanetBuilder.getDefinition() ~= nil or PlanetBuilder.isBuilding() then
    onGenerate()
    sheet.setNote(paint(HEX.green, "Aplicado: el planeta se genera de nuevo con los valores nuevos."))
  else
    sheet.take()
    sheet.setNote(paint(HEX.green, "Guardado. No hay nada en marcha: se usará al pulsar Generar, Quadtree o Sobrevuelo."))
  end
end

refreshButtons = function()
  local current = ui
  if current == nil then
    return
  end
  local hasPlanet = PlanetBuilder.getDefinition() ~= nil
  local routeOn = RouteTest.isRunning()
  local cyclingNow = PlanetBuilder.isCycling()
  local checkingNow = PlanetBuilder.isChecking()
  local buildingNow = PlanetBuilder.isBuilding()
  setButtonEnabled(current.generateButton, not checkingNow and not cyclingNow)
  setButtonEnabled(current.clearButton, hasPlanet or routeOn or cyclingNow or buildingNow)
  setButtonEnabled(current.viewButton, view.mode ~= "none" or activeDefinition() ~= nil)
  current.viewButton.Text = if view.mode ~= "none" then "Volver a la cámara" else "Ver planeta"
  setButtonEnabled(
    current.checkButton,
    hasPlanet and not buildingNow and not checkingNow and not cyclingNow and PlanetBuilder.getLastResult() ~= nil
  )
  setButtonEnabled(current.cyclesButton, not checkingNow and not cyclingNow and not routeOn)
  setButtonEnabled(current.routeButton, not checkingNow and not cyclingNow)
  current.routeButton.Text = if routeOn then "Parar recorrido" else "Recorrido"
  local lodOn = lod ~= nil
  setButtonEnabled(current.lodButton, not checkingNow and not cyclingNow)
  current.lodButton.Text = if lodOn then "Parar quadtree" else "Quadtree"
  setButtonEnabled(current.lodCheckButton, lodOn)
  setButtonEnabled(current.flightButton, not checkingNow and not cyclingNow)
  current.flightButton.Text = if view.mode == "flight" then "Parar sobrevuelo" else "Sobrevuelo"
  setButtonEnabled(current.walkButton, walkSession~=nil or (not checkingNow and not cyclingNow and not routeOn))
  current.walkButton.Text = if walkSession then (if walkSession.active then "Salir de caminar" else "Cancelar descenso") else "Caminar planeta"
  setButtonEnabled(current.serverButton, not checkingNow and not cyclingNow)
  current.serverButton.Text = if serverDefinition then "Volver a planeta local" else "Cargar planeta del servidor"
end

local function setPanelOpen(open: boolean)
  local current = ui
  if current == nil or open == panelOpen then
    return
  end
  panelOpen = open
  current.gui.Enabled = open
  if open then
    savedMouse = { behavior = UserInputService.MouseBehavior, icon = UserInputService.MouseIconEnabled }
    freeMouse()
    refreshButtons()
  else
    stopCamera()
    local saved = savedMouse
    savedMouse = nil
    if saved and player:GetAttribute(FREECAM_ATTRIBUTE) ~= true then
      UserInputService.MouseBehavior = saved.behavior
      UserInputService.MouseIconEnabled = saved.icon
    end
  end
end

-- ── Window ──
local function buildGui(): Ui
  local playerGui = player:WaitForChild("PlayerGui")
  local existing = playerGui:FindFirstChild("PlanetLab")
  if existing then
    existing:Destroy()
  end

  local gui: ScreenGui = make("ScreenGui", {
    Name = "PlanetLab",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 20,
    Enabled = false,
    Parent = playerGui,
  })
  -- anchored at the top; it scrolls when it is taller than the screen
  local window: ScrollingFrame = make("ScrollingFrame", {
    Name = "Window",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -WINDOW_MARGIN, 0, WINDOW_MARGIN),
    Size = UDim2.fromOffset(WINDOW_WIDTH, 200),
    CanvasSize = UDim2.fromOffset(0, 0),
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = COLOR.outline,
    VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
    ElasticBehavior = Enum.ElasticBehavior.Never,
    BackgroundColor3 = COLOR.window,
    BackgroundTransparency = 0.04,
    BorderSizePixel = 0,
    Parent = gui,
  })
  addStroke(window, COLOR.outline)
  make("UIPadding", {
    PaddingTop = UDim.new(0, WINDOW_PADDING),
    PaddingBottom = UDim.new(0, WINDOW_PADDING),
    PaddingLeft = UDim.new(0, WINDOW_PADDING),
    PaddingRight = UDim.new(0, WINDOW_PADDING),
    Parent = window,
  })
  local layout: UIListLayout = make("UIListLayout", {
    Padding = UDim.new(0, 7),
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = window,
  })
  local function resizeWindow()
    local content = layout.AbsoluteContentSize.Y + WINDOW_PADDING * 2
    local camera = Workspace.CurrentCamera
    local maxHeight = math.max(200, camera.ViewportSize.Y - GuiService:GetGuiInset().Y - WINDOW_MARGIN * 2)
    window.CanvasSize = UDim2.fromOffset(0, content)
    window.Size = UDim2.fromOffset(WINDOW_WIDTH, math.min(content, maxHeight))
  end
  layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resizeWindow)
  Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resizeWindow)

  local order = 0
  local function nextOrder(): number
    order += 1
    return order
  end
  local function section(text: string)
    local label = makeText(window, nextOrder(), text, FONT_BOLD, 11, COLOR.label)
    label.RichText = false
  end

  -- Header
  local header = makeRow(window, nextOrder(), 20)
  make("TextLabel", {
    Text = "PLANETAS · FASES 1 A 6",
    FontFace = FONT_BOLD,
    TextSize = 15,
    TextColor3 = COLOR.title,
    TextXAlignment = Enum.TextXAlignment.Left,
    BackgroundTransparency = 1,
    Size = UDim2.new(1, -46, 1, 0),
    LayoutOrder = 1,
    Parent = header,
  })
  make("TextLabel", {
    Text = "F6",
    FontFace = FONT_MEDIUM,
    TextSize = 12,
    TextColor3 = COLOR.dim,
    TextXAlignment = Enum.TextXAlignment.Right,
    BackgroundTransparency = 1,
    Size = UDim2.new(0, 40, 1, 0),
    LayoutOrder = 2,
    Parent = header,
  })
  makeText(
    window,
    nextOrder(),
    "Planeta local o ficha del servidor, activados desde este panel. Se dibuja debajo del origen, a 1,000 studs. La ficha editable a la izquierda controla solo el modo local.",
    FONT_REGULAR,
    12,
    COLOR.dim
  )

  -- Seed
  section("SEMILLA")
  local seedRow = makeRow(window, nextOrder(), 30)
  local seedBox: TextBox = make("TextBox", {
    Name = "Seed",
    Text = Seeds.format(Seeds.random()),
    PlaceholderText = "número o texto",
    PlaceholderColor3 = COLOR.dim,
    ClearTextOnFocus = false,
    FontFace = FONT_MEDIUM,
    TextSize = 14,
    TextColor3 = COLOR.title,
    TextXAlignment = Enum.TextXAlignment.Left,
    BackgroundColor3 = COLOR.panel,
    BorderSizePixel = 0,
    Size = UDim2.new(1, -104, 1, 0),
    LayoutOrder = 1,
    Parent = seedRow,
  })
  addStroke(seedBox, COLOR.outline)
  make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = seedBox })
  makeButton(seedRow, "Aleatoria", UDim2.new(0, 98, 1, 0), false, 2, function()
    local current = ui
    if current then
      current.seedBox.Text = Seeds.format(Seeds.random())
    end
  end)
  local seedNote = makeText(window, nextOrder(), "", FONT_REGULAR, 12, COLOR.dim)

  -- Radius (selects the coarsest detail Roblox accepts for it)
  section("RADIO (STUDS)")
  local radiusLabels: { string } = {}
  for i, radius in PlanetDefinition.TEST_RADII do
    radiusLabels[i] = formatNumber(radius)
  end
  local selectRadius = makeToggleRow(window, nextOrder(), radiusLabels, 1, function(index: number)
    selectedRadius = PlanetDefinition.TEST_RADII[index]
    local minimum = MIN_DETAIL_FOR_RADIUS[selectedRadius]
    local current = ui
    if minimum and current then
      selectedDetail = minimum
      current.selectDetail(minimum)
    end
    updateDetailNote()
    if current then
      current.sheet.refresh()
    end
  end)

  -- Detail
  section("DETALLE DEL PLANETA ENTERO")
  local detailLabels: { string } = {}
  for i, option in DETAIL_OPTIONS do
    detailLabels[i] = option.label
  end
  local selectDetail = makeToggleRow(window, nextOrder(), detailLabels, selectedDetail, function(index: number)
    selectedDetail = index
    updateDetailNote()
  end)
  local detailNote = makeText(window, nextOrder(), "", FONT_REGULAR, 12, COLOR.dim)

  -- Colour and atmosphere
  section("COLOR")
  -- two rows, one choice: the climate views (4b.1) do not fit in the first row
  local selectSurfaceColor: (number) -> ()
  local selectClimateColor: (number) -> ()
  local function colorChosen()
    if PlanetBuilder.getDefinition() or lod ~= nil then
      setNote("El color nuevo se verá al volver a generar o al pulsar Aplicar.")
    end
  end
  selectSurfaceColor = makeToggleRow(window, nextOrder(), { "Biomas", "Altura", "Trozos", "Nivel" }, 1, function(index: number)
    colorMode = if index == 1 then "biomes" elseif index == 2 then "height" elseif index == 3 then "chunks" else "levels"
    selectClimateColor(0)
    colorChosen()
  end)
  selectClimateColor = makeToggleRow(window, nextOrder(), { "Temperatura", "Humedad" }, 0, function(index: number)
    colorMode = if index == 1 then "temperature" else "humidity"
    selectSurfaceColor(0)
    colorChosen()
  end)
  section("ATMÓSFERA (SOLO EN TU PANTALLA)")
  makeToggleRow(window, nextOrder(), { "Con", "Sin" }, 1, function(index: number)
    atmosphereOff = index == 2
    applyAtmosphere()
  end)

  -- Phase 1 actions
  local half = UDim2.new(0.5, -3, 1, 0)
  local actionsA = makeRow(window, nextOrder(), 32)
  local generateButton = makeButton(actionsA, "Generar", half, true, 1, onGenerate)
  local clearButton = makeButton(actionsA, "Borrar", half, false, 2, onClear)
  local actionsB = makeRow(window, nextOrder(), 32)
  local viewButton = makeButton(actionsB, "Ver planeta", half, false, 1, onView)
  local checkButton = makeButton(actionsB, "Comprobar", half, false, 2, onCheck)

  -- Phase 2 memory tests
  section("PRUEBAS DE MEMORIA (FASE 2)")
  makeText(
    window,
    nextOrder(),
    "Ciclos arma y borra el planeta entero varias veces. Recorrido carga y libera trozos alrededor de un punto que viaja por el planeta. En Studio la memoria es aproximada: las cifras buenas salen del juego publicado.",
    FONT_REGULAR,
    12,
    COLOR.dim
  )
  section("VUELTAS DE CICLOS")
  local cycleLabels: { string } = {}
  for i, cycles in CYCLE_OPTIONS do
    cycleLabels[i] = formatNumber(cycles)
  end
  makeToggleRow(window, nextOrder(), cycleLabels, 2, function(index: number)
    selectedCycles = CYCLE_OPTIONS[index]
  end)
  section("VELOCIDAD DEL RECORRIDO Y DEL SOBREVUELO (STUDS/S)")
  local speedLabels: { string } = {}
  for i, speed in RouteTest.SPEEDS do
    speedLabels[i] = formatNumber(speed)
  end
  makeToggleRow(window, nextOrder(), speedLabels, 2, function(index: number)
    selectedSpeed = RouteTest.SPEEDS[index]
  end)
  local actionsC = makeRow(window, nextOrder(), 32)
  local cyclesButton = makeButton(actionsC, "Ciclos", half, false, 1, onCycles)
  local routeButton = makeButton(actionsC, "Recorrido", half, false, 2, onRoute)

  -- Phase 3 quadtree
  section("QUADTREE (FASE 3)")
  makeText(
    window,
    nextOrder(),
    "El detalle sigue a la cámara: vuela con la Freecam (Shift + P, con el panel cerrado) o usa Sobrevuelo. El color «Nivel» muestra los anillos de detalle.",
    FONT_REGULAR,
    12,
    COLOR.dim
  )
  section("DISTANCIA DE CAMBIO DE DETALLE")
  makeToggleRow(window, nextOrder(), { "Corta", "Media", "Larga" }, 2, function(index: number)
    selectedSplit = TerrainLOD.SPLIT_FACTORS[index]
    local current = lod
    if current then
      current:setSplitFactor(selectedSplit)
    end
  end)
  section("ALTURA DEL SOBREVUELO (STUDS)")
  local altitudeLabels: { string } = {}
  local altitudeNames = { "Suelo", "Baja", "Alta" }
  for i, altitude in FLIGHT_ALTITUDES do
    altitudeLabels[i] = altitudeNames[i] .. " · " .. formatNumber(altitude)
  end
  makeToggleRow(window, nextOrder(), altitudeLabels, 2, function(index: number)
    selectedAltitude = FLIGHT_ALTITUDES[index]
  end)
  -- Phase 4c.3 switches, applied at once (also during a flight)
  section("MATERIALES")
  makeToggleRow(window, nextOrder(), { "Con", "Sin" }, 1, function(index: number)
    materialsOff = index == 2
    local current = lod
    if current then
      current:setMaterials(not materialsOff)
    end
  end)
  section("CAPAS DE MATERIAL")
  makeToggleRow(window, nextOrder(), { "Con", "Sin" }, 1, function(index: number)
    overlaysOff = index == 2
    local current = lod
    if current then
      current:setOverlays(not overlaysOff)
    end
  end)
  makeText(
    window,
    nextOrder(),
    "Materiales: el material de cada trozo del quadtree. Capas: hasta dos materiales más, con degradado, en los trozos cercanos (no con los materiales apagados). Se cambian al momento, también en un sobrevuelo.",
    FONT_REGULAR,
    12,
    COLOR.dim
  )
  local actionsD = makeRow(window, nextOrder(), 32)
  local lodButton = makeButton(actionsD, "Quadtree", half, false, 1, onQuadtree)
  local lodCheckButton = makeButton(actionsD, "Comprobar quadtree", half, false, 2, onLodCheck)
  local actionsE = makeRow(window, nextOrder(), 32)
  local flightButton = makeButton(actionsE, "Sobrevuelo", UDim2.new(1, 0, 1, 0), false, 1, onFlight)
  local actionsWalk = makeRow(window, nextOrder(), 32)
  local walkButton = makeButton(actionsWalk, "Caminar planeta", UDim2.new(1, 0, 1, 0), false, 1, onWalk)
  section("PLANETA DEL SERVIDOR · FASE 6")
  makeText(window, nextOrder(), "Ficha común por servidor. Cada cliente construye el mismo planeta al activarlo; la semilla y la ficha local de F6 siguen separadas.", FONT_REGULAR, 12, COLOR.dim)
  local serverRow = makeRow(window, nextOrder(), 32)
  local serverButton = makeButton(serverRow, "Cargar planeta del servidor", UDim2.new(1, 0, 1, 0), false, 1, onServerPlanet)
  make("Frame", {
    Name = "Divider",
    Size = UDim2.new(1, 0, 0, 1),
    BackgroundColor3 = COLOR.box,
    BorderSizePixel = 0,
    LayoutOrder = nextOrder(),
    Parent = window,
  })
  local statusLabel = makeText(window, nextOrder(), "", FONT_REGULAR, 13, COLOR.text)
  statusLabel.LineHeight = 1.15

  -- Report of the last test, selectable to copy it
  local reportLabel = makeText(window, nextOrder(), "INFORME · SELECCIÓNALO Y CÓPIALO CON CTRL + C", FONT_BOLD, 11, COLOR.label)
  reportLabel.RichText = false
  reportLabel.Visible = false
  local reportBox: TextBox = make("TextBox", {
    Name = "Report",
    Text = "",
    TextEditable = false,
    ClearTextOnFocus = false,
    MultiLine = true,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    FontFace = FONT_REGULAR,
    TextSize = 12,
    TextColor3 = COLOR.bold,
    BackgroundColor3 = COLOR.panel,
    BorderSizePixel = 0,
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    LayoutOrder = nextOrder(),
    Visible = false,
    Parent = window,
  })
  addStroke(reportBox, COLOR.outline)
  make("UIPadding", {
    PaddingTop = UDim.new(0, 6),
    PaddingBottom = UDim.new(0, 6),
    PaddingLeft = UDim.new(0, 8),
    PaddingRight = UDim.new(0, 8),
    Parent = reportBox,
  })

  makeText(
    window,
    nextOrder(),
    "Vista del planeta: clic derecho y arrastra para girar · rueda para acercar o alejar (también en el recorrido).",
    FONT_REGULAR,
    12,
    COLOR.dim
  )

  -- Planet sheet (Phase 4), to the left of the panel
  local sheet = PlanetSheet.build(gui, {
    rightOffset = WINDOW_MARGIN + WINDOW_WIDTH + WINDOW_GAP,
    top = WINDOW_MARGIN,
    margin = WINDOW_MARGIN,
    getRadius = function(): number
      return selectedRadius
    end,
  getSeed = function(): number
   local seed=Seeds.fromText(seedBox.Text)
   if seed==nil then
    seed=Seeds.random()
    seedBox.Text=Seeds.format(seed)
   end
   return seed
  end,
  setRadius = function(radius:number)
   for index,available in PlanetDefinition.TEST_RADII do
    if available==radius then
     selectedRadius=radius
     selectRadius(index)
     local minimum=MIN_DETAIL_FOR_RADIUS[radius]
     if minimum then
      selectedDetail=minimum
      selectDetail(minimum)
     end
     updateDetailNote()
     return
    end
   end
   error("Unsupported preset radius")
  end,
    onApply = onApply,
  })

  seedBox:GetPropertyChangedSignal("Text"):Connect(updateSeedNote)
  seedBox.FocusLost:Connect(function(enterPressed: boolean)
    if enterPressed then
      onGenerate()
    end
  end)
  task.defer(resizeWindow)

  return {
    gui = gui,
    seedBox = seedBox,
    seedNote = seedNote,
    detailNote = detailNote,
    statusLabel = statusLabel,
    reportLabel = reportLabel,
    reportBox = reportBox,
    generateButton = generateButton,
    clearButton = clearButton,
    viewButton = viewButton,
    checkButton = checkButton,
    cyclesButton = cyclesButton,
    routeButton = routeButton,
    lodButton = lodButton,
    lodCheckButton = lodCheckButton,
    flightButton = flightButton,
    walkButton = walkButton,
    serverButton = serverButton,
    selectRadius = selectRadius,
    selectDetail = selectDetail,
    sheet = sheet,
  }
end

-- ── Input ──
local function onInputBegan(input: InputObject, processed: boolean)
  if input.KeyCode == TOGGLE_KEY and not processed then
    setPanelOpen(not panelOpen)
    return
  end
  if view.mode == "orbit" and input.UserInputType == Enum.UserInputType.MouseButton2 and not processed then
    view.dragging = true
    UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
  end
end

local function onInputEnded(input: InputObject)
  if input.UserInputType == Enum.UserInputType.MouseButton2 then
    endDrag()
  end
end

local function onInputChanged(input: InputObject, processed: boolean)
  if processed or input.UserInputType ~= Enum.UserInputType.MouseWheel then
    return
  end
  if view.mode == "orbit" then
    view.distance = math.clamp(view.distance * (1 - input.Position.Z * ZOOM_STEP), view.minDistance, view.maxDistance)
  elseif view.mode == "follow" then
    view.followScale = math.clamp(view.followScale * (1 - input.Position.Z * ZOOM_STEP), 0.25, 6)
  end
end

function PlanetLab.init()
  if started then
    return
  end
  started = true
  ui = buildGui()
  updateSeedNote()
  updateDetailNote()
  renderStatus()
  refreshButtons()
  PlanetWorldClient.observe(function()
    local old=serverDefinition
    if not old then return end
    local snapshot,definition,err=PlanetWorldClient.read()
    if not definition then
      abortLod()
      serverDefinition=nil
      setNote(err or "La ficha del servidor dejó de estar disponible.")
    elseif definition.identity~=old.identity then
      local wasRunning=lod~=nil
      abortLod()
      serverDefinition=definition
      if wasRunning then
        startLod()
        if view.mode=="orbit" then fitOrbit(false) end
      end
      setNote(string.format("Ficha del servidor actualizada · revisión %d.",snapshot.revision))
    else
      serverDefinition=definition
    end
    refreshButtons()
  end)
  UserInputService.InputBegan:Connect(onInputBegan)
  UserInputService.InputEnded:Connect(onInputEnded)
  UserInputService.InputChanged:Connect(onInputChanged)
  -- Start the server-owned surface on entry to a ship. The F6 lab and its tests
  -- take priority, and leaving Flight releases this scene without changing Flight itself.
  local sceneElapsed = 0
  RunService.Heartbeat:Connect(function(dt)
    sceneElapsed += dt
    if sceneElapsed < 0.5 then return end
    sceneElapsed = 0
    if lod or view.mode ~= "none" or player:GetAttribute(FLIGHT_ATTRIBUTE) ~= true
      or player:GetAttribute(FREECAM_ATTRIBUTE) == true
      or PlanetBuilder.isBuilding() or PlanetBuilder.isCycling()
      or PlanetBuilder.getDefinition() ~= nil or RouteTest.isRunning() then
      stopSceneLod()
      return
    end
    local _, definition = PlanetWorldClient.read()
    if not definition then
      stopSceneLod()
      return
    end
    if sceneLod and sceneLod.definition.identity == definition.identity then return end
    stopSceneLod()
    sceneLod = TerrainLOD.new(definition, PlanetRuntime.scheduler, PlanetRuntime.rootFolder(),
      "biomes", function(): Vector3
        local camera = Workspace.CurrentCamera
        return if camera then camera.CFrame.Position else Vector3.zero
      end, TerrainLOD.DEFAULT_SPLIT_FACTOR, { materials = true, overlays = true })
  end)
  -- The orbital image hands drawing back only after near ground and sea are ready.
  local orbitalGui = player:WaitForChild("PlayerGui")
  local orbitalNearReady = false
  local orbitalNextCheck = 0
  RunService:BindToRenderStep("PlanetGenOrbitalPlanet", Enum.RenderPriority.Camera.Value + 2, function()
    local current = lod or sceneLod
    local inFlight = current ~= nil and view.mode == "none"
      and (current == sceneLod or (serverDefinition ~= nil and current.definition.identity == serverDefinition.identity))
      and player:GetAttribute(FLIGHT_ATTRIBUTE) == true
      and player:GetAttribute(FREECAM_ATTRIBUTE) ~= true
    if current == nil or (view.mode ~= "orbit" and not inFlight) then
      if current then current:setOrbitalDormant(false); current:setOrbitalOpacity(0) end
      if orbital then orbital:destroy(); orbital = nil end
      orbitalNearReady = false
      return
    end
    local definition = current.definition
    local camera = Workspace.CurrentCamera
    if camera == nil then return end
    local centre = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
    local distance = (camera.CFrame.Position - centre).Magnitude
    -- Hysteresis keeps the sky-only and full orbital views from rebuilding
    -- repeatedly when the ship hovers around the handoff distance.
    local switchAt = if orbital and orbital.skyOnly then 3.4 else if orbital then 3.0 else 3.2
    local skyOnly = inFlight and distance < definition.radius * switchAt
    if orbital and (orbital.definition.identity ~= definition.identity or orbital.mode ~= current.mode
      or orbital.skyOnly ~= skyOnly) then
      orbital:destroy()
      orbital = nil
      current:setOrbitalOpacity(0)
      orbitalNearReady = false
    end
    if not orbital and distance < definition.radius * 3.2 and not skyOnly then
      current:setOrbitalDormant(false)
      current:setOrbitalOpacity(0)
      return
    end
    if not orbital then
      orbital = OrbitalPlanet.new(definition, orbitalGui, current.mode, skyOnly)
      if skyOnly then
        orbital:build()
      else
        local building = orbital
        task.spawn(function()
          local ok, reason = building:build()
          if not ok and not building.destroyed then
            warn("[Planets][OrbitalPlanet] " .. tostring(reason))
          end
        end)
      end
    end
    if not orbital.ready then
      current:setOrbitalDormant(false)
      current:setOrbitalOpacity(0)
      return
    end
    if inFlight then
      local character = player.Character
      local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
      local seat = if humanoid then humanoid.SeatPart else nil
      local ship = if seat then Config.getOrbitalShip(seat) else nil
      local foreground = {}
      local overflow = false
      if ship then
        table.insert(foreground, ship)
        local seen = { [ship] = true }
        local viewport = camera.ViewportSize
        local focal = viewport.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
        local function addVisible(model)
          if not model:IsA("Model") or not model:IsDescendantOf(Workspace) or seen[model] then return end
          seen[model] = true
          local pivot = model:GetPivot().Position
          local projected = camera:WorldToViewportPoint(pivot)
          local radius = model:GetExtentsSize().Magnitude * 0.5
          if projected.Z <= 0 or projected.Z > distance + definition.radius + radius then return end
          local margin = radius * focal / math.max(projected.Z, 1)
          if projected.X < -margin or projected.Y < -margin
            or projected.X > viewport.X + margin or projected.Y > viewport.Y + margin then return end
          if #foreground >= 8 then overflow = true; return end
          table.insert(foreground, model)
        end
        for _, other in Config.getOrbitalForeground() do addVisible(other) end
        for _, structure in CollectionService:GetTagged("PlanetOrbitalForeground") do addVisible(structure) end
      end
      if not ship or overflow or not orbital:setForeground(foreground, centre) then
        current:setOrbitalDormant(false)
        current:setOrbitalOpacity(0)
        orbital:update(camera, centre, 0)
        return
      end
    else
      orbital:setForeground({}, centre)
    end
    local destinationSnapshot = nil
    if inFlight then destinationSnapshot = PlanetWorldClient.read() end
    orbital:setDestinations(destinationSnapshot)
    if orbital.skyOnly then
      orbital:setDistantVisibility(camera)
      current:setOrbitalDormant(false)
      current:setOrbitalOpacity(0)
      orbital:update(camera, centre, 1)
      orbitalNearReady = false
      return
    end
    local t = math.clamp((distance / definition.radius - 3.2) / 1.8, 0, 1)
    t = t * t * (3 - 2 * t)
    if t >= 1 then
      current:setOrbitalOpacity(1)
      current:setOrbitalDormant(true)
      orbital:update(camera, centre, 1)
      orbitalNearReady = false
      return
    end
    current:setOrbitalDormant(false)
    if distance < definition.radius * 1.5 then
      -- A viewport camera inside the small sphere can no longer cover missing near tiles.
      current:setOrbitalOpacity(0)
      orbital:update(camera, centre, 0)
      orbitalNearReady = false
      return
    end
    if not orbitalNearReady then
      -- Make the near sea eligible to rebuild while the orbital image still covers it.
      current:setOrbitalOpacity(0)
      orbital:update(camera, centre, 1)
      if os.clock() >= orbitalNextCheck then
        orbitalNextCheck = os.clock() + 0.25
        orbitalNearReady = current:orbitalSurfaceReady()
      end
      return
    end
    current:setOrbitalOpacity(t)
    orbital:update(camera, centre, t)
  end)
  -- Water continues loading after a fixed planet's terrain has finished.
  local seaStatusElapsed = 0
  RunService.Heartbeat:Connect(function(dt)
    seaStatusElapsed += dt
    if seaStatusElapsed >= 0.5 then
      seaStatusElapsed = 0
      if panelOpen and status.header ~= "" then renderStatus() end
    end
  end)
end

-- For checks in Play: use the same actions as the F6 controls.
function PlanetLab.setOpen(open: boolean)
  setPanelOpen(open)
end

function PlanetLab.setWalking(on: boolean)
  if (walkSession~=nil)~=on then onWalk() end
end

function PlanetLab.walkStatus()
  local session=walkSession
  local root=session and session.root
  local hit=if root and session.lod.running then session.lod:contact(root.Position) else nil
  return {running=session~=nil,active=session~=nil and session.active or false,
    waiting=session~=nil and session.motor~=nil and session.motor.waiting or false,
    swimming=session~=nil and session.motor~=nil and session.motor.swimming or false,
    waveOffset=session~=nil and session.motor~=nil and session.motor.waveOffset or 0,
    grounded=session~=nil and session.motor~=nil and session.motor.lastGrounded or false,
    clearance=hit and hit.clearance or nil,key=hit and hit.key or nil}
end

return PlanetLab
