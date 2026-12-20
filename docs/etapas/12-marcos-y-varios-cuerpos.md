# Etapa 12 - Marcos y varios cuerpos

## Que hace

Da un sistema de coordenadas comun para varios planetas o cuerpos en el mismo mundo, y permite recentrar el mundo sin saltos visibles cuando el jugador se aleja mucho del origen.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `CoordinateFrames.luau` | `CoordinateFrames` | Marcos de referencia entre cuerpos: centro, orientacion, conversion de posiciones y velocidades. |
| `SceneRebase.luau` | `SceneRebase` | Recentrado de la escena: calcula el desplazamiento y lo aplica en un solo paso. El sistema de vuelo y la camara aplican el resultado. |
| `EntityFrameStream.luau` | `EntityFrameStream` | Envio de posiciones de entidades en el marco actual. |
| `SimulationRegions.luau` | `SimulationRegions` | Regiones de simulacion: que zona del sistema tiene fisica activa. |

## Como se conecta

Usa `PlanetWorld` (esquema 2, 2 a 6 cuerpos) y `OrbitalGeometry`. Lo usan `PlanetWorld`, `PlanetWorldClient`, `OrbitalPlanet` y `DistantBodyMarkers`.

## Configuracion

No tiene valores en `Config`. Los cuerpos salen de la ficha del mundo (`PlanetWorld`).

## Limites y errores comunes

- `SceneRebase` no mueve nada por si solo: devuelve el desplazamiento para que el dueno de la fisica y la camara lo apliquen.
- Con un solo planeta en el origen puedes ignorar esta etapa por completo.
- Si usas varios cuerpos, todos deben salir de la misma instantanea `WorldSnapshot`.
