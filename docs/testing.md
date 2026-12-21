# Documento de pruebas (testing)

Este documento explica cómo probar el generador de planetas. Describe la estrategia de pruebas, qué se puede probar hoy y qué sigue pendiente. No promete ejecución automatizada en CI.

## 1. Alcance

El proyecto tiene dos tipos de pruebas:

- Pruebas unitarias y de determinismo de los módulos puros: semillas, cubo, direcciones de chunk, definición de planeta, relieve, clima, biomas, materiales y coordenadas.
- Pruebas de integración del pipeline completo: planeta, chunks, mallas, LOD, streaming y océano.

Todas las pruebas requieren Roblox Studio. No hay runtime headless ni runner automatizado en el repositorio.

## 2. Arquitectura de pruebas

Los módulos se dividen en tres capas (ver `docs/03-arquitectura.md`):

- Capa compartida (módulos puros): `src/ReplicatedStorage/PlanetGenerator/`.
- Capa cliente (pipeline, workers, streaming, mallas): `src/StarterPlayer/StarterPlayerScripts/PlanetGenerator/`.
- Capa servidor (autoridad del mundo): `src/ServerScriptService/PlanetGenerator/`.

Las pruebas de la capa compartida pueden ejecutarse en cualquier runtime que pueda requerir los módulos de Roblox. Por eso se ejecutan en Studio, que es el runtime real del proyecto.

## 3. Ejecución en Studio

Pasos:

1. Abre el proyecto en Roblox Studio (con Rojo o manualmente, ver `docs/01-instalacion.md`).
2. Coloca los scripts de prueba como LocalScripts en el lugar del pipeline de cliente, por ejemplo bajo `StarterPlayerScripts`.
3. Ejecuta el juego con Play (F5).
4. Lee la salida: cada prueba escribe su resultado con `assert` y diagnósticos en la ventana de salida.

Los scripts de prueba deben ser puros en cuanto el código bajo prueba; no deben depender de servicios que no existan en el lugar.

## 4. Herramientas necesarias

- Roblox Studio (versión reciente).
- Rojo (opcional, para instalar el proyecto desde el remoto).

## 5. Líneas de cobertura

| Área | Módulos | Requiere Studio | Notas |
|---|---|---|---|
| Semillas, cubo, direcciones de chunk, definición de planeta, relieve, clima, biomas, materiales, coordenadas | `Seeds`, `CubeSphere`, `ChunkAddress`, `CoordinateFrames`, `PlanetDefinition`, `Relief`, `Climate`, `Biomas`, `Materials`, `PlanetField`, `PlanetChecks` | Sí | Solo usan math básico y tablas. |
| Mallas, presupuesto de mallas, scheduler, workers, LOD, streaming, anillo sellado | `MeshBuilder`, `MeshBudget`, `ChunkScheduler`, `ChunkWorkers`, `TerrainLOD`, `ChunkStreamer`, `SealedRing` | Sí | Usan Parts, EditableMesh, Actor, RunService. |
| Océano, runtime de planeta, autoridad del servidor | `Sea`, `SeaMesh`, `PlanetRuntime`, `PlanetBuilder`, `PlanetWorldService`, `PlanetSurfaceAuthority` | Sí | Dependen del servicio de juego y del lugar. |

## 6. Pruebas unitarias (lista)

### 6.1 Semillas

- Semilla válida (entero en el rango permitido, ver `Seeds.MAX = 4294967295`) produce una definición de planeta.
- Semilla fuera de rango (negativa, mayor que `Seeds.MAX`, no entera) se rechaza o normalizada según la política de `Seeds`.

### 6.2 Cubo y geometría de chunk

- Las caras del cubo comparten bordes; `latticeKey` produce la misma clave para direcciones que caen en el mismo anillo.
- El cubo tiene 6 caras y los bordes se cierran (ver `PlanetChecks`).

### 6.3 Direcciones de chunk

- Una dirección válida se resuelve a coordenadas correctas.
- Un índice fuera de rango falla la aserción.
- `all` devuelve los niveles en orden estable.

### 6.4 Definición de planeta

- Radio en el rango permitido (ver `PlanetDefinition`: 500..40000).
- Nivel en el rango permitido (0..8).
- Celdas pares en el rango permitido (2..64).
- El nivel por defecto es 2 y las celdas por defecto son 32.

### 6.5 Relief, clima, biomas y materiales

- El relieve depende solo de la semilla y la posición.
- El clima depende solo de la semilla y la posición.
- Las probabilidades de los biomas suman 1 en el planeta.
- Sin `MaterialService.PlanetMaterials` los chunks usan `SmoothPlastic`; con la carpeta usan las variantes `<baseName>_T5` y `<baseName>_T20`.

### 6.6 Coordenadas

- Transformaciones de posición y rotación conservan las coordenadas (roundtrip de posición).
- Direcciones inválidas se rechazan.

## 7. Pruebas de determinismo

- La misma definición produce los mismos datos de chunk para la misma dirección.
- La misma semilla produce el mismo relieve, clima y biomas.
- Permutar el orden de iteración de direcciones no cambia el fingerprint de la superficie.
- Ejecutar la generación dos veces con la misma semilla da los mismos resultados.
- Ejecutar con un orden de jobs distinto (trabajos fuera de orden) da los mismos resultados.

## 8. Pruebas de geometría

- Cada chunk genera exactamente `cells * cells * 2` triángulos.
- Los bordes de chunks adyacentes comparten aristas; `PlanetChecks` no reporta huecos.
- Las normales de las caras tienen longitud ~1 (tolerancia).
- No hay triángulos degenerados (área 0).
- Los extents respetan `MeshBuilder.MAX_EXTENT = 2048`.
- Los vecinos de un nodo cuadrado en la jerarquía de LOD están dentro del radio de nivel.

## 9. Pruebas de concurrencia

- Peticiones fuera de orden: el scheduler entrega los resultados por dirección.
- Cancelar una petición libera el trabajo (sin referencias colgantes).
- Duplicar una petición da una sola salida (la segunda se resuelve desde la caché).
- Reemplazar el planeta (nueva definición) invalida los datos de la definición anterior.
- Sobrecarga del scheduler: muchas peticiones no rompen el presupuesto de frames (`ChunkScheduler.FRAME_BUDGET`).
- El presupuesto de mallas (`MeshBudget.MAX_LIVE_MESHES`) se respeta.

## 10. Pruebas de integración

- Inicialización de planeta (`PlanetWorld`) y resolución de definición.
- Generación de un chunk y creación de su malla.
- Streaming de chunks (`ChunkStreamer`) y liberación de chunks lejanos.
- Transiciones de LOD (`TerrainLOD`).
- Océano (`Sea`, `SeaMesh`, `SeaRenderer`).
- Múltiples planetas en el mismo lugar.
- Publicación de configuración en el servidor (`PlanetWorldService`).
- Reconstrucción de la superficie (`PlanetSurfaceAuthority`).

## 11. Limitaciones conocidas

- No hay runner headless ni pruebas automatizadas en CI.
- El CI actual solo valida formato (StyLua) y enlaces de documentación.
- Estas pruebas son manuales: se ejecutan abriendo el proyecto en Studio.
- Todas las pruebas de malla, scheduler, workers, LOD, streaming y servidor requieren Studio.

## 12. Cómo añadir una prueba

1. Crear un script de prueba (LocalScript) en el lugar del pipeline de cliente.
2. Escribir la aserción con `assert` y los diagnósticos en la salida.
3. Documentar la prueba en la lista de arriba, en la sección correspondiente.
4. No describir una prueba como ejecutada en CI si el runtime no lo permite.
