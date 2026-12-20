# 01 - Instalacion

## Requisitos

- Roblox Studio actualizado.
- Rojo 7 o posterior (opcional, para sincronizar automaticamente).

## Opcion A: Rojo

1. Copia el repositorio a tu equipo.
2. Abre tu place en Studio y ejecuta `rojo serve` en la carpeta del repositorio.
3. Conecta el plugin de Rojo y sincroniza. El archivo `default.project.json` crea las tres carpetas `PlanetGenerator` en su lugar.
4. No hace falta ninguna otra configuracion: los `require` usan rutas relativas y `ReplicatedStorage.PlanetGenerator`.

## Opcion B: copia manual

En Studio crea esta estructura de Folders y pega cada ModuleScript, Script o LocalScript desde `src/`:

```
ReplicatedStorage
  PlanetGenerator (Folder)
    Config, Seeds, CubeSphere, ...        <- un ModuleScript por archivo .luau

ServerScriptService
  PlanetGenerator (Folder)
    PlanetWorldService (ModuleScript)
    PlanetWorldServer (Script)            <- archivo .server.luau
    PlanetSurfaceAuthority (ModuleScript)

StarterPlayer
  StarterPlayerScripts
    PlanetGenerator (Folder)
      PlanetsClient (LocalScript)         <- archivo .client.luau
      ...resto de ModuleScripts...
      Workers (Folder)
        ChunkWorkerTemplate (Actor)
          ChunkWorker (LocalScript)       <- archivo .client.luau
```

Reglas de nombres: `X.luau` es ModuleScript, `X.server.luau` es Script y `X.client.luau` es LocalScript. El nombre de la instancia no lleva el sufijo.

## Comprobacion rapida

1. Ejecuta el juego (Play o Play Here) en Studio.
2. Pulsa F6. Se abre el panel de pruebas en modo local.
3. Pulsa **Generar** y luego **Ver planeta**. Debe aparecer un planeta con relieve, biomas y mar si la ficha lo incluye.
4. Pulsa **Sobrevuelo** para recorrerlo por el aire, o **Quadtree** para ver la carga por niveles de detalle.

Si algo falla, la consola muestra el modulo y la linea. El panel F6 tambien escribe el informe en la caja de texto inferior.

## Primer planeta desde tu propio codigo (lado cliente)

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))
local Relief = require(Shared:WaitForChild("Relief"))

-- La ficha se construye con PlanetDefinition.fromRecord o con PlanetPresets.
-- PlanetLab y PlanetBuilder muestran el camino completo.
```

Para el camino completo (ficha, quadtree y camara) usa como referencia `PlanetLab` y `PlanetBuilder`. La etapa 8 explica `TerrainLOD`, que es la pieza que crea, mueve y borra los trozos en el cliente.

## Notas

- Los materiales PBR son opcionales. Sin la carpeta `PlanetMaterials` en `MaterialService`, el sistema dibuja los trozos con SmoothPlastic.
- El panel F6 es opcional. Puedes borrar `PlanetLab`, `PlanetSheet`, `LabUi`, `RouteTest`, `PlanetBuilder` y `PlanetsClient` sin afectar al generador.
