# Planet Generator — Technical Audit (Phase 0)

Scope: inspection of the whole repository at `main` (tag `v0.2.0`), no files modified during this phase.

Legend used in this audit:

- `[V]` verified by reading the source code.
- `[D]` documented in a module header comment or in the stage docs under `docs/etapas/`.
- `[I]` inferred from code structure and call sites.
- `[U]` not found in the repository.

---

## 1. How the audit was done

- All `.luau` files under `src/` were listed and read (structure, headers, exported functions, constants).
- All config files were read: `.github/workflows/ci.yml`, `.stylua.toml`, `default.project.json`.
- Documentation was read at a summary level: `README.md`, `docs/00..03`, `docs/etapas/01..13`, `CHANGELOG.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`.

The audit distinguishes four levels of confidence for every claim: **verified** (code read), **documented** (only in comments/docs), **inferred** (structure only), and **unimplemented** (not found).

---

## 2. Current architecture

The project has three layers. Data flows from a seed up through pure math modules, then chunk data, then mesh/parts, with the client pipeline orchestrating visibility, LOD and budgets. A server layer publishes and re-validates a planet "world" snapshot.

### 2.1 Layer A — shared math (`src/ReplicatedStorage/PlanetGenerator/`)

Pure Luau modules with no instances. They use plain numbers, `buffer`, `bit32` and the Luau math library only. They are required by server and client code through `require`. They can be called in the same process and must give the same result.

Modules:

| Module | Responsibility |
|---|---|
| `Seeds` | seed validation, text→seed, hash/mix (FNV-1a, murmur3 finalizer), sub-seed derivation |
| `CubeSphere` | six cube faces, lattice points, edge wrap folding, direction via warp table, lattice keys |
| `ChunkAddress` | stable chunk identity: face, level, column, row, key string |
| `CoordinateFrames` | logical sectors, frame transforms (position/rotation/velocity/angular velocity) |
| `PlanetDefinition` | planet record: seed, radius, grid, relief, climate, biomes, materials, sea; identity string |
| `Relief` | relief layers (continents, mountains, hills, mesas, dunes, craters, canyons), calibration, point sampling |
| `Climate` | temperature/humidity per direction, layers, calibration |
| `Biomes` | nine biomes, weighted colors, rock/beach/snow, dunes in dry biomes, shading helpers, per-surface shares |
| `Materials` | 14 material surfaces, seed picks, patches, grouping, layer thresholds |
| `Sea` | sea settings, liquid types, calibration |
| `PlanetField` | the planet surface as a function of direction: height, sample, surface point, debug colors |
| `ChunkGenerator` | pure chunk data: vertices, normals, heights, temps, humidities, colors, biomes, border data, material, overlays |
| `ChunkCache` | LRU cache of chunk data, byte cap, key includes planet identity + address |
| `PlanetChecks` | planet fingerprint (4096 fixed directions), surface fingerprint, seam check |
| `MeshBuilder` | chunk data → EditableMesh, bake → Content → MeshPart; skirts; sealed ring write; overlay layers |
| `OrbitalGeometry` | scale a face's chunk data for the orbital view |
| `PlanetWorld` | world seed → planet records (schema 2), JSON encode/decode, resolve/validate/reconfigure, frames |

### 2.2 Layer B — client pipeline (`src/StarterPlayer/StarterPlayerScripts/PlanetGenerator/`)

