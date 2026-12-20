# Etapa 6 - Mallas, materiales y mar

## Que hace

Convierte datos de trozo en piezas visibles: `MeshPart` o `Part` con color por vertice y material PBR opcional. Crea tambien el mar y su malla.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `MeshBuilder.luau` | `MeshBuilder` | Construye la pieza de un trozo a partir de su dato. Pone los atributos `ChunkKey` y `Overlay`. Soporta hasta dos capas de material extra (overlays). |
| `Materials.luau` | `Materials` | Superficies (`SURFACES`), constantes de bioma y nombre de la carpeta de copias (`COPY_FOLDER`, leido de `Config.MaterialFolder`). |
| `Sea.luau` | `Sea` | Logica del mar: nivel, olas, liquido. Funciones puras. |
| `SeaMesh.luau` | `SeaMesh` | Malla del mar alrededor de la camara. |

## Como se conecta

Entrada: dato de `ChunkGenerator`. Salida: piezas que coloca `TerrainLOD` o `SealedRing`. `SeaRenderer` (etapa 8) usa `Sea` y `SeaMesh`.

## Configuracion

- `Config.MaterialFolder` en `Config`.
- Lista de materiales por superficie en `Materials.SURFACES`.

## Ejemplo

```lua
local MeshBuilder = require(Shared:WaitForChild("MeshBuilder"))
local part = MeshBuilder.buildChunk(definition, data, { materials = true, overlays = true })
part.Parent = folder
```

Los nombres exactos de las funciones publicas estan en la cabecera de `MeshBuilder.luau`; `TerrainLOD` y `SealedRing` muestran el uso real.

## Limites y errores comunes

- Si `MaterialService` no tiene la carpeta de `Config.MaterialFolder`, los trozos usan SmoothPlastic. No es un error.
- Las piezas llevan `ChunkKey` para que `TerrainLOD` sepa cual es cual. No las renombres a mano.
- El mar solo existe si la ficha tiene `sea`. Un planeta sin mar no crea `SeaRenderer`.
