# Etapa 8 - Quadtree y anillo

## Que hace

Es la pieza central del cliente. Decide que trozos se ven, con que nivel de detalle, los crea, los enlaza con sus vecinos y los borra cuando salen de presupuesto. El anillo sellado tapa huecos lejanos y `SeaRenderer` dibuja el mar.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `TerrainLOD.luau` | `TerrainLOD` | Quadtree sobre las seis caras: subdivision por distancia a la camara, carga de trozos, piezas, colision (`contact`) y vista orbital (`setOrbitalDormant`, `setOrbitalOpacity`). |
| `SealedRing.luau` | `SealedRing` | Trozo o anillo de baja resolucion que cubre el horizonte cuando los trozos cercanos aun no estan listos. |
| `SeaRenderer.luau` | `SeaRenderer` | Mar del planeta: crea y mueve la malla de la etapa 6 y ajusta la altura del oleaje (`surfaceOffset`). |

## Como se conecta

Entrada: `definition` (etapa 2), `scheduler` y carpeta de `PlanetRuntime` (etapa 7). Usa `ChunkGenerator`, `MeshBuilder`, `SeaMesh` y `MeshBudget`.

## Uso

El camino completo esta en `PlanetLab.startLod` y en `PlanetLab` al cargar el planeta del servidor:

```lua
local lod = TerrainLOD.new(definition, PlanetRuntime.scheduler, PlanetRuntime.rootFolder(),
	"biomes", function(): Vector3
		local camera = Workspace.CurrentCamera
		return if camera then camera.CFrame.Position else Vector3.zero
	end, TerrainLOD.DEFAULT_SPLIT_FACTOR, { materials = true, overlays = true })
```

Metodos utiles: `lod.running`, `lod.definition`, `lod:contact(position)` (devuelve un `Hit` o nil), `lod:stats()`, `lod:check()`, `lod:stop()`.

## Limites y errores comunes

- `TerrainLOD` debe pararse antes de crear otro. El panel F6 lo hace al cambiar de ficha o de modo.
- `contact` solo responde sobre trozos ya cargados; si devuelve nil, espera o acerca la camara.
- El quadtree es solo de cliente. El servidor no crea trozos visuales.
