# Etapa 1 - Nucleo matematico

## Que hace

Convierte lo que escribe el jugador en una semilla de 32 bits exacta y da las funciones basicas para hablar de puntos y trozos sobre una esfera.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `Seeds.luau` | `Seeds` | Texto -> semilla de 32 bits; deriva sub-semillas (relieve, clima, mar...). Solo usa enteros exactos (`bit32` y una multiplicacion de 32 bits), asi servidor y clientes obtienen los mismos numeros. |
| `CubeSphere.luau` | `CubeSphere` | Punto de una cara del cubo -> punto de la esfera, y viceversa. Da direccion, cara y coordenada local. |
| `ChunkAddress.luau` | `ChunkAddress` | Direccion de un trozo: cara, nivel y coordenadas. Genera la clave de texto, los vecinos y el padre/hijo en el quadtree. |

## Como se conecta

Es la base de todo. `PlanetDefinition` usa `Seeds`; `ChunkGenerator` y `TerrainLOD` usan `ChunkAddress` y `CubeSphere`; `MeshBuilder` usa `CubeSphere` para colocar vertices.

## Configuracion

Ninguna. Son funciones puras.

## Ejemplo

```lua
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PlanetGenerator")
local Seeds = require(Shared:WaitForChild("Seeds"))
local CubeSphere = require(Shared:WaitForChild("CubeSphere"))

local seed = Seeds.parse("mi planeta")        -- numero entero de 32 bits
local direction = CubeSphere.cubeToSphere(Vector3.new(1, 0.4, -0.3))
print(Seeds.format(seed), direction)
```

## Limites y errores comunes

- No uses `math.random` para la semilla: rompe la igualdad entre servidor y clientes.
- `ChunkAddress` usa un nivel de detalle (`chunkLevel` de la ficha). Un numero demasiado alto multiplica los trozos; los presets ya eligen valores seguros.
- Las direcciones deben estar normalizadas antes de pasarlas a otras etapas.