Orchestration and rendering, one instance per player (they live in the player's local folder, inside the current Camera).

| Module | Responsibility |
|---|---|
| `ChunkScheduler` | request queue; stages: 0) send data to workers, 1) prepare (data + EditableMesh), 2) bake + part; budget, cancellation, roblox-refusal retry, sealed ring, overlays |
| `ChunkWorkers` | Actors (4 workers, max 12 in flight, job timeout 5 s) that compute chunk data off the main thread; fallback to main thread |
| `ChunkStreamer` | given a wanted set of chunks with priorities, requests missing ones and releases unwanted parts |
| `MeshBudget` | accounts live meshes (max 2) and baked triangles (default cap 1,000,000) |
| `SealedRing` | fixed-size sealed meshes (max 32 slots, 32 cells, 400 studs box) reused for the finest chunks |
| `TerrainLOD` | quadtree over cube faces: split/join distances, horizon culling, root grouping, MAX_ALIVE cap, kept parts, overlay levels |
| `PlanetRuntime` | shared cache + scheduler, release queue (8 destroys per frame), frame watch, memory snapshot; starts workers and ring |
| `PlanetBuilder` | dev tools: build whole planet, check (fingerprints + seams), cycles test |
| `PlanetContact`, `PlanetKinematics`, `PlanetSwim`, `WalkInput`, `PlanetWalkMotor`, `PlanetWalkCamera`, `PlanetWalkSession` | interaction math and input (pure radial walk/swim steps; client input mapping) |
| `OrbitalPlanet`, `DistantBodyGeometry`, `DistantBodyMarkers`, `DistantBodyProjection` | orbital view and distant-body markers/projection |
| `SeaRenderer` | attaches sea parts to chunk parts |
| `LabUi`, `PlanetLab`, `PlanetSheet` | dev/test panels (Studio-only UI) |
| `RouteTest` | a point travels around the planet along a great circle; chunks within `LOAD_RADIUS` are wanted (nearest first) |

### 2.3 Layer C — server authority (`src/ServerScriptService/PlanetGenerator/`)

| Module | Responsibility |
|---|---|
| `PlanetWorldService` | server-only API; one canonical snapshot per server session; writes `WorldSnapshot` StringValue |
| `PlanetWorldServer.server.luau` | entry script; calls `Service.init()` |
| `PlanetSurfaceAuthority` | server-only gate: `sample()` (ground plausibility from the continuous field) and `authorize()` (revision/identity/range checks); explicitly a gate for future interactions |

Note: the actual creation of the `WorldSnapshot` StringValue and the Config hooks (`Config.getOrbitalForeground`, `Config.getOrbitalShip`) is not in the repository (it belongs to the place). `Config` exposes stub implementations that return empty/nil.

---

## 3. Subsystem map and responsibilities

### 3.1 Generation core

- `Seeds` (`Seeds.luau`): `isValid`, `fromText`, `hashText` (FNV-1a), `mix` (murmur3 finalizer), `derive` (sub-seeds), `unit`, `random`, `format`, `hex`, `MAX = 4294967295`. `[V]`
- `CubeSphere` (`CubeSphere.luau`): `FACES`, `warpTable`, `latticePoint`, `wrap`, `direction`, `latticeKey`. `[V]`
- `ChunkAddress` (`ChunkAddress.luau`): `new`, `all`, `fromKey`, `chunksPerSide`. `[V]`
- `PlanetDefinition` (`PlanetDefinition.luau`): `new`, `paramsOf`, `withCells`, `samePlanet`, `chunksPerSide`, `chunkCount`, `triangleCount`, constants (version 2, radius 500..40000, level 0..8, cells even 2..64, default level 2, default cells 32). `[V]`
- `Relief` (`Relief.luau`): settings sanitize, `buildLayers`, `calibrate`, point sampling (`sampleBase`/`heightAt` path), terrain components (mountain, hill, terrace, plateau, dune, crater, canyon). `[V]`
- `Climate` (`Climate.luau`): settings, layers, `build`, `at`, `extremes`. `[V]`
- `Biomes` (`Biomes.luau`): settings, layers, `weights`, `colorAt` (color + main biome + per-surface shares), `shade`, beaches, snow, rock, `desertShare`. `[V]`
- `Materials` (`Materials.luau`): settings, `build`, `toValues`, `key`, `patchWeight`, `surfaceSlot`, `forChunk`, layer thresholds (`MAX_OVERLAYS = 2`, `OVERLAY_MIN_PEAK = 0.5`, `OVERLAY_MAX_CELL = 6` studs). `[V]`
- `Sea` (`Sea.luau`): settings, calibration (`seaThreshold`, `seaMeasured`, `seaBottomLayersDepth`). `[V]`
- `PlanetField` (`PlanetField.luau`): `heightAt`, `sampleAt`, surface point, debug color helpers (`heightColor`, `temperatureColor`, `humidityColor`). `[V]`

### 3.2 Chunk data

- `ChunkGenerator` (`ChunkGenerator.luau`): `generate(definition, address) -> ChunkData`; `surfaceNormal`; `shadeColors`; `borderSteps`; constants (`NORMAL_STEP = 1/2048`). `[V]`
- `ChunkCache` (`ChunkCache.luau`): LRU, `getOrGenerate`, `estimateBytes`, stats. `[V]`
- `PlanetChecks` (`PlanetChecks.luau`): planet fingerprint (4096 samples), surface fingerprint (all chunk vertices in chunk order), seam check. `[V]`

