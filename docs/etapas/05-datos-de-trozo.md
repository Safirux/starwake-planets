# Etapa 5 - Datos de trozo

## Que hace

Convierte un trozo (direccion de etapa 1) en una tabla de datos: vertices, colores, alturas, superficies y bordes para enlazar con los vecinos. Tambien guarda esos datos en cache.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `ChunkGenerator.luau` | `ChunkGenerator` | `build(definition, address)` devuelve el dato completo de un trozo. Es la misma funcion en el hilo principal y en los Actors. |
| `ChunkCache.luau` | `ChunkCache` | Cache con limite de entradas y orden de uso. Guarda datos de trozo por clave. |

## Como se conecta

Usa etapas 1 a 4. Lo usan `ChunkScheduler`, `ChunkWorkers`/`ChunkWorker`, `SealedRing` y `MeshBuilder`.

## Configuracion

Ninguna propia. El tamano del trozo sale de `chunkLevel` y `radius` de la ficha.

## Ejemplo

```lua
local ChunkGenerator = require(Shared:WaitForChild("ChunkGenerator"))
local ChunkAddress = require(Shared:WaitForChild("ChunkAddress"))

local address = ChunkAddress.new(cubeFace, chunkLevel, x, y)
local data = ChunkGenerator.build(definition, address)
```

## Limites y errores comunes

- El dato de trozo es solo numeros y tablas: se puede enviar entre Actors sin perder precision.
- No guardes Instances dentro del dato; el cliente las crea en la etapa 6.
- La cache no es infinita: `ChunkScheduler` decide que se queda y que se borra (etapa 7).
