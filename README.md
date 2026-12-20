# Starwake Planets

Procedural planet generator for Roblox, written in Luau.

Generador procedural de planetas para Roblox, escrito en Luau. Nació como el sistema de terreno del juego *Starwake* (Safix Studios) y se publica como biblioteca independiente para quien quiera planetas esféricos reales de malla en Roblox.

English summary below the Spanish section.

---

## Español

### Qué hace

- **Planetas esféricos reales de malla** con proyección Cube Sphere (seis caras que cierran sin hueco, con aritmética entera para que todos los equipos calculen lo mismo).
- **Ficha determinista** por semilla: una definición (`PlanetDefinition`) genera siempre el mismo planeta.
- **Relieve**: continentes, cordilleras con crestas, colinas, mesetas en escalones, dunas, cráteres en todo el planeta y cañones, con decenas de ajustes editables.
- **Clima y biomas**: temperatura y humedad por punto, 9 biomas con mezcla suave, roca por pendiente, nieve, playas y sombras.
- **Materiales**: material principal por trozo con manchas y una segunda capa de material con degradado por vértice en los trozos cercanos.
- **Mar y líquidos**: mar por malla propia recortado contra la costa, con olas por huesos; líquidos agua, lava, tóxico y exótico.
- **Quadtree (LOD)**: detalle según la distancia a la cámara, faldones, anillo de mallas selladas y piezas guardadas para evitar el cuelgue de Roblox al hornear miles de mallas.
- **Cálculo en paralelo** de los trozos con 4 hilos (`Actor` + `LocalScript`).
- **Caminar sobre la esfera**: contacto, cinemática, cámara radial, nado y olas (fases 5).
- **Vista lejana y órbita**: planeta en vista orbital, mar orbital, cámara de vuelo y marcadores de cuerpos lejanos.
- **Coordenadas, marcos y varios cuerpos**: catálogo de 2 a 6 planetas, marcos lógicos de escena, rutas, atraque y preflight de transferencia.
- **Herramienta de pruebas** dentro del juego: panel **F6** (`PlanetLab`) y «Ficha del planeta» (`PlanetSheet`) con todos los ajustes y valores por defecto.

### Documentación

- `docs/05-terreno-procedural.md` — decisiones, requisitos, módulos, fases, límites de Roblox y pendientes (en español).
- `docs/06-arquitectura-planetaria-planex.md` — arquitectura de referencia que inspiró el diseño.

Los documentos conservan enlaces de Obsidian (`[[...]]`) a notas privadas del proyecto original que no están en este repositorio.

### Estructura

```
src/
  ReplicatedStorage/Starwake/Planets/            28 ModuleScripts compartidos
  StarterPlayer/StarterPlayerScripts/Starwake/Planets/
                                                 23 ModuleScripts + PlanetsClient (LocalScript)
      Workers.model/ChunkWorkerTemplate.model/ChunkWorker.client.luau
  ServerScriptService/Starwake/Planets/          8 ModuleScripts + 4 Scripts
```

Convención de nombres: `.luau` = ModuleScript, `.client.luau` = LocalScript, `.server.luau` = Script. Las carpetas con sufijo `.model` (por ejemplo `Workers.model`) representan carpetas o instancias contenedoras.

### Instancias que no son scripts

Crea estas instancias en Studio (el código las espera):

| Ruta | Clase | Notas |
|---|---|---|
| `ReplicatedStorage.Starwake.Planets.WorldSnapshot` | StringValue | Vacío al editar; el servidor lo llena al jugar |
| `ReplicatedStorage.Starwake.Planets.DockRequest` | RemoteFunction | Solicitud de atraque |
| `ReplicatedStorage.Starwake.Planets.BodyRouteRequest` | RemoteFunction | Ruta a cuerpo secundario |
| `StarterPlayer.StarterPlayerScripts.Starwake.Planets.Workers.ChunkWorkerTemplate` | Actor | Contiene `ChunkWorker` (LocalScript); se clona al arrancar |

### Requisitos para que se vea bien

