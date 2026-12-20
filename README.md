# Planet Generator (starwake-planets)

Generador de planetas procedurales para Roblox. Crea un planeta esferico completo a partir de una semilla, con relieve, clima, biomas, mar, mallas, niveles de detalle y sincronizacion entre servidor y clientes. Esta escrito en Luau y no depende de ningun otro sistema del juego.

## Que incluye

- Nucleo matematico exacto: semilla de 32 bits, cubo-esfera y direcciones de trozo.
- Ficha de planeta y presets (radio, detalle, relieve, clima, mar).
- Relieve, clima, biomas y color por vertice.
- Trozos, mallas, materiales PBR opcionales y mar con olas.
- Presupuesto de memoria, hilos (Actors) y quadtree con niveles de detalle.
- Autoridad de superficie en el servidor y replica a los clientes.
- Caminar y nadar sobre el planeta.
- Vista orbital, cuerpos lejanos, marcos de coordenadas y varios cuerpos.
- Panel de pruebas F6 (opcional).

## Inicio rapido

1. Copia las tres carpetas `PlanetGenerator` al place, o usa Rojo con `default.project.json`:
   - `src/ReplicatedStorage/PlanetGenerator` -> `ReplicatedStorage.PlanetGenerator`
   - `src/ServerScriptService/PlanetGenerator` -> `ServerScriptService.PlanetGenerator`
   - `src/StarterPlayer/StarterPlayerScripts/PlanetGenerator` -> `StarterPlayer.StarterPlayerScripts.PlanetGenerator`
2. Configura lo que quieras en `ReplicatedStorage.PlanetGenerator.Config` (ver `docs/02-configuracion.md`).
3. Prueba la generacion en Studio con el panel F6 (ver `docs/etapas/13-panel-de-pruebas.md`) o desde tu propio codigo con `PlanetRuntime` y `TerrainLOD`.

No hace falta ningun modulo externo. Los modulos de atraque, rutas y transferencia entre naves que usaba el proyecto original no forman parte de esta version: dependian de un sistema de vuelo ajeno al generador.

## Documentacion

| Documento | Contenido |
|---|---|
| `docs/00-inicio.md` | Mapa de lectura y que archivo hace que |
| `docs/01-instalacion.md` | Instalar con Rojo o a mano, primer planeta |
| `docs/02-configuracion.md` | Valores de Config, materiales, atributos y teclas |
| `docs/03-arquitectura.md` | Capas, modulos y flujo de datos |
| `docs/etapas/01-nucleo-matematico.md` ... `13-panel-de-pruebas.md` | Una etapa por documento |

## Requisitos

- Roblox Studio actualizado (soporte de Luau con tipos y Actores).
- Rojo 7 o posterior, solo si quieres sincronizar `src/` automaticamente.

## Licencia

MIT. Ver `LICENSE`.
