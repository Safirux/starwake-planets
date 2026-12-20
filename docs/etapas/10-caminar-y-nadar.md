# Etapa 10 - Caminar y nadar

## Que hace

Permite bajar del vuelo y caminar sobre la superficie del planeta, con gravedad hacia el centro y nado en el mar. Es opcional.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `PlanetContact.luau` | `PlanetContact` | Tipo `Hit`: punto, normal, distancia y trozo de contacto. |
| `PlanetKinematics.luau` | `PlanetKinematics` | Movimiento sobre una esfera: tangentes, orientacion y paso del personaje. |
| `PlanetSwim.luau` | `PlanetSwim` | Logica de nado: `canSwim` y `step`. |
| `PlanetWalkMotor.luau` | `PlanetWalkMotor` | Fuerza radial, orientacion, salto y nado del personaje. `start()` cambia el personaje; `stop()` lo restaura. |
| `PlanetWalkCamera.luau` | `PlanetWalkCamera` | Camara con "arriba" en la normal del planeta. |
| `PlanetWalkSession.luau` | `PlanetWalkSession` | Sesion completa: elige el punto de aterrizaje, espera suelo, arranca motor, camara y entrada, y lo restaura todo al salir. |
| `WalkInput.luau` | `WalkInput` | Entrada: `InputContext` de `ReplicatedStorage.Inputs` o teclado y raton por defecto. |

## Como se conecta

Usa `PlanetField` (altura), `TerrainLOD:contact` (etapa 8) y `SeaRenderer.surfaceOffset` (etapa 8). `PlanetWalkSession` lo usa `PlanetLab` (boton "Caminar planeta").

## Configuracion

- `Config.Attributes`: `FlightActive`, `FreecamActive`, `PlanetWalkActive`, `Swimming`.
- `Config.WalkInputContext` y `Config.Keys`.

## Uso

```lua
local session = PlanetWalkSession.new(lod, function() return panelOpen end, print)
session:start()   -- devuelve false si no se puede
-- ...
session:stop()
```

## Limites y errores comunes

- Necesita un personaje normal de pie (Humanoid con HumanoidRootPart).
- La caminata se detiene sola si pones `Config.Attributes.FlightActive` o `Config.Attributes.FreecamActive` en `true`.
- Mientras camina, el sistema pone `Config.Attributes.PlanetWalkActive` en `true`. Tu camara debe ceder el control cuando lo vea.
- Si tu juego no tiene `ReplicatedStorage.Inputs.PlanetWalk`, se usan las teclas de `Config.Keys` y el raton bloqueado en el centro.
