# 00 - Inicio

Esta carpeta explica el generador de planetas por etapas. Cada etapa es un documento corto con la misma forma: que hace, que archivos la forman, como se conecta con la anterior, que se configura, un ejemplo de uso y limites.

## Orden de lectura

| Etapa | Documento | Archivos principales |
|---|---|---|
| 0 | `02-configuracion.md` | `Config` |
| 1 | `etapas/01-nucleo-matematico.md` | `Seeds`, `CubeSphere`, `ChunkAddress` |
| 2 | `etapas/02-ficha-y-presets.md` | `PlanetDefinition`, `PlanetPresets`, `PlanetChecks` |
| 3 | `etapas/03-relieve.md` | `Relief`, `PlanetField` |
| 4 | `etapas/04-clima-biomas-color.md` | `Climate`, `Biomes` |
| 5 | `etapas/05-datos-de-trozo.md` | `ChunkGenerator`, `ChunkCache` |
| 6 | `etapas/06-mallas-materiales-mar.md` | `MeshBuilder`, `Materials`, `Sea`, `SeaMesh` |
| 7 | `etapas/07-presupuesto-e-hilos.md` | `MeshBudget`, `ChunkScheduler`, `ChunkWorkers`, `ChunkWorker`, `ChunkStreamer`, `PlanetRuntime` |
| 8 | `etapas/08-quadtree-y-anillo.md` | `TerrainLOD`, `SealedRing`, `SeaRenderer` |
| 9 | `etapas/09-servidor-y-autoridad.md` | `PlanetWorld`, `PlanetWorldService`, `PlanetWorldServer`, `PlanetWorldClient`, `PlanetSurfaceAuthority` |
| 10 | `etapas/10-caminar-y-nadar.md` | `PlanetContact`, `PlanetKinematics`, `PlanetSwim`, `PlanetWalkMotor`, `PlanetWalkCamera`, `PlanetWalkSession`, `WalkInput` |
| 11 | `etapas/11-orbita-y-cuerpos-lejanos.md` | `OrbitalGeometry`, `OrbitalPlanet`, `DistantBody*` |
| 12 | `etapas/12-marcos-y-varios-cuerpos.md` | `CoordinateFrames`, `SceneRebase`, `EntityFrameStream`, `SimulationRegions` |
| 13 | `etapas/13-panel-de-pruebas.md` | `PlanetLab`, `PlanetSheet`, `LabUi`, `RouteTest`, `PlanetBuilder`, `PlanetsClient` |

Lee tambien `01-instalacion.md`, `02-configuracion.md` y `03-arquitectura.md` antes de la etapa 1 si es tu primera vez. En `galeria.md` hay capturas reales de lo que genera el sistema.

## Donde vive cada cosa

```
ReplicatedStorage.PlanetGenerator          Modulos compartidos (servidor y cliente)
  Config, Seeds, CubeSphere, ChunkAddress, PlanetDefinition, PlanetPresets, PlanetChecks,
  Relief, PlanetField, Climate, Biomes, ChunkGenerator, ChunkCache, MeshBuilder, Materials,
  Sea, SeaMesh, PlanetContact, PlanetKinematics, PlanetSwim, PlanetWorld, OrbitalGeometry,
  CoordinateFrames, SceneRebase, EntityFrameStream, SimulationRegions

ServerScriptService.PlanetGenerator        Arranque del servidor
  PlanetWorldService, PlanetWorldServer (Script), PlanetSurfaceAuthority

StarterPlayer.StarterPlayerScripts.PlanetGenerator   Cliente
  PlanetRuntime, MeshBudget, ChunkScheduler, ChunkWorkers, ChunkStreamer, TerrainLOD,
  SealedRing, SeaRenderer, PlanetWorldClient, PlanetWalk*, WalkInput, OrbitalPlanet,
  DistantBody*, PlanetLab, PlanetSheet, LabUi, RouteTest, PlanetBuilder, PlanetsClient (LocalScript)
  Workers/ChunkWorkerTemplate/ChunkWorker (LocalScript dentro de un Actor)
```

## Convenciones

- Solo se usan rutas relativas entre modulos del mismo lugar y `ReplicatedStorage.PlanetGenerator` para los compartidos.
- Los nombres de instancias, atributos, etiquetas y teclas viven en `Config`.
- Los comentarios de codigo estan en ingles; estos documentos, en espanol.
- Cada archivo `.luau` empieza con una cabecera que indica su etapa.
