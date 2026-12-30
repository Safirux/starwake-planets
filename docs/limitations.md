# Limitations and Integration Requirements

This document describes the framework's current integration boundaries and operational constraints. Planet Generator targets Roblox Studio and Luau; it is not a standalone Lua library.

## Runtime Requirements

The framework relies on Roblox engine facilities, including DataModel services and Instances, engine data types such as `Vector3` and `CFrame`, task scheduling, Actors, and mesh APIs such as `EditableMesh` and `MeshPart`.

Some shared modules are close to pure Luau, but the shared layer is not fully independent of Roblox APIs. Roblox Studio is the reference runtime. A generic headless Lua environment is not currently provided or supported by this repository.

## Place Integration

The repository contains source folders and a Rojo project mapping, but does not include a complete Roblox place file. A consuming place may need to provide or configure:

- The `WorldSnapshot` `StringValue` expected by world replication.
- A `MaterialService.PlanetMaterials` folder and MaterialVariant assets when custom material variants are used.
- Place-specific orbital foreground or ship objects through optional Config hooks.
- Game-specific tags, attributes, input contexts, assets, and surrounding gameplay systems.

The default orbital Config hooks return empty or nil values. Supply custom behavior if the consuming experience requires those objects. For manual installation, preserve the folder hierarchy expected by relative `require` calls. Alternatively, use `default.project.json` with Rojo.

## Generation, Rendering, and Server Scope

The framework separates shared generation/data modules, client rendering and streaming, and server-side world snapshot and surface-authority modules.

- Seed-based generation produces deterministic planet and chunk data for the same inputs.
- Mesh construction and rendering depend on Roblox engine APIs.
- Client streaming, LOD, scheduling, and Actor workers run in the Roblox client runtime.
- The current server surface-authority implementation operates on the primary planet. It is not a complete interaction system for every body in a multi-planet catalog.

A surface-authority gate should not be interpreted as implemented mining, placement, combat, or resource collection. Those gameplay systems belong to the consuming experience.

## Performance and Resource Constraints

The implementation uses configurable budgets and caps as safeguards, not as guarantees of frame rate or memory usage. Current source defaults include:

- A baked-triangle budget of 1,000,000 triangles.
- A maximum of 2 live meshes in the mesh budget.
- A `TerrainLOD.MAX_ALIVE` cap of 600 live chunk entries.
- A sealed-ring pool with up to 32 reusable slots.
- Four Actor workers and up to 12 in-flight worker jobs.
- A worker timeout after which chunk-data computation can fall back to the main thread.

These values may change in source. Their suitability depends on device capabilities, planet settings, view distance, and the rest of the experience.

Additional caveats:

- `ChunkCache.estimateBytes` is an estimate, not an exact measurement of Roblox memory use.
- A budget cannot forcibly interrupt an expensive operation already in progress; individual operations may exceed a frame budget.
- Worker unavailability or timeout can cause main-thread fallback and frame hitches under heavy load.
- Roblox may impose engine limits beyond the framework's own budgets.

Profile in the actual target place and on representative devices before shipping.

## Testing and CI

The repository includes in-Studio diagnostic and development tools, including the F6 test panel and planet validation workflows. However, it does not currently provide a complete automated unit- and integration-test suite in GitHub Actions.

The CI workflow checks Luau formatting with StyLua and local documentation links. It does not run Roblox Studio play tests, verify runtime behavior, or reproduce performance measurements. Roblox-dependent behavior must be tested in Studio or another explicitly configured Roblox-compatible environment.

A passing formatting or documentation workflow is not proof that generation, rendering, streaming, or replication works at runtime. See [Testing](testing.md) for the current test strategy.

## Performance Measurements

Historical timing notes in source comments are not benchmarks produced by the current CI workflow. Results can vary with hardware, Studio version, engine changes, planet configuration, and methodology. Treat them as indicative until reproduced with a documented benchmark procedure.

This repository does not guarantee a fixed throughput, frame rate, memory footprint, or device compatibility level.

## Feature Completeness

Planet Generator provides procedural planet and environment infrastructure, not a complete game. The consuming experience remains responsible for gameplay interactions, mining, building, resource collection, combat, progression, custom orbital behavior, place-specific assets, UI, input integration, and device testing.

Review orbital modules and Config hooks before assuming they provide a complete orbital gameplay system.

## Compatibility and Issue Reports

The project does not currently publish a tested compatibility matrix for Studio releases, device classes, or performance tiers.

When reporting an issue, include the Studio version and target device, relevant planet settings and seed, affected subsystem, reproduction steps, and Output logs. Avoid sharing private game data.

## Summary

Integration and runtime behavior depend on Roblox Studio and the consuming place. The repository does not currently provide a complete place file, a headless test environment, a full automated runtime test suite, or reproducible performance benchmarks. These boundaries are documented so developers can evaluate the framework and plan their integration work accurately.
