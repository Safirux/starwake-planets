# Etapa 9 - Servidor y autoridad

## Que hace

Publica una ficha comun del servidor para que todos los clientes construyan el mismo planeta y valida los cambios de superficie.

## Archivos

| Archivo | Modulo / tipo | Responsabilidad |
|---|---|---|
| `PlanetWorld.luau` | `PlanetWorld` | Esquema de la instantanea (version 2, de 2 a 6 cuerpos): leer, escribir, validar y serializar la ficha del mundo. |
| `PlanetWorldService.luau` | `PlanetWorldService` | Logica del servidor: ficha canonica, revision, catalogo y sustitucion. |
| `PlanetWorldServer.server.luau` | Script | Arranque: crea el `StringValue` `WorldSnapshot` en `ReplicatedStorage.PlanetGenerator` y lo mantiene al dia. |
| `PlanetWorldClient.luau` | `PlanetWorldClient` | Cliente: `read()` devuelve la instantanea y la ficha; `catalog()`, `previewIndex()`, `selectPreview(i)`. |
| `PlanetSurfaceAuthority.luau` | `PlanetSurfaceAuthority` | Autoridad de la superficie: estado activo del planeta y cambios permitidos. |

## Como se conecta

Usa `PlanetDefinition` y `ChunkAddress`. Lo usan `PlanetLab` (boton "Cargar planeta del servidor"), `OrbitalPlanet`, `DistantBodyMarkers` y `PlanetWorld`.

## Uso

Cliente:

```lua
local PlanetWorldClient = require(script.Parent:WaitForChild("PlanetWorldClient"))
local snapshot, definition, err = PlanetWorldClient.read()
if definition then
	-- construir el planeta con definition (etapa 8)
end
```

## Limites y errores comunes

- El servidor no envia terreno: envia la ficha. Cada cliente genera lo mismo a partir de ella.
- La instantanea vive en `ReplicatedStorage.PlanetGenerator.WorldSnapshot`. El nombre lo usa `PlanetWorld`; si lo cambias, hazlo en un solo lugar.
- Los modulos de atraque, rutas y transferencia entre naves del proyecto original se quitaron: dependian de un sistema de vuelo externo.