### 3.3 Mesh and rendering data

- `MeshBuilder` (`MeshBuilder.luau`): `triangleCount`, `skirtFor`, `buildMesh`, `buildTemplate`, `mapSealed`, `writeSealed`, `bake`, `makePart`, `applyMaterial`, `placePart`, `placeOverlay`, `overlayTriangleCount`, `buildPart`, constants (`MAX_EXTENT = 2048`, `OVERLAY_TRANSPARENCY = 0.02`, `SKIRT_STEP_MARGIN = 1.1`). `[V]`

### 3.4 Scheduling, LOD, streaming

- `ChunkScheduler` (`ChunkScheduler.luau`): `request`, `cancel`, `stats`, `destroy`; constants `FRAME_BUDGET = 0.006`, `DATA_AHEAD = 8`, `ROBLOX_RETRY_DELAY = 0.25`, `MIN_SKIRT = 0.5`, `SLOW_CALL = 0.05`, `SLOW_WAIT = 1`. `[V]`
- `ChunkWorkers` (`ChunkWorkers.luau`): `start`, `isReady`, `room`, `compute`, `stats`; constants `WORKER_COUNT = 4`, `MAX_IN_FLIGHT = 12`, `READY_TIMEOUT = 15`, `JOB_TIMEOUT = 5`. `[V]`
- `ChunkStreamer`: `new`, `setWanted`, `clear`, `destroy`, `stats`. `[V]`
- `MeshBudget`: `canReserveBaked`, `reserveBaked`, `releaseBaked`, `acquireLive`, `releaseLive`, `noteRobloxRefusal`, `setMaxBakedTriangles`, `stats`; constants `MAX_LIVE_MESHES = 2`, `DEFAULT_MAX_BAKED_TRIANGLES = 1000000`. `[V]`
- `SealedRing`: `start`, `isReady`, `hasFree`, `acquire`, `releaseSlot`, `release`, `write`, `owns`, `stats`; constants `CELLS = 32`, `MAX_SLOTS = 32`. `[V]`
- `TerrainLOD`: `new`, `setSplitFactor`, `levelsFor`, `check`, `stats`; constants `CELLS = 32`, `COARSE_CELLS = 4`, `TARGET_CELL = 2`, `MERGE_RATIO = 1.25`, `SPLIT_FACTORS = {1.5, 2, 3}`, `DEFAULT_SPLIT_FACTOR = 2`, `UPDATE_INTERVAL = 0.15`, `SETTLE_SECONDS = 2`, `SPLIT_RESERVE = 0.15`, `SPLIT_QUEUE = 64`, `MAX_ALIVE = 600`, `KEEP_SHARE = 0.25`, `OVERLAY_LEVELS = 2`, `OVERLAY_SHARE = 0.7`, `MAX_LEVEL_LIMIT = 14`, `ROOT_GROUP_SIDE = 8`, `GROUND_SAMPLES = 2048`. `[V]`
- `PlanetRuntime`: release queue (`RELEASE_PER_FRAME = 8`), `rootFolder`, `memorySnapshot`, `watchFrames`, `mergeFrameReports`, `noteCall`; starts workers and ring. `[V]`

### 3.5 Interaction, orbital, world

