# Galeria

Capturas reales del generador de planetas corriendo en Roblox Studio. Todas salen del mismo sistema: una semilla, un planeta, trozos transmitidos por quadtree y materiales PBR opcionales.

![Collage del generador de planetas](assets/showcase/collage.jpg)

## Vistas

### 1. Vista orbital

![Vista orbital del planeta](assets/showcase/01-orbital-view.jpg)

El planeta completo como esfera desde el espacio: cordilleras, cuencas, costa y el horizonte curvo. La usa la etapa 11 (`OrbitalPlanet`, `DistantBody*`).

### 2. Pico alpino

![Pico alpino con pasto y roca](assets/showcase/02-alpine-peak.jpg)

Relieve de montana con color por altura y pendiente: pasto en las zonas bajas y roca gris cerca de la cima. Sale de la etapa 4 (`Climate`, `Biomes`) y la etapa 5 (`ChunkGenerator`).

### 3. Planicie nevada

![Planicie de nieve con crateres](assets/showcase/03-snow-plains.jpg)

Bioma frio: campos de nieve suaves con anillos de crateres y sombreado suave.

### 4. Costa verde

![Costa verde con lago o entrada de mar](assets/showcase/04-green-coast.jpg)

Terreno templado con pasto, un lago o entrada de mar y color de agua segun la profundidad. Sale de la etapa 6 (`Sea`, `SeaMesh`, `SeaRenderer`).

### 5. Tierras altas con niebla

![Cordillera con niebla y crestas lejanas](assets/showcase/05-misty-highlands.jpg)

Cordillera grande con bruma y crestas en capas a la distancia. Muestra el relieve fractal de la etapa 3 (`Relief`, `PlanetField`).

## Como reproducirlo

1. Instala el proyecto con Rojo o copiando las tres carpetas `PlanetGenerator` (ver [`01-instalacion.md`](01-instalacion.md)).
2. Pulsa **Play** en Studio.
3. Pulsa **F6** para abrir el panel de pruebas.
4. Genera un planeta, prueba **Ver planeta**, **Sobrevuelo** y **Caminar planeta**, y cambia la semilla hasta encontrar un mundo que te guste.

Para compartir tus propias capturas, pasate por el Discord de Safix Studios: [discord.gg/nMMUrqnY57](https://discord.gg/nMMUrqnY57).
