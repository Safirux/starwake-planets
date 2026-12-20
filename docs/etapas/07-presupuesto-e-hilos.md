# Etapa 7 - Presupuesto e hilos

## Que hace

Decide cuanto se puede gastar en piezas y memoria, quien calcula cada trozo y en que orden. El calculo pesado de datos de trozo se reparte entre Actors.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `MeshBudget.luau` | `MeshBudget` | Limites de piezas, presupuesto de memoria y prioridades. |
| `ChunkScheduler.luau` | `ChunkScheduler` | Cola de trabajo: pide datos a la cache, a los Actors o al hilo principal y los entrega al quadtree. |
| `ChunkWorkers.luau` | `ChunkWorkers` | Crea copias del Actor plantilla y reparte trabajos entre los workers listos. |
| `ChunkWorker.client.luau` | `ChunkWorker` | LocalScript dentro del Actor: calcula datos de trozo con `ChunkGenerator` y devuelve el resultado. |
| `ChunkStreamer.luau` | `ChunkStreamer` | Flujo de trozos para recorridos largos: prepara los que vienen y libera los que quedan atras. |
| `PlanetRuntime.luau` | `PlanetRuntime` | Estado del cliente: carpeta raiz de piezas, scheduler compartido y metricas. |

## Como se conecta

- `PlanetRuntime.scheduler` es el `ChunkScheduler` unico del cliente.
- `ChunkScheduler` usa `ChunkCache` (etapa 5), `ChunkGenerator` (etapa 5) y `ChunkWorkers` (etapa 7).
- `ChunkWorkers` busca la plantilla en `script.Parent.Workers.ChunkWorkerTemplate` (un `Actor` con el `LocalScript` `ChunkWorker`).
- `TerrainLOD` (etapa 8) y `ChunkStreamer` usan el scheduler.

## Configuracion

No hay valores en `Config`. El numero de Actors, el tamano de cache y las prioridades se ajustan en `ChunkWorkers` y `ChunkScheduler` si lo necesitas.

## Uso

```lua
local PlanetRuntime = require(script.Parent:WaitForChild("PlanetRuntime"))
local folder = PlanetRuntime.rootFolder()      -- carpeta de piezas del planeta
local scheduler = PlanetRuntime.scheduler      -- ChunkScheduler compartido
```

## Limites y errores comunes

- Sin la carpeta `Workers` con `ChunkWorkerTemplate` (Actor + LocalScript), los workers no arrancan; el scheduler calcula entonces en el hilo principal.
- Si un trabajo falla o se pierde, el scheduler recalcula el trozo en el hilo principal. No es un error fatal.
- El numero de Actors depende del equipo del jugador. Cuatro Actors es un buen valor general.
