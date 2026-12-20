# Etapa 2 - Ficha y presets

## Que hace

Define el planeta completo en una tabla (la "ficha") y ofrece presets y comprobaciones para crearla sin errores.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `PlanetDefinition.luau` | `PlanetDefinition` | Tipo `Definition` y construccion/validacion de la ficha: semilla, radio, `chunkLevel`, relieve, clima, mar, atmosfera. |
| `PlanetPresets.luau` | `PlanetPresets` | Presets de radio y detalle, listos para usar. |
| `PlanetChecks.luau` | `PlanetChecks` | Pruebas de coherencia de la ficha (rangos, IDs de bioma, etc.). |

## Campos importantes de la ficha

| Campo | Significado |
|---|---|
| `seed` | Semilla de 32 bits (etapa 1). |
| `radius` | Radio del planeta en studs (nivel del mar). |
| `chunkLevel` | Nivel base del quadtree: `2^chunkLevel` trozos por cara. |
| `reliefHeight` | Altura maxima del relieve sobre el nivel del mar. |
| `relief` | Parametros del relieve (porcentaje, escalas, ruido). |
| `climate` | Temperatura, humedad y sus variaciones. |
| `sea` | Tipo de liquido, nivel, olas. |
| `atmosphere` | Atmosfera visual (opcional en la vista orbital). |
| `centerX/centerY/centerZ` | Centro del planeta en el mundo. |

## Ejemplo

```lua
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PlanetGenerator")
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))
local Relief = require(Shared:WaitForChild("Relief"))

-- Construye la ficha a partir de semilla, radio y detalle (mira PlanetBuilder
-- para el camino completo con valores por defecto).
```

Revisa `PlanetBuilder.luau` y `PlanetSheet.luau`: son la referencia viva de todos los campos y sus rangos.

## Limites y errores comunes

- Cambiar cualquier campo de la ficha cambia el planeta entero. Si la comunicas al servidor, hazlo con el esquema de la etapa 9.
- Un `chunkLevel` alto con radio pequeno produce trozos mas pequenos que un stud: no es util.
- El relieve se mide en studs sobre `radius`, no sobre el centro.

## Como se conecta

Entrada: `Seeds`. Salida: la ficha que usan `PlanetField`, `ChunkGenerator`, `TerrainLOD`, `PlanetWorld` y `PlanetSurfaceAuthority`.
