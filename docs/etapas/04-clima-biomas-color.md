# Etapa 4 - Clima, biomas y color

## Que hace

Decide que bioma hay en cada punto del planeta y que color le corresponde. Tambien da la capa de material de cada vertice.

## Archivos

| Archivo | Modulo | Responsabilidad |
|---|---|---|
| `Climate.luau` | `Climate` | Temperatura y humedad en un punto segun latitud, altura y ruido. |
| `Biomes.luau` | `Biomes` | Tabla de biomas: nombre, condiciones, color, superficie y material. `Biomes` usa `Materials` para asignar la superficie de cada vertice. |

## Como se conecta

Usa la ficha y `Relief` (la altura cambia el clima). Lo usan `ChunkGenerator` (color por vertice) y `MeshBuilder`.

## Configuracion

- Cada bioma y su color viven en `Biomes.luau`.
- La lista de materiales por superficie vive en `Materials.SURFACES` (etapa 6) y la carpeta de copias en `Config.MaterialFolder`.

## Ejemplo

El resultado se ve en el dato de trozo (`ChunkGenerator.build`): cada vertice lleva color y superficie. En el panel F6 puedes cambiar semilla y ficha y pulsar **Generar** para ver el efecto.

## Limites y errores comunes

- El color no depende de la luz: es color por vertice. Cambia la iluminacion del place para otro aspecto.
- Si quitas un bioma de la tabla, actualiza los presets o las comprobaciones de `PlanetChecks`.
- El mar y la arena de playa se calculan cerca del nivel `sea.level`; cambiar `radius` o `reliefHeight` cambia donde aparece.
