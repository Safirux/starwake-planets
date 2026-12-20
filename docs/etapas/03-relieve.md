# Etapa 3 - Relieve

## Que hace

Calcula la altura del terreno en cualquier punto de la esfera: colinas, montanas, costa y fondo del mar.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `Relief.luau` | `Relief` | Ruido fractal determinista sobre la direccion del punto. Devuelve altura normalizada y datos de costa. |
| `PlanetField.luau` | `PlanetField` | Punto de la superficie -> altura final en studs, normal, pendiente y comprobaciones de contacto. `PlanetField.heightAt(definition, x, y, z)` es la puerta de entrada habitual. |

## Como se conecta

Usa `CubeSphere` y `Seeds`. Lo usan `ChunkGenerator` (vertices y normales), `PlanetContact` (colision), `PlanetWalkSession` (punto de aterrizaje) y `TerrainLOD`.

## Configuracion

La altura depende de `reliefHeight` y `relief` en la ficha. No hay valores fijos en el codigo.

## Ejemplo

```lua
local PlanetField = require(Shared:WaitForChild("PlanetField"))
local height = PlanetField.heightAt(definition, 0, 1, 0)  -- altura en el polo +Y
```

## Limites y errores comunes

- `heightAt` espera una direccion normalizada. Si pasas un vector largo, el resultado no tiene sentido.
- El relieve es determinista: con la misma ficha y la misma semilla sale siempre igual, en servidor y cliente.
- El coste crece con los octavos del ruido; valores muy altos de detalle en la ficha encarecen cada trozo.