- `PlanetContact`, `PlanetKinematics`, `PlanetSwim`: pure movement steps (kinematics state: position, velocity, grounded; swim checks sea settings and ground). `[V]` (partially read; names from exports)
- `WalkInput`: maps `Config.Keys` or an `InputContext` to move/jump/dive actions. `[V]` (Config.Keys read)
- `OrbitalGeometry`: `scaleOf`, `face` (scales one face's chunk positions to `DISPLAY_RADIUS = 300`). `[V]`
- `OrbitalPlanet`, `DistantBodyGeometry`, `DistantBodyMarkers`, `DistantBodyProjection`: orbital visualization and distant bodies (uses `Config.Tags.OrbitalForeground`). `[I]` (thin modules)
- `PlanetWorld`: `make`, `resolve`, `validateCatalog`, `reconfigure`, `frame`, `sceneFrame`, `encode`, `decode`; `SCHEMA = 2`; planet count `2 + derive(worldSeed, "planet/count") % 5`. `[V]`
- `PlanetWorldService`, `PlanetWorldServer.server.luau`, `PlanetSurfaceAuthority`: server-only snapshot and interaction gate. `[V]`

---

## 4. Dependencies between modules

Dependency graph (highest in parentheses):

- `Seeds` ← every module (derive, hash, unit).
- `CubeSphere` ← `ChunkGenerator` (lattice/direction/wrap), `TerrainLOD` (node geometry), `ChunkGenerator.shadeColors` (ring heights), `ChunkGenerator` border keys.
- `ChunkAddress` ← `ChunkGenerator` (level→cellsPerSide), `ChunkCache` (key), `ChunkScheduler` (request addresses), `TerrainLOD` (node keys), `ChunkStreamer` (wanted).
- `PlanetDefinition` ← `Relief`, `Climate`, `Biomes`, `Materials`, `Sea` (build layers), `Seeds`; consumed by all.
- `Relief`, `Climate`, `Biomes`, `Materials`, `Sea` ← `PlanetField` (sampling), `PlanetDefinition`.
- `PlanetField` ← `Relief`, `Climate`, `Biomes`, `Sea` (calibration of climate/sea over the same directions).
- `ChunkGenerator` ← `CubeSphere`, `ChunkAddress`, `PlanetField`, `Biomes`, `Climate`, `Materials`.
- `ChunkData` consumers: `ChunkCache`, `MeshBuilder`, `PlanetChecks`, `ChunkScheduler` (prepare/fillRing), `OrbitalGeometry`.
- `ChunkCache` ← `ChunkGenerator`.
- `MeshBuilder` ← `ChunkGenerator` (ChunkData), `PlanetField` (debug color modes), `Biomas`/`Materials` (colors, material), `AssetService` (EditableMesh/Content).
- `ChunkWorkers` ← `ChunkGenerator`, `PlanetDefinition` (params), `Seeds`.
- `ChunkScheduler` ← `ChunkCache`, `ChunkWorkers`, `MeshBudget`, `SealedRing`, `MeshBuilder`, `SeaRenderer`.
- `ChunkStreamer` ← `ChunkScheduler`, `MeshBudget`, `PlanetRuntime`.
- `MeshBudget` ← Roblox mesh budget (no module inputs).
- `SealedRing` ← `MeshBuilder` (template/map/write), `MeshBudget` (reserve room for live meshes), `ChunkScheduler`.
- `TerrainLOD` ← `ChunkAddress`, `PlanetDefinition.withCells`, scheduler, `MeshBudget`, `SealedRing`, `SeaRenderer`, `PlanetRuntime`.
- `PlanetRuntime` ← `ChunkCache`, `ChunkScheduler`, `MeshBudget`, `SealedRing`, `ChunkWorkers`.
- `PlanetBuilder` ← `ChunkStreamer`, `PlanetRuntime`, `PlanetChecks`, `ChunkCache`.
- `PlanetWorld` ← `Seeds`, `Relief`, `Climate`, `Biomas`, `Materials`, `Sea`, `PlanetDefinition`, `CoordinateFrames`, `Presets`; output JSON consumed by client.
- `PlanetWorldService` / `PlanetWorldServer` / `PlanetSurfaceAuthority` ← `PlanetWorld`, `Seeds`, `PlanetField`, `CoordinateFrames`.
- Interaction (`PlanetContact`, `PlanetKinematics`, `PlanetSwim`) ← `PlanetField`/`PlanetDefinition` (surface function) and caller input.
- Orbital modules ← `OrbitalGeometry`, `ChunkGenerator`, `PlanetField` (debug colors), `Config`.

There is no module that imports the Studio interaction modules (walk/camera). The shared math is isolated from the client pipeline and the server authority, which supports Level A (generation only) integration.

---

## 5. Verified capabilities

### 5.1 Deterministic generation

- Seeds are exact 32-bit integers: `Seeds.isValid` accepts only whole numbers in `[0, 4294967295]`; `Seeds.fromText` uses the number as is or hashes text; `Seeds.derive` creates sub-seeds from a label; `Seeds.mix` is a murmur3 finalizer; `Seeds.hashText` is FNV-1a. All mixing uses `bit32` and a split multiply that never leaves the exact double range. See `src/ReplicatedStorage/PlanetGenerator/Seeds/Seeds.luau`.
- `PlanetDefinition.new` freezes the record; the `identity` string covers version, seed, radius, relief, climate, biomes, materials, sea and world metadata; `PlanetDefinition.samePlanet` compares identity. Changing any setting changes the identity.
- Chunk data is produced by a pure function of `(definition, address)`; no instances, no randomness besides seed-derived noise. See `ChunkGenerator.generate`.
- Verified-by-code invariants that can be re-checked at runtime: `PlanetChecks.addToFingerprint` quantizes heights to 0.001 studs; the surface fingerprint iterates chunks in `ChunkAddress.all` order.
- The header of `ChunkWorkers` records a measured comparison (96 chunks of 32x32: 0.18 s over 4 Actors vs 3.71 s on the main thread, same data bit for bit). This is a historical note, not a CI-verifiable result.

### 5.2 Cube-sphere and chunk geometry

- Six cube faces with equi-angular warp; a step off a face edge is folded onto the neighboring face (`CubeSphere.wrap`), so adjacent faces agree on shared lattice points; `CubeSphere.latticeKey` gives the same key from any face.
- Chunk addressing is stable: key is `face/level/x/y`; level gives `chunksPerSide = 2^level`.
- Normals are computed from the height function with a fixed angular step (`ChunkGenerator.NORMAL_STEP = 1/2048`) and a gradient projected onto the tangent plane; the code fixes axes to avoid seams (documented in `ChunkGenerator` header).
- Border data: `borderVertices`, `borderKeys`, `borderPoints`, plus `stepOne`/`stepTwo` (distance of border vertices from the straight line a coarser neighbor draws). `PlanetChecks` seam check compares border points across chunks and reports `maxGapData` / `maxGapMesh` (gap after 32-bit rounding).

### 5.3 LOD and quadtree

- Nodes live per cube face; a node with `cells < CELLS` has one child (same chunk, double cells) and a node at `cells == CELLS` has four children (next quadtree level). Split distance is `splitFactor * detailSize` (or `splitFactor * MERGE_RATIO * detailSize` while a split is pending); joins use the larger distance, so edges do not flicker.
- The swap is whole-group: a chunk stays on screen until its replacement is ready; swaps are shown/hidden in one frame.
- Horizon culling uses the planet's lowest ground as occluder; a chunk counts as tall as its highest point.
- Far chunks of the coarsest level use fewer cells (`COARSE_CELLS = 4`, then 8, 16, ... up to 32) via `nodeKey` suffix `#cells`; their vertices are a subset of the full grid.
- Kept parts (no longer wanted) are kept hidden for reuse; ring parts are never destroyed.

### 5.4 Scheduler and workers

- Stage 0 sends at most `DATA_AHEAD = 8` most urgent requests whose data is not cached to ready workers; results are put in the cache.
- Stage 1 prepares one request at a time under a frame budget (`FRAME_BUDGET = 0.006 s`); it can requeue, cancel, or fail (too large, no room, Roblox refused the EditableMesh).
- Stage 2 bakes and creates the part; cancellation after bake/part creation destroys the part.
- Workers: 4 Actor copies of the `ChunkWorkerTemplate`; jobs go to the ready worker with the fewest in-hand jobs; `JOB_TIMEOUT = 5 s` gives up lost jobs and falls back to main-thread computation (`serialKeys`).
- Budget: requests reserve baked triangle room before building; Roblox refusals are retried after 0.25 s.
- Sealed ring: a request with `preferRing` takes a free slot and writes the chunk into the slot's sealed mesh; overlays can be written into a slot too.

### 5.5 Streaming, budgets, ring

- `ChunkStreamer.setWanted` creates one request per wanted address (priority from the wanted list), re-prioritizes pending ones, cancels and releases unwanted parts.
- `PlanetRuntime.releasePart` queues destruction of a few parts per frame (`RELEASE_PER_FRAME = 8`) and returns their triangles to the budget.
- `MeshBudget` caps live meshes at 2 and baked triangles at 1,000,000 by default (self-imposed cap; Roblox refusals are also counted).
- `SealedRing`: up to 32 slots, each a fixed-size mesh with the same triangles as a 32-cell chunk with skirts; slot parts are hidden, never destroyed; releasing a part frees the slot.

### 5.6 Multiplayer, world snapshot, frames

- `PlanetWorld.make(worldSeed)` builds a schema-2 snapshot with `planetCount = 2 + Seeds.derive(worldSeed, "planet/count") % 5` planets; each record has id, name, seed, radius, origin, vegetation/objects sub-seeds, identity, params.
- Wire format goes through `HttpService.JSONEncode/JSONDecode`; `PlanetWorld.resolve` validates schema, worldSeed, revision, record ids, origins (normalized), seed/params/radius consistency, generator version, sub-seeds and finally rebuilds the definition and compares `definition.identity == record.identity`.
- `PlanetWorld.reconfigure` requires the same seed and revalidates the whole catalog; revision increments.
- `PlanetWorldService` is server-only: `init()` creates the snapshot from the JobId, encodes it to the `WorldSnapshot` StringValue; `configureBody` reconfigures one planet.
- `PlanetSurfaceAuthority` provides `sample()` (continuous field lookup at a world position) and `authorize()` (revision/identity/range/ground-distance checks). The code comments say it is a gate for future interactions.

### 5.7 Interaction and orbital (partially)

- Walk/swim: `PlanetKinematics` is a pure radial motion step (state: position, velocity, grounded; input: move, jump, dt, gravity, speed, acceleration, jumpSpeed, footOffset). `PlanetSwim.canSwim` checks sea settings and ground. `PlanetContact` provides vertex/triangle helpers for surface contact. `WalkInput` maps keys/attributes to actions (Config.Keys).
- Orbital: `OrbitalGeometry.scaleOf`/`face` scale one face's chunk data positions to `DISPLAY_RADIUS = 300`; `OrbitalPlanet` builds the orbital view; distant-body modules build markers/projection for other bodies.

---

## 6. Documented behavior vs verified vs inferred

| Claim | Status | Evidence |
|---|---|---|
| Seeds give the same numbers on server and every client | Verified (code) | `Seeds` header + exact integer math |
| Cube-sphere faces join without gaps | Verified (code invariants + seam check design) | `CubeSphere.wrap`, `latticeKey`, `PlanetChecks` seam report |
| Chunk data is pure and deterministic | Verified | `ChunkGenerator` header + no instance creation |
| Worker speedup (0.18 s vs 3.71 s) | Documented (historical note) | `ChunkWorkers` header |
| Roblox hangs after a few thousand distinct baked meshes | Documented (historical note) | `SealedRing`/`TerrainLOD` headers |
| Mesh budget is 8 live / ~70,000 sealed triangles (Roblox defaults) | Inferred (constants in code: MAX_LIVE_MESHES=2, sealed budget unknown) | `MeshBudget`, `SealedRing` |
| Kept parts exist | Verified | `TerrainLOD` fields `kept`, `KEEP_HIDDEN`, code in `TerrainLOD`/`ChunkScheduler` |
| Interactions (mining, placement) are authorized | Unimplemented | `PlanetSurfaceAuthority` comment |
| Config hooks for orbital foreground/ship return models | Unimplemented in repo (stub returns empty/nil) | `Config` stubs |
| `WorldSnapshot` StringValue is created | Unimplemented in repo | only consumed in `PlanetWorldService`/`PlanetWorldClient` |

---

## 7. Experimental or incomplete capabilities

- Second layers (overlays, Phase 4c.3): implemented for chunks of the two finest levels (`OVERLAY_LEVELS = 2`); at most `MAX_OVERLAYS = 2` per chunk; baked layers are trimmed; sealed slots can hold a layer with per-vertex alpha.
- The `Config` module: only a few hooks are stubbed; the rest of the documented configurability (material folder, attributes, tags, walk input context) is read from `Config` fields, but the actual lookup hooks are not in the repo.
- The server/client world snapshot: the encoding/decoding and validation are in the repo, but the place must create the `WorldSnapshot` StringValue and replicate the shared folder.
- The dev panels (`PlanetLab`, `PlanetSheet`, `LabUi`) and the route test (`RouteTest`) are Studio-only tools; they are not part of CI.
- Contact/interaction beyond walk/swim kinematics is not implemented.
- The audit found no external test suite, benchmark suite, examples, ADRs, or English documentation. Those are later phases.

---

## 8. Existing technical debt

- No automated tests in CI. CI only runs StyLua format check and a docs local-link check (`.github/workflows/ci.yml`).
- No static analysis / type check in CI. All files are `--!strict`, but nothing validates Luau types outside Studio.
- All timing uses `os.clock`; frame-budget enforcement uses `RunService.Heartbeat:Wait()`, which can stall a thread until the next heartbeat.
- `ChunkCache.estimateBytes` is an approximation (buffers, table slots, fixed overhead); the real cap may be exceeded slightly.
- The baked triangle cap (1,000,000) is self-imposed; Roblox's own limits are only observed through refusals.
- `MAX_ALIVE = 600` and `SPLIT_QUEUE = 64` bound visible chunks; beyond that, chunks are not drawn (documented behavior, not a bug).
- The repo has no place file; several integrations (WorldSnapshot, Config hooks, material folder) assume a Studio place.
- Historical measurements in module headers (worker speedup, Roblox hang, mesh limits) are not reproducible from the repo.
- Some modules mix shared math with client orchestration (e.g., `MeshBuilder` uses `AssetService`), so shared modules are not fully headless-testable.

---

## 9. Missing tests

Existing validation (manual / Studio-only):

- `PlanetBuilder.check`: builds a fresh definition from the same params and compares planet fingerprint, surface fingerprint, and seam report.
- `PlanetBuilder.build` / `runCycles`: build whole planets, fingerprints, cycles with memory reads.
- `PlanetChecks` (planet fingerprint, surface fingerprint, seam check) used by those tools.
- `RouteTest`: route test (a point travels around the planet along a great circle).
- `PlanetLab`, `PlanetSheet`, `LabUi`: dev/test panels.

Missing automated tests:

- Unit: seed validation/normalization, `Seeds.mix`/`hashText`/`derive`, `CubeSphere` lattice/wrap/key/direction, `ChunkAddress` (bounds, ordering, fromKey), `PlanetDefinition` validation (bad seed, radius, level, cells), relief/climate/biome sampling, `ChunkGenerator` output invariants (vertex counts, normal unit length, buffer sizes, border data, stepOne/stepTwo), `ChunkCache` LRU/eviction/byte cap, `MeshBudget` accounting, `CoordinateFrames` transforms, kinematics (walk/swim step) with fixed input.
- Determinism: same definition → same chunk data; different chunk order → same fingerprints; worker vs main-thread computation (where the worker path can be exercised).
- Geometry: edge correspondence between neighboring chunks, face transitions, normals, degenerate geometry, LOD neighbor relationships, expected mesh bounds.
- Concurrency: out-of-order job completion, cancelled jobs, duplicate requests, stale results, worker failure (job error / timeout), scheduler overload, planet replacement during active jobs, resource cleanup (live meshes, baked room, ring slots).
- Integration: planet init from snapshot, chunk generation, mesh build, streaming (wanted set changes), LOD split/join, ocean, multiple planets, server snapshot resolve/reconfigure, client reconstruction.
- None of these can run in GitHub Actions as long as the code uses Roblox APIs (`game`, `Instance`, `Vector3`, `task`, `EditableMesh`). They need a Studio play-test path or a headless Luau runtime with Roblox API stubs.

---

## 10. Performance risks

- Frame hitch risk: stage 1 is capped by `FRAME_BUDGET` via heartbeat waits, but a single long call (data compute, mesh build, bake, part creation) is only reported via `noteCall` (warn), not stopped.
- `MAX_ALIVE = 600` caps wanted chunks; beyond that the farthest are not drawn, so large planets show a limited view.
- Baked budget of 1,000,000 triangles and max 2 live meshes bound how many chunks can exist; requests that do not fit wait (`budgetWaits`).
- Thousands of distinct baked meshes can hang Roblox; mitigated by the sealed ring (32 slots) and kept parts, but the mitigation is opt-out (`USE_SEALED_RING`, `KEEP_HIDDEN` can be turned off).
- Worker fallback: if no worker is ready (or a job is lost after 5 s), chunk data is computed on the main thread; a 32x32 chunk is about 5 ms, so many concurrent serial chunks can stall the frame.
- `ChunkCache.estimateBytes` may undercount, so the byte cap is approximate.
- TerrainLOD updates every 0.15 s; per-update work is not capped (only warned via `SLOW_UPDATE`).

---

## 11. Integration limitations

- The code requires the Roblox runtime (game services, Instance, Vector3/CFrame, task, EditableMesh, Content, Actors). It cannot be executed headless.
- No place file is in the repository; `default.project.json` only maps folders for Rojo. Place-side objects (WorldSnapshot StringValue, material folder copies, Config hooks, orbital foreground models) must be created manually.
- Modules under `ReplicatedStorage/PlanetGenerator` use `require(script.Parent...)`; manual integration requires the same folder structure.
- Shared modules are not fully independent of Roblox APIs (buffers are fine, but `Vector3`/`CFrame` appear in frame and mesh code), so "generation only" still needs a Roblox-like runtime for some helpers.
- The server layer only exposes the primary planet through `PlanetSurfaceAuthority` (it uses `snapshot.planets[1]`), so multi-body interaction is not available server-side.

---

## 12. Documentation inconsistencies

- `README.md` is English with a Spanish note; the docs under `docs/` are Spanish (00..03, etapas 01..13). There is no English documentation set (Phase 8 of the mission).
- README claims "Zero dependencies: drop three folders into your place" but no place file exists in the repo.
- README says "A complete procedural planet system" and lists many features; the audit separates verified features from documented/experimental ones.
- Stage docs (`docs/etapas/`) describe each phase; some contain historical measurements and "pending" notes (e.g., Biomes mentions "23 nov (Miguel, pending 49)").
- Version badge in README says 0.2.0, matching tag `v0.2.0`.
- Some headers contain more detail than the stage docs; the audit is the attempt to reconcile.

---

## 13. Recommended improvements (ranked)

P0 (before anything else):

1. Add a repeatable validation path for the pure math modules. Since the code needs Roblox APIs only in a few helpers, extract the seed/cube-sphere/address/chunk-data logic behind a pure-Luau test runner (or document a Studio play-test path). At minimum, add CI jobs that already exist (StyLua, docs links) plus a Luau syntax check if a tool is available.
2. Create this audit as a living document, linked from the README.
3. Record the exact determinism guarantees in one place (docs) instead of scattering them in module headers.

P1:

4. English documentation set (getting started, architecture, configuration, generation, LOD, streaming, multiplayer, performance, testing, limitations, troubleshooting, contributing).
5. `docs/testing.md` (created in Phase 1) and an explicit statement of which tests require Roblox Studio.
6. `docs/performance.md` with methodology and the historical measurements clearly labeled.
7. Architecture Decision Records for cube-sphere, deterministic generation, chunk representation, quadtree LOD, actor processing, client reconstruction, server-authoritative configuration, memory management, streaming.
8. Independent example projects (basic planet, environments, streaming, orbital, multiplayer) built only on public modules.
9. API reference for public modules.

P2:

10. Expand CI: format check (exists), docs links (exists), lint/static analysis if a maintained Luau tool is chosen, and Studio play tests only if they can actually run.
11. Roadmap with milestones that reflect completed work (no dates).
12. Continue fixing the highest-risk items: headless testability of pure modules, WorldSnapshot creation documented, Config hooks documented.

---

## 14. Files to create or modify for the next phases

Create (in the repo):

- `docs/project-audit.md` (this file)
- `docs/testing.md` (created in Phase 1)
- `docs/performance.md`
- `docs/limitations.md`
- `benchmarks/README.md` and benchmark scripts
- `docs/architecture/decisions/*.md` (9 records)
- English docs (getting started, architecture, configuration, etc.)
- example projects (self-contained, with Rojo project files where needed)
- CI workflows for the chosen checks
- ADR/template files if needed

Modify:

- `README.md` (rewrite in Phase 9, after audit)
- `docs/etapas/*` only where they contradict verified behavior (prefer preserving)
- `.github/workflows/ci.yml` (add checks that can actually run)

---

## 15. Uncertainties requiring further investigation

- Exact behavior of the Studio place: creation of the `WorldSnapshot` StringValue, material folder copies, Config hooks, orbital foreground/ship models.
- The contact/interaction design (what `PlanetContact`, `PlanetKinematics` and `PlanetWalk*` are meant to drive beyond walking/swimming).
- Which parts of the historical measurements (worker speedup, Roblox hang, mesh limits) are still valid and reproducible.
- Whether the pure modules can be run under a headless Luau runtime without Roblox API shims (several use `buffer`, `bit32`, `math.noise`-like custom noise; no external dependency is currently declared).
- The intended scope of "confirmed working" for the orbital and distant-body modules (thin, mostly wiring).