- **MaterialVariant**: el generador busca materiales del paquete del place por nombre (por ejemplo `03_048_Grass001`) y copias con baldosa de 5 y 20 studs (`<nombre>_T5`, `<nombre>_T20`) en `MaterialService.Starwake`. Si falta un material, usa el mismo con baldosa de 10, el siguiente de la lista o plástico liso. Los assets no están incluidos.
- **Sistema de vuelo**: los módulos de atraque, marcos y rutas (`DockingAuthority`, `ShipFrameSource`, `BodyRouteService`, `PlanetDockClient`, `BodyRouteClient`, `PlanetLab`) leen naves y estado de `Starwake.Flight` (`ShipService`, `ShipQuery`, `FlightConfig`). El núcleo del generador (relieve, biomas, malla, quadtree) no lo necesita.
- **HttpService**: no se usa. El generador no hace peticiones de red.
- **Escala**: 1 stud = 0.28 m. Solo PC.

### Cómo está organizado el código

- **Compartido** (`ReplicatedStorage.Starwake.Planets`): `Seeds`, `PlanetDefinition`, `CubeSphere`, `PlanetField`, `Relief`, `Climate`, `Biomes`, `Materials`, `Sea`, `SeaMesh`, `ChunkAddress`, `ChunkGenerator`, `ChunkCache`, `MeshBuilder`, `PlanetChecks`, `PlanetPresets`, `PlanetContact`, `PlanetKinematics`, `PlanetSwim`, `PlanetWorld`, `CoordinateFrames`, `SceneRebase`, `EntityFrameStream`, `SimulationRegions`, `DockingContact`, `OrbitalGeometry`, `BodyRoutePlan`, `BodyArrivalGate`.
- **Jugador** (`StarterPlayerScripts.Starwake.Planets`): `PlanetsClient`, `PlanetLab`, `PlanetSheet`, `LabUi`, `PlanetRuntime`, `MeshBudget`, `ChunkScheduler`, `ChunkStreamer`, `ChunkWorkers`, `PlanetBuilder`, `RouteTest`, `TerrainLOD`, `SealedRing`, `SeaRenderer`, `PlanetWalkMotor`, `PlanetWalkCamera`, `PlanetWalkSession`, `PlanetWorldClient`, `PlanetDockClient`, `OrbitalPlanet`, `DistantBodyMarkers`, `DistantBodyGeometry`, `DistantBodyProjection`, `BodyRouteClient`.
- **Servidor** (`ServerScriptService.Starwake.Planets`): `PlanetWorldServer`, `PlanetWorldService`, `PlanetSurfaceAuthority`, `ShipFrameSource`, `DockingAuthority`, `DockPortRegistry`, `DockPortServer`, `DockRequestServer`, `BodyRouteService`, `BodyRouteRequestServer`, `BodyTransferManifest`, `BodyHandoffPreflight`.

El detalle de cada módulo, los valores por defecto y lo que falta está en `docs/05-terreno-procedural.md` (§6, §7, §9 y §11).

### Estado

Versión del generador: 2 (ficha v4.55 del documento 05, 18 de diciembre de 2026). El generador está en desarrollo activo; muchas partes solo se probaron en modo edición de Studio. El documento 05 §11 lista lo que falta.

### Licencia

MIT. Ver `LICENSE`.

---

## English

**Starwake Planets** is a procedural planet generator for Roblox written in Luau. It builds real spherical mesh planets with a Cube Sphere projection, a deterministic per-seed definition, terrain layers (continents, ridges, hills, plateaus, dunes, craters, canyons), climate and biomes, vertex colors, per-chunk materials with a blended second material layer, an ocean mesh with waves, liquids, a chunk quadtree with skirts, a sealed mesh ring and cached parts, parallel chunk generation, surface walking and swimming, an orbital view, distant body markers, and multi-body coordinates and docking helpers.

Docs are in Spanish: `docs/05-terreno-procedural.md` (design, modules, phases, limits, open items) and `docs/06-arquitectura-planetaria-planex.md` (reference architecture).

This repository contains only the planet generator scripts and the two technical documents. The MaterialVariant assets used for surface materials and the flight system it integrates with are not included; see the requirements above.

License: MIT.
