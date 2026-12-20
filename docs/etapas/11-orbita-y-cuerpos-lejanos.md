# Etapa 11 - Orbita y cuerpos lejanos

## Que hace

Dibuja el planeta como una esfera lejana con su atmosfera y su superficie cuando la camara esta a distancia orbital. Muestra tambien marcadores de otros cuerpos del sistema.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `OrbitalGeometry.luau` | `OrbitalGeometry` | Geometria de la esfera orbital, atmosfera y parametros de proyeccion. |
| `OrbitalPlanet.luau` | `OrbitalPlanet` | `ScreenGui` con la esfera del planeta, fundido de entrada y salida, primer plano y destinos. Lee `Config.Tags.OrbitalForeground` y `Config.getOrbitalForeground`/`getOrbitalShip` a traves de quien lo llama. |
| `DistantBodyGeometry.luau` | `DistantBodyGeometry` | Forma de los marcadores de cuerpos lejanos. |
| `DistantBodyProjection.luau` | `DistantBodyProjection` | Proyeccion de un cuerpo lejano a pantalla, con oclusion por el planeta principal. |
| `DistantBodyMarkers.luau` | `DistantBodyMarkers` | `ScreenGui` `PlanetGenBodyMarkers`: marcadores de los destinos del catalogo. |

## Como se conecta

Usa `OrbitalGeometry` (compartido), `CoordinateFrames` y `PlanetWorld` (etapa 12/9), y `PlanetWorldClient`. `PlanetLab` lo enciende en sobrevuelo y en vista orbital.

## Configuracion

- `Config.Tags.OrbitalForeground`.
- `Config.getOrbitalForeground()` y `Config.getOrbitalShip(seat)` para mostrar tus propios modelos encima del planeta.

## Limites y errores comunes

- Los marcadores y la vista orbital solo se activan cuando `Config.Attributes.FlightActive` es `true` y `Config.Attributes.FreecamActive` no lo es.
- La vista orbital es solo visual: no crea terreno ni fisica.
- Los nombres de las `ScreenGui` (`PlanetGenOrbitalPlanet`, `PlanetGenDistantSky`, `PlanetGenBodyMarkers`) deben coincidir entre `OrbitalPlanet`, `DistantBodyMarkers` y `PlanetLab`.
