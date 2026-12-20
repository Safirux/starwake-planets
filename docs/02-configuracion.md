# 02 - Configuracion

Todo lo que un place puede cambiar sin tocar el codigo esta en `ReplicatedStorage.PlanetGenerator.Config` (`src/ReplicatedStorage/PlanetGenerator/Config/Config.luau`).

## Campos de Config

| Campo | Valor por defecto | Que hace |
|---|---|---|
| `MaterialFolder` | `"PlanetMaterials"` | Carpeta en `MaterialService` con las copias `_T5` y `_T20` de cada material. Si no existe, se usa SmoothPlastic. |
| `Attributes.FlightActive` | `"FlightActive"` | Atributo del jugador que indica que vuela. Mientras sea `true`, la caminata no arranca y la camara planetaria se apaga. |
| `Attributes.FreecamActive` | `"FreecamActive"` | Atributo del jugador que indica camara libre. Mismo efecto que el anterior. |
| `Attributes.PlanetWalkActive` | `"PlanetWalkActive"` | Atributo que el sistema pone en `true` mientras el jugador camina sobre el planeta. Lo lee tu camara para ceder el control. |
| `Attributes.Swimming` | `"PlanetSwimming"` | Atributo que indica si el personaje esta nadando. |
| `Tags.OrbitalForeground` | `"PlanetOrbitalForeground"` | Etiqueta de CollectionService para piezas que deben verse encima del planeta en la vista orbital. |
| `WalkInputContext` | `"PlanetWalk"` | Nombre del `InputContext` dentro de `ReplicatedStorage.Inputs` que usa `WalkInput`. Si no existe, se usa el teclado y el raton. |
| `Keys.*` | W, S, A, D, Espacio, Ctrl izquierdo | Teclas de la entrada de respaldo. |

## Ganchos (funciones)

| Funcion | Devuelve | Uso |
|---|---|---|
| `Config.getOrbitalForeground()` | `{ Instance }` | Modelos extra que se dibujan encima del planeta en la vista orbital. |
| `Config.getOrbitalShip(seat)` | `Model?` | Vehiculo que debe verse cuando el jugador esta sentado en `seat`. |

Ejemplo de adaptacion a un juego con naves:

```lua
function Config.getOrbitalShip(seat: BasePart): Model?
	local model = seat:FindFirstAncestorOfClass("Model")
	return if model and model:GetAttribute("IsShip") then model else nil
end
```

## Materiales

`Materials.SURFACES` nombra hasta tres variantes por superficie: por ejemplo `"03_048_Grass001, 03_051_Grass005"`. Para usarlas:

1. Crea en `MaterialService` una carpeta llamada como `Config.MaterialFolder`.
2. Dentro, crea un `MaterialVariant` por material base con una de estas dos copias: `Nombre_T5` (tile de 5 studs) o `Nombre_T20` (tile de 20 studs), con `BaseMaterial` y `MaterialPattern` a tu gusto.
3. Los trozos lejanos usan `_T20` y los cercanos `_T5`, si existen.

Para cambiar la lista de materiales de una superficie, edita `Materials.SURFACES` en `src/ReplicatedStorage/PlanetGenerator/Materials/Materials.luau`. El orden importa: el primero es el principal; los demas son capas opcionales de mezcla.

## Ficha de planeta

La ficha (`PlanetDefinition.Definition`) se crea con `PlanetPresets` o `PlanetDefinition`. Campos importantes: `seed`, `radius`, `chunkLevel`, `reliefHeight`, `relief`, `climate`, `sea`, `atmosphere`. La etapa 2 los explica uno por uno.

## Camara y atributos

`PlanetWalkSession` lee `Config.Attributes.FlightActive` y `Config.Attributes.FreecamActive` para saber si debe detenerse, y escribe `Config.Attributes.PlanetWalkActive` para que tu camara (por ejemplo, una camara de hombro) ceda el control. Si tu juego usa otros nombres, cambialos en `Config`; no hace falta tocar los modulos.
