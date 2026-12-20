# Etapa 13 - Panel de pruebas (F6)

## Que hace

Es una herramienta de desarrollo, opcional. Abre con F6 y permite probar el generador sin escribir codigo: semilla, radio, detalle, ficha, pruebas de memoria, quadtree, sobrevuelo, caminar y planeta del servidor.

## Archivos

| Archivo | Modulo / tipo | Responsabilidad |
|---|---|---|
| `PlanetLab.luau` | `PlanetLab` | Panel F6: interfaz, camaras de prueba (orbita, seguimiento, sobrevuelo), botones y ciclo de vida del quadtree de prueba. |
| `PlanetSheet.luau` | `PlanetSheet` | Ficha editable (todos los campos del planeta) y boton Aplicar. |
| `LabUi.luau` | `LabUi` | Paleta, fuentes, botones, formato de numeros y utilidades de interfaz. |
| `RouteTest.luau` | `RouteTest` | Prueba de recorrido: mueve un punto por la esfera y mide carga y liberacion de trozos. |
| `PlanetBuilder.luau` | `PlanetBuilder` | Pruebas de ciclos y comprobaciones; guarda la ficha activa. |
| `PlanetsClient.client.luau` | LocalScript | Arranque del cliente: inicia `PlanetLab`. |

## Como se conecta

Usa las etapas 1 a 11. No lo usa ninguna otra etapa: puedes borrar los seis archivos si no quieres el panel.

## Que contiene despues de la version 0.2.0

- Semilla, radio, detalle, color y atmosfera; **Generar**, **Limpiar**, **Ver planeta**, **Comprobar**.
- **Ciclos** y **Recorrido** (pruebas de memoria, con informe copiable).
- **Quadtree** y **Comprobar quadtree**.
- **Sobrevuelo** (vuelo de prueba sobre la esfera) y **Caminar planeta**.
- **Cargar planeta del servidor** (lee `WorldSnapshot`).
- Ficha editable con **Aplicar**.

Se quitaron los botones de destino, ruta y atraque porque esos modulos ya no forman parte del repositorio.

## Limites y errores comunes

- Los textos del panel estan en espanol.
- El panel es local: crear un planeta en F6 no lo publica al servidor. Para el planeta comun usa **Cargar planeta del servidor**.
- No dejes el panel activo en produccion si no quieres que los jugadores abran pruebas con F6; borra `PlanetsClient` o cambia la tecla en `PlanetLab`.
