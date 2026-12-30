<p align="center">
  <img src="docs/assets/banner.png" alt="Planet Generator for Roblox" width="100%">
</p>

<h1 align="center">Planet Generator for Roblox</h1>

<p align="center">
  <b>A complete procedural planet system for Roblox, written in Luau.</b><br>
  One seed in, a whole spherical planet out: terrain, climate, biomes, ocean, PBR materials,
  a quadtree of level-of-detail chunks, walking on the surface and an orbital view.
</p>

<p align="center">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue.svg"></a>
  <img alt="Language: Luau" src="https://img.shields.io/badge/language-Luau-00A2FF.svg">
  <img alt="Platform: Roblox" src="https://img.shields.io/badge/platform-Roblox-FF3C1F.svg">
  <img alt="Version" src="https://img.shields.io/badge/version-0.2.0-success.svg">
  <img alt="Dependencies: none" src="https://img.shields.io/badge/dependencies-none-lightgrey.svg">
</p>

<p align="center">
  <a href="https://discord.gg/nMMUrqnY57"><img alt="Discord: Safix Studios" src="https://img.shields.io/badge/Discord-Safix%20Studios-5865F2?logo=discord&logoColor=white"></a>
  <a href="https://safix.lat"><img alt="Website: safix.lat" src="https://img.shields.io/badge/web-safix.lat-0ea5e9"></a>
  <a href="https://starwake.lat"><img alt="Website: starwake.lat" src="https://img.shields.io/badge/web-starwake.lat-7c3aed"></a>
</p>

> **Espanol:** generador de planetas procedurales para Roblox. Una semilla en una tabla produce el planeta entero: relieve, clima, biomas, mar, mallas, niveles de detalle, superficie sincronizada, caminar y vista orbital. Sin dependencias externas. Documentacion completa por etapas en `docs/` (en espanol).

---

## Why this project

Most procedural terrain in Roblox is flat and limited to one map. Planet Generator builds **whole spheres**:

- **Deterministic:** server and every client compute the same planet bit for bit from one 32-bit seed.
- **Smooth LOD:** a quadtree over a cube-sphere gives finer chunks close to the camera and coarser chunks far away.
- **Full stack:** height, climate, biomes, vertex colors, optional PBR materials, animated ocean, water swimming, a player motor that walks around a sphere, and an orbital view with distant bodies.
- **Zero dependencies:** drop three folders into your place and it runs. No external modules, no services, no cloud.
- **Configurable:** material folder, player attributes, tags and keys live in one `Config` module.

## Showcase

Real captures from the generator running in Roblox Studio. Every view below comes from the same system:
one seed, one planet, streamed chunks and optional PBR materials.

<p align="center">
  <img src="docs/assets/showcase/collage.jpg" alt="Planet Generator showcase: orbital view, alpine peak, snow plains, green coast and misty highlands" width="100%">
</p>

| View | What it shows |
|---|---|
| Orbital view | The planet as a sphere from space: ridges, basins, coast and the curved horizon |
| Alpine peak | Mountain relief with biome color by height and slope (grass low, gray rock high) |
| Snow plains | Cold biome: smooth snow fields with crater rings and soft shading |
| Green coast | Temperate terrain with grass, a lake or sea inlet and water color by depth |
| Misty highlands | Large mountain range with haze and layered ridges in the distance |

Full-size images and notes: [`docs/galeria.md`](docs/galeria.md).

## Features

