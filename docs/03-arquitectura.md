# 03 - Arquitectura

El generador tiene tres capas y un flujo de datos que siempre va en el mismo sentido.

## Capas

```
ReplicatedStorage.PlanetGenerator      Datos y calculo puro (sin Instances de mundo)
        |                                   Seeds, CubeSphere, Relief, Climate, Biomes,
        |                                   MeshBuilder, Sea, PlanetDefinition, PlanetWorld...
        v
ServerScriptService.PlanetGenerator    Autoridad de la superficie
        |                                   PlanetWorldService: ficha comun del servidor
        |                                   PlanetSurfaceAuthority: estado de la superficie
        v
StarterPlayerScripts.PlanetGenerator   Cliente: construye y dibuja
                                            PlanetRuntime -> ChunkScheduler -> ChunkWorkers/ChunkCache
                                            TerrainLOD -> MeshBuilder/SealedRing/SeaRenderer
                                            PlanetLab (pruebas), PlanetWalk* (personaje), Orbital*
```

Regla: los modulos compartidos no usan `Workspace` ni crean piezas. Solo calculan numeros y tablas. Las piezas las crea el cliente (`MeshBuilder`, `SeaMesh`, `OrbitalPlanet`) o el servidor (`PlanetSurfaceAuthority` si esta activo).

## Flujo de un trozo

1. `TerrainLOD` elige los trozos visibles segun la posicion de la camara y el nivel de detalle.
2. `ChunkScheduler` pide el dato del trozo a `ChunkCache`; si no esta, lo pide a un Actor de `ChunkWorkers` (en paralelo) o lo calcula en el hilo principal.
3. `ChunkWorker` y el hilo principal llaman a `ChunkGenerator.build(definition, address)`, que usa `PlanetField`, `Relief`, `Climate` y `Biomes`.
4. El dato vuelve al hilo principal y se guarda en `ChunkCache`.
5. `MeshBuilder` convierte el dato en una `MeshPart` o `Part` con colores por vertice y el `MaterialVariant` que toque.
6. `TerrainLOD` coloca la pieza, la enlaza con sus vecinas y libera las que salen de presupuesto (`MeshBudget`).

## Sincronizacion

- El servidor publica una ficha comun en `ReplicatedStorage.PlanetGenerator.WorldSnapshot` (StringValue con JSON). `PlanetWorld` define el esquema (version 2) y 2-6 cuerpos.
- `PlanetWorldClient.read()` lee esa instantanea; todos los clientes construyen el mismo planeta porque reciben la misma ficha y la misma semilla.
- `PlanetSurfaceAuthority` decide cambios de superficie (por ahora, la ficha activa) y los valida en el servidor.

## Modulos compartidos clave

| Modulo | Responsabilidad | Etapa |
|---|---|---|
| `Seeds`, `CubeSphere`, `ChunkAddress` | Semilla exacta, geometria de la esfera, nombres de trozo | 1 |
| `PlanetDefinition`, `PlanetPresets`, `PlanetChecks` | Ficha, presets, validacion | 2 |
| `Relief`, `PlanetField` | Altura, pendiente, normal, costa | 3 |
| `Climate`, `Biomes` | Temperatura, humedad, bioma y color | 4 |
| `ChunkGenerator`, `ChunkCache` | Dato de trozo y cache | 5 |
| `MeshBuilder`, `Materials`, `Sea`, `SeaMesh` | Malla, materiales, mar | 6 |
| `PlanetWorld`, `CoordinateFrames`, `SceneRebase`, `EntityFrameStream`, `SimulationRegions` | Esquema y varios cuerpos | 9, 12 |

## Modulos de cliente clave

| Modulo | Responsabilidad | Etapa |
|---|---|---|
| `PlanetRuntime` | Contenedor de piezas y estado global del cliente | 7 |
| `MeshBudget` | Limites de piezas y memoria | 7 |
| `ChunkScheduler` | Orden de trabajo y Actors | 7 |
| `ChunkWorkers`, `ChunkWorker` | Calculo paralelo del dato de trozo | 7 |
| `ChunkStreamer` | Flujo continuo de trozos para recorridos | 7 |
| `TerrainLOD`, `SealedRing`, `SeaRenderer` | Quadtree, trozos sellados, mar | 8 |
| `PlanetWalk*`, `WalkInput` | Personaje sobre el planeta | 10 |
| `OrbitalPlanet`, `DistantBody*` | Vista orbital y marcadores | 11 |
| `PlanetLab`, `PlanetSheet`, `LabUi`, `RouteTest`, `PlanetBuilder` | Panel F6 y pruebas | 13 |

## Como integrarlo en tu juego

1. Copia las tres carpetas y ajusta `Config`.
2. Decide quien crea el planeta: el servidor (`PlanetWorldService` + `PlanetWorldServer`) o solo el cliente (desde tu propio codigo o el panel F6).
3. Si ya tienes camara propia, solo necesitas que respete `Config.Attributes.PlanetWalkActive` (y que tu juego ponga `Config.Attributes.FlightActive` o `FreecamActive` si quieres que la caminata se apague sola).
4. Si no tienes sistema de entrada para caminar, `WalkInput` usa el teclado por defecto.