| Area | What you get |
|---|---|
| Math core | Exact 32-bit `Seeds`, cube-sphere mapping, chunk addressing and neighbour keys |
| Planet sheet | Typed definition, presets and validation checks (`PlanetDefinition`, `PlanetPresets`, `PlanetChecks`) |
| Terrain | Fractal relief, coast, sea floor, normals and slope (`Relief`, `PlanetField`) |
| Climate | Temperature, humidity, biome table and per-vertex color (`Climate`, `Biomes`) |
| Chunks | Deterministic chunk data, LRU cache, mesh builder with vertex colors and optional PBR material variants, ocean meshes (`ChunkGenerator`, `ChunkCache`, `MeshBuilder`, `Materials`, `Sea`, `SeaMesh`) |
| Streaming | Memory budget, chunk scheduler, parallel chunk data in `Actor`s, chunk streamer, quadtree LOD with sealed horizon ring (`MeshBudget`, `ChunkScheduler`, `ChunkWorkers`, `ChunkStreamer`, `TerrainLOD`, `SealedRing`, `SeaRenderer`) |
| Server | Canonical world snapshot (schema v2, 2 to 6 bodies) replicated as JSON, surface authority (`PlanetWorld*`) |
| Gameplay | Walk and swim on the planet with a fallback keyboard input (`PlanetWalk*`, `WalkInput`) |
| Space | Orbital planet view, distant body markers, coordinate frames and scene rebasing for multi-body systems (`Orbital*`, `DistantBody*`, `CoordinateFrames`, `SceneRebase`, `EntityFrameStream`, `SimulationRegions`) |
| Dev tools | In-game test panel on **F6** with planet sheet, memory tests, LOD checks, fly-over, walking and server planet loading |

## How it works

```
ReplicatedStorage.PlanetGenerator      pure math and shared data (no world parts)
        |  Seeds -> CubeSphere -> ChunkAddress -> PlanetDefinition
        |  Relief -> PlanetField -> Climate -> Biomes -> ChunkGenerator
        v
ServerScriptService.PlanetGenerator    world sheet + surface authority
        |  WorldSnapshot (JSON StringValue in ReplicatedStorage)
        v
StarterPlayerScripts.PlanetGenerator   streaming and rendering on the client
           PlanetRuntime -> ChunkScheduler -> ChunkWorkers (Actors) / ChunkCache
           TerrainLOD (quadtree) -> MeshBuilder / SealedRing / SeaRenderer
           PlanetWalk* (character), Orbital* (space view), PlanetLab (F6 tests)
```

A chunk flows like this: `TerrainLOD` picks it from the camera -> `ChunkScheduler` asks the cache, an Actor worker or the main thread -> `ChunkGenerator` returns numbers (heights, colors, surfaces, edges) -> `MeshBuilder` turns them into a `MeshPart` -> the quadtree links neighbours and frees what the budget no longer allows.

## Quick start

### With Rojo

```bash
git clone https://github.com/Safirux/starwake-planets.git
cd starwake-planets
rojo serve
```

Open your place in Studio, connect the Rojo plugin and sync. `default.project.json` creates the three `PlanetGenerator` folders in the right services.

### Manual copy

Copy the three folders from `src/` into your place:

| From `src/` | To | Instances |
|---|---|---|
| `ReplicatedStorage/PlanetGenerator` | `ReplicatedStorage.PlanetGenerator` | module scripts |
| `ServerScriptService/PlanetGenerator` | `ServerScriptService.PlanetGenerator` | server modules + `PlanetWorldServer` Script |
| `StarterPlayer/StarterPlayerScripts/PlanetGenerator` | `StarterPlayer.StarterPlayerScripts.PlanetGenerator` | client modules + `PlanetsClient` LocalScript + `Workers` folder |

File suffixes map to instance classes: `X.luau` -> ModuleScript, `X.server.luau` -> Script, `X.client.luau` -> LocalScript. `Workers/ChunkWorkerTemplate` is an `Actor` containing the `ChunkWorker` LocalScript (the Rojo layout uses `init.meta.json` for it).

### Try it

1. Press **Play** in Studio.
2. Press **F6** to open the test panel.
3. Press **Generar** and **Ver planeta** (*Generate*, *View planet*).
4. Try **Sobrevuelo** (*Fly-over*) or **Caminar planeta** (*Walk planet*).

If you use the F6 panel, it is optional: remove `PlanetLab`, `PlanetSheet`, `LabUi`, `RouteTest`, `PlanetBuilder` and `PlanetsClient` to ship without it.

## Configuration

Everything a place may want to change lives in `ReplicatedStorage.PlanetGenerator.Config`:

```lua
local Config = {
    MaterialFolder = "PlanetMaterials",    -- MaterialService folder with _T5 / _T20 MaterialVariants
    Attributes = {
        FlightActive = "FlightActive",
        FreecamActive = "FreecamActive",
        PlanetWalkActive = "PlanetWalkActive",
        Swimming = "PlanetSwimming",
    },
    Tags = { OrbitalForeground = "PlanetOrbitalForeground" },
    WalkInputContext = "PlanetWalk",       -- optional InputContext in ReplicatedStorage.Inputs
    Keys = { -- fallback keys when the InputContext does not exist
        Forward = Enum.KeyCode.W, Back = Enum.KeyCode.S,
        Left = Enum.KeyCode.A, Right = Enum.KeyCode.D,
        Jump = Enum.KeyCode.Space, Dive = Enum.KeyCode.LeftControl,
    },
}
```

Optional hooks for your own game:

```lua
function Config.getOrbitalForeground(): { Instance } return {} end
function Config.getOrbitalShip(seat: BasePart): Model? return nil end
```

- **Materials are optional.** Without a `MaterialService.PlanetMaterials` folder, chunks render with `SmoothPlastic`. With it, chunks use your `MaterialVariant` copies (`<baseName>_T5` near, `<baseName>_T20` far).
- **No flight system needed.** Walking stops automatically when the attributes `FlightActive` or `FreecamActive` are `true`; while walking, the system sets `PlanetWalkActive` so your camera can yield.
- **No input system needed.** Without a matching `InputContext`, walking uses WASD + Space + Ctrl and the mouse.

See [`docs/02-configuracion.md`](docs/02-configuracion.md) for every field.

## Documentation

| Document | Content |
|---|---|
| [`docs/00-inicio.md`](docs/00-inicio.md) | Reading map and where each file lives |
| [`docs/01-instalacion.md`](docs/01-instalacion.md) | Rojo or manual install, first planet |
| [`docs/02-configuracion.md`](docs/02-configuracion.md) | `Config`, materials, attributes, keys |
| [`docs/03-arquitectura.md`](docs/03-arquitectura.md) | Layers, modules and data flow |
| [`docs/galeria.md`](docs/galeria.md) | Screenshots gallery with captions (Spanish) |
| [`docs/testing.md`](docs/testing.md) | How to run and extend the tests (Studio-based) |
| [`docs/etapas/01-nucleo-matematico.md`](docs/etapas/01-nucleo-matematico.md) ... [`13-panel-de-pruebas.md`](docs/etapas/13-panel-de-pruebas.md) | One document per stage: purpose, files, flow, config, example, limits |
- [Limitations and Integration Requirements](docs/limitations.md)

Each stage document follows the same shape so you can read only what you need.

## Performance notes

- Chunk data is computed in parallel on `Actor` workers; before workers are ready, or if a job fails, the scheduler computes on the main thread. The system was designed for 32 x 32 chunk grids and four workers.
- `MeshBudget` bounds the number of parts and memory. The quadtree frees far chunks as you move.
- Freezing or shortening distant work is a matter of changing constants in `ChunkScheduler` and `MeshBudget`.

## Project status and roadmap

Version **0.2.0**: generalized, dependency-free release. See [`CHANGELOG.md`](CHANGELOG.md).

Planned or welcome contributions:

- Example places and simple integration snippets beyond the F6 panel.
- Automated tests for the pure modules (`Seeds`, `CubeSphere`, `ChunkAddress`, `Relief`).
- More biome and material presets.
- Optional multi-threaded mesh building.
- English translations of the stage documents.

## Contributing

Issues and pull requests are welcome. Read [`CONTRIBUTING.md`](CONTRIBUTING.md) first. Small, focused changes with a clear reason are the easiest to merge. For security reports use [`SECURITY.md`](SECURITY.md).

## Community and contact

- **Discord (Safix Studios):** [discord.gg/nMMUrqnY57](https://discord.gg/nMMUrqnY57)
- **Websites:** [safix.lat](https://safix.lat) (Safix Studios) and [starwake.lat](https://starwake.lat) (Starwake)
- **Contact:** Discord `safirux`

Questions, screenshots of your own planets and integration help are welcome on the Discord server.

## Credits and license

Built by [Safirux](https://github.com/Safirux) ([Safix Studios](https://safix.lat)) from the procedural planet system of the [Starwake](https://starwake.lat) project.

MIT License. See [`LICENSE`](LICENSE).
