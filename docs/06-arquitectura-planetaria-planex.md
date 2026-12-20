---
fuente: "Documento que Miguel pasó al chat del terreno el 15 nov 2026"
copiado: 2026-11-15
tags: [starwake, doc, terreno, referencia]
---
# Starwake · 06 · Arquitectura planetaria (referencia PLANEX)

> Documento de referencia que Miguel pasó el 15 nov 2026. Se guarda tal cual; solo se cambió el marcado de las fórmulas para que Obsidian las muestre. Las decisiones de Starwake están en [[05 Terreno procedural]].

**Para STARWAKE aplicaría la arquitectura planetaria más reciente que PLANEX describe: terreno por heightmaps, proyección Cube Sphere, chunks seleccionados mediante quadtree, EditableMeshes de tamaño fijo y generación de datos repartida entre servidor y cliente.** La conectaría con un sistema de coordenadas relativas, representaciones simplificadas para cuerpos lejanos y un fondo galáctico que se actualice únicamente cuando sea necesario.

Esa combinación es reproducible. Lo que no podemos reproducir literalmente es su implementación privada: faltan sus funciones completas de generación, formatos de datos, reglas de caché, transiciones y código de sincronización. Por eso distinguiré:

- **Documentado:** el equipo explica que lo utiliza o lo utilizó.
- **Pendiente o experimental:** lo propone, lo prueba o reconoce problemas.
- **Propuesta para STARWAKE:** una implementación nuestra que completa los detalles no publicados.

Aquí «actual» significa **el último estado respaldado por las fuentes recopiladas**, no una auditoría del proyecto privado de PLANEX. La aplicación a STARWAKE es un diseño técnico; todavía no hemos contrastado esta arquitectura con sus scripts existentes.

---

**La evolución de PLANEX explica qué conviene adoptar y qué problemas ya encontraron por el camino.**

| Etapa y fecha | Tecnología documentada | Problema encontrado | Solución o evolución | Qué significa para STARWAKE |
|---|---|---|---|---|
| Primeros prototipos, relatados el 13 de marzo | Planetas con mallas, órbitas sencillas y controlador de gravedad de EgoMoose. | Superficies limitadas y dificultades para convertir la idea en planetas explorables. | Pasan a terreno procedural. | Una esfera visual y un controlador gravitatorio no constituyen todavía un motor planetario. |
| Etapa de Roblox Terrain, relatada el 13 de marzo | Generación por semillas, ruido y colocación determinista de vegetación. | Escrituras de vóxeles costosas; terreno irregular para el controlador de gravedad. | Optimizan generación, prueban LOD local y crean gravedad propia. | Conservar la generación determinista; evitar asumir que Terrain resolverá bien todas las escalas esféricas. |
| Optimización del motor inicial, marzo | Generación en servidor, agua mediante malla y vegetación personalizada. Reportan unos 12 segundos por planeta. | Generación completa costosa y colocación de muchos modelos. | Separan tareas y reducen cálculos. | Distribuir responsabilidades ayuda, pero generar todo el planeta sigue siendo una estrategia distinta de cargar detalle bajo demanda. |
| 20 de marzo | Floating Origin cada 20.000 studs, Planetary Origin y seguimiento relativo de clientes. | Pérdida de precisión a grandes distancias. | Mantener la escena física cerca del origen. | Las coordenadas del universo deben separarse de las posiciones de Roblox. |
| 14 de abril | Marching Cubes, EditableMeshes por chunks y colores interpolados. | Miles de Parts consumían demasiada memoria. | Representar visualmente el terreno con mallas. | Los datos volumétricos no necesitan convertirse en miles de piezas visibles. |
| 14 de abril | Propuesta híbrida de mallas visuales y Parts de colisión cercanas. | Reconstruir colisiones detalladas de mallas era demasiado lento. | Separar representación visual y contacto físico. | Diseñar las colisiones como un subsistema propio desde el principio. |
| 16–18 de mayo | 4trd menciona octrees; CSOKA explica después quadtree con tres subdivisiones anidadas. | Adaptar generación, distancia y superficie esférica. | Subdividir regiones cercanas y conservar regiones lejanas simples. | El quadtree está confirmado; el papel definitivo del octree no está establecido. |
| 17–31 de mayo | Integración espacial y trabajo en Planet-Sync. | Distintos clientes podían usar orígenes diferentes. | Representación relativa y reconciliación de posiciones. | El Floating Origin introduce un problema de red, además del problema visual. |
| 27 de junio | Marching Cubes, occupancy blending, chunks y Cube Sphere. | Llevar el terreno personalizado a un planeta. | Proyección esférica y carga por proximidad. | Cube Sphere organiza la superficie; Marching Cubes resuelve la vía volumétrica. |
| 28 de junio | Representación de planetas mediante ViewportFrame compatible con el terreno cercano. | Mostrar el planeta completo desde el espacio. | Una representación distante separada. | No hace falta dibujar el terreno de superficie completo para mostrar un planeta desde lejos. |
| 1 de julio | Versión heightmap priorizada; sistema voxelado desactivado. | La vía voxelada rendía peor y no estaba suficientemente pulida. | Preparar la pre-alpha con heightmaps. | La primera versión de STARWAKE puede tener superficies explorables sin resolver todavía excavación volumétrica. |
| 3 de julio | Movimiento basado en la altura matemática, orientación esférica y estados propios. | Dependencia problemática de las colisiones de Roblox. | Consultar directamente la superficie matemática. | El personaje puede apoyarse en datos del terreno, aunque naves y estructuras requieren más trabajo. |
| 8 de julio | Edición del terreno existente en pruebas, pero sin replicación correcta. | Otros jugadores no veían las modificaciones. | Desactivarla para pre-alpha y posponerla. | Minería local, minería multijugador y persistencia son tres hitos distintos. |
| 3–11 de agosto | Pruebas con EditableImage, contenido estático y SurfaceAppearance. | Imágenes procedimentales y ViewportFrames presentaban fallos. | Reconstrucción de imágenes en cliente; alternativas propuestas por terceros. | No tratar sus normal maps como una función integrada y resuelta. |
| 16 de agosto | Sellado de chunks y quadtree dinámico. | Presupuestos de memoria y geometría. | Mallas de tamaño fijo y detalle adaptativo. | Este es uno de los núcleos más útiles para STARWAKE. |
| 6 de septiembre | Rasterizador galáctico propio, estrellas como puntos y cielo reutilizado por región. | Demasiados objetos estelares y actualizaciones. | Convertir la galaxia distante en una representación visual cacheada. | La galaxia visible puede ser barata aunque el catálogo de sistemas sea grande. |
| 13 de octubre | Desvanecimiento transparente en LOD lejanos. | Uniones visibles entre planeta distante y terreno cercano. | Transición visual entre representaciones. | El cambio de escala necesita trabajo específico. |
| 20 de octubre | Cuantización, predicción, decorrelación, buffers y Zstd. | La transferencia servidor→clientes se convierte en cuello de botella. | Reducir el tamaño de los datos de chunks. | Descargar CPU al servidor desplaza parte del coste a red y servidor. |
| 25–26 de octubre | Heightmaps de ruido, colores por vértice, trabajo en erosión y nieve según pendiente. | Relieve poco convincente y materiales todavía sencillos. | Mejorar la forma del terreno y reutilizar pendientes. | La calidad visual depende del campo de alturas y del sombreado, no solo de añadir polígonos. |
| 1–4 de noviembre | Aclaraciones de seal frente a bake, quadtree, límites del Floating Origin y mayor capacidad galáctica. | Memoria, conversión estática y escalabilidad. | Mantener varias optimizaciones complementarias. | No existe una única técnica que elimine todos los límites. |

Dos reconciliaciones son especialmente importantes.

**La ruta voxelada no desaparece necesariamente, pero deja de ser la base de la versión que preparan para pre-alpha.** Tener Marching Cubes documentado en junio no permite afirmar que cada chunk visible de octubre se genere mediante Marching Cubes.

**El relato republicado en noviembre puede ser anterior al anuncio de octubre.** En la respuesta antigua, el servidor envía heightmaps y el cliente calcula normales y colores. En octubre, CSOKA dice que el servidor calcula también vértices y colores. No conocemos la fecha exacta de esa transición ni si ambas rutas coexistían.

---

**El motor que podemos reconstruir tiene varias capas que representan los mismos lugares con diferentes costes.**

| Capa | Representación documentada | Trabajo principal |
|---|---|---|
| Universo lógico | Sistemas, planetas y posiciones procedimentales. | Saber qué existe y dónde está. |
| Galaxia distante | Rasterización de puntos y cielo cacheado. | Mostrar muchas estrellas sin convertirlas todas en objetos activos. |
| Planetas distantes | Representación mediante ViewportFrame. | Mostrar cuerpos completos y movimientos relativos. |
| Superficie cercana | Heightmaps, chunks, quadtree y EditableMeshes selladas. | Dibujar detalle donde lo necesita el jugador. |
| Movimiento superficial | Consulta matemática del terreno. | Mantener al personaje sobre la superficie esférica. |
| Red | Datos de generación y posiciones relativas. | Mantener clientes coherentes sin replicar toda la geometría editable. |
| Terreno modificable | Vía voxelada experimental. | Excavación y cambios volumétricos; integración incompleta en las fuentes. |

La consecuencia para STARWAKE es sencilla: **un planeta no debe ser un único objeto gigantesco con una única resolución y un único comportamiento físico**.

Debe tener una identidad y unos datos comunes, pero varias representaciones. El planeta visto desde una estación y el suelo bajo los pies tienen que coincidir geográficamente, aunque se dibujen de manera distinta.

---

**La primera pieza de STARWAKE debería ser una definición planetaria determinista y versionada.**

PLANEX confirma generación mediante semillas. La estructura exacta siguiente es una propuesta nuestra:

| Dato | Función |
|---|---|
| `PlanetId` | Identidad estable del planeta. |
| `Seed` | Reproducir sus características. |
| `GeneratorVersion` | Identificar qué algoritmo interpreta la semilla. |
| `Radius` | Radio base en studs. |
| Parámetros de relieve | Frecuencias, amplitudes, continentes, montañas y cráteres. |
| Nivel del mar | Separar tierra y océano. |
| Parámetros ambientales | Temperatura, colores y distribución de biomas. |
| Marco espacial | Sistema, posición y orientación del cuerpo. |
| Revisión de modificaciones | Saber qué versión del terreno persistente corresponde cargar. |

**La semilla sola no garantiza que el planeta permanezca igual.** Si cambiamos el generador, la misma semilla puede producir otra montaña y dejar una instalación enterrada.

Para STARWAKE esto afecta directamente a asentamientos, estaciones de superficie y lugares narrativos. Por eso fijaría desde el principio el par:

`semilla + versión del generador`

También separaría las semillas de terreno, vegetación y objetos. Así, añadir una especie vegetal no cambia accidentalmente la distribución de rocas o edificios por haber alterado el orden de llamadas aleatorias.

Esta organización no está publicada por PLANEX; es necesaria para convertir su enfoque procedural en un mundo mantenible.

---

**La Cube Sphere permite organizar un planeta con seis dominios cuadrados fáciles de subdividir.**

Una esfera tradicional tiene una distribución incómoda cerca de los polos. La Cube Sphere parte de las seis caras de un cubo y las proyecta sobre una esfera.

Para una cara definimos tres vectores:

- `N`: dirección hacia fuera de la cara.
- `U` y `V`: ejes sobre esa cara.
- `u` y `v`: coordenadas entre −1 y 1.

Una implementación inicial sería:

$$
q=N+uU+vV
$$

$$
d=\frac{q}{\lVert q\rVert}
$$

$$
p=(R+h(d))d
$$

Aquí `d` es la dirección desde el centro, `R` el radio y `h(d)` la elevación del terreno.

**Esta normalización es una propuesta concreta para STARWAKE; PLANEX confirma Cube Sphere, pero no publica su fórmula exacta de proyección.**

El procedimiento sería:

1. Dividir una región de una cara en una cuadrícula.
2. Convertir cada punto de la cuadrícula en una dirección esférica.
3. Evaluar la altura en esa dirección.
4. Desplazar el punto hacia fuera según esa altura.
5. Conectar los puntos con triángulos.

Hay tres detalles que determinan si funciona bien.

**El relieve debe evaluarse de manera coherente entre caras.** Si cada cara usa un ruido 2D independiente, aparecerán discontinuidades. Una solución para STARWAKE es evaluar el ruido en la dirección tridimensional `d`, usando una misma función para todas las caras.

**Los bordes compartidos necesitan coordenadas canónicas.** Dos chunks vecinos deben evaluar exactamente la misma posición cuando se refieren al mismo punto del borde. Es preferible derivarla de índices enteros del árbol y una transformación común.

**La proyección no distribuye uniformemente las distancias.** Un mismo paso en `u,v` no mide lo mismo en toda la esfera. Esto afecta a resolución, pendiente, erosión y densidad de vegetación. Debe medirse en posiciones esféricas reales, no suponerse a partir de la cuadrícula plana.

---

**El heightmap es la función que define el relieve, y no tiene por qué ser una imagen.**

En este contexto puede ser una función matemática o una cuadrícula de valores:

$$
h(d)=\text{elevación de la superficie en la dirección }d
$$

PLANEX describe ruido y muestreo a una resolución determinada. Para STARWAKE empezaría con una función sencilla y después la ampliaría:

- Una componente de baja frecuencia para grandes masas.
- Otra para montañas y mesetas.
- Detalle pequeño para irregularidades cercanas.
- Modificadores regionales para cráteres, cañones o zonas de aterrizaje.

Esta combinación es una propuesta, no una fórmula extraída de PLANEX.

**Una superficie radial por heightmap solo ofrece una altura por dirección.** Puede representar montañas, valles y cráteres, pero no una cueva con techo y suelo independientes en la misma dirección.

Eso establece una frontera clara:

| Necesidad de STARWAKE | ¿Basta el heightmap? |
|---|---|
| Caminar por un planeta | Sí. |
| Aterrizar en una superficie | Sí, con una solución de contacto adecuada. |
| Montañas, valles y cráteres | Sí. |
| Rebajar o elevar una superficie sin crear túneles | Puede bastar. |
| Cuevas, arcos y excavación libre | Requiere otra representación o geometría adicional. |

Para la primera implementación conservaría el heightmap como fuente común de terreno, colores, pendiente y colocación de objetos. La minería volumétrica se integraría después como extensión deliberada.

---

**El quadtree determina cuánto detalle merece cada región del planeta.**

PLANEX confirma la regla básica: una región grande y poco detallada se divide en cuatro cuando el jugador se acerca.

Para STARWAKE propondría un árbol por cara de la Cube Sphere. Cada nodo tendría una identidad lógica:

`PlanetId / Face / Level / X / Y`

Un nodo puede estar representado por una malla o por sus cuatro hijos. La regla importante es que **dividir aumenta la densidad de detalle de una región, no la extensión total del planeta representado**.

Por ejemplo, si cada chunk tiene 32 × 32 celdas:

- Contiene 33 × 33 = **1.089 vértices** antes de bordes adicionales.
- Contiene **2.048 triángulos**.
- Al dividirlo, cuatro chunks cubren la misma región con mayor resolución espacial.

Son valores ilustrativos para STARWAKE, no parámetros conocidos de PLANEX.

No fijaría únicamente una distancia de activación. La decisión debería considerar:

- Distancia a la superficie del chunk.
- Tamaño del chunk.
- Error geométrico estimado.
- Resolución de pantalla y campo de visión.
- Presupuesto disponible.
- Dirección y velocidad del movimiento.

Una estimación útil del error visible es:

$$
error_{\text{pantalla}}\approx
\frac{error_{\text{mundo}}}{distancia}
\frac{alto_{\text{pantalla}}}{2\tan(FOV_y/2)}
$$

Esta fórmula es una herramienta de diseño nuestra. Permite entender por qué una montaña grande necesita subdivisión antes que una zona casi plana.

Aplicaría también **histéresis**: un umbral para subdividir y otro más relajado para volver a unir. Así se evita reconstruir los mismos chunks repetidamente cuando el jugador oscila alrededor de una distancia límite.

La sustitución tendría que ser progresiva:

1. Mantener visible el padre.
2. Solicitar los datos de los hijos.
3. Construir los hijos.
4. Activarlos cuando exista cobertura suficiente.
5. Retirar el padre.
6. Liberar sus recursos.

Destruir primero el padre produciría agujeros mientras llegan los datos nuevos.

---

**Las costuras requieren resolver geometría, normales y transición visual por separado.**

Este es uno de los huecos más importantes de la documentación de PLANEX.

Sabemos que usa un desvanecimiento transparente en la transición lejana. No sabemos cómo resuelve todos los encuentros geométricos entre niveles.

Para STARWAKE distinguiría:

| Problema | Causa | Solución propuesta |
|---|---|---|
| Grieta entre chunks del mismo nivel | Muestras de borde diferentes. | Coordenadas y alturas compartidas. |
| Grieta entre distintos niveles | Un borde tiene más vértices que el otro. | Triangulación de transición o adaptación del borde. |
| Línea de iluminación | Normales calculadas con información diferente. | Muestreo coherente fuera del borde. |
| Salto al cambiar de LOD | La geometría nueva tiene otra forma. | Transición geométrica o visual controlada. |
| Diferencia con el planeta distante | Datos, colores o iluminación diferentes. | Fuente procedural común y calibración de ambas representaciones. |

Como primera solución de altura, limitaría a un nivel la diferencia entre vecinos y usaría patrones de triangulación de borde. Unas faldas geométricas pueden ocultar algunas grietas durante el prototipo, pero no sustituyen una solución correcta, especialmente al mirar desde abajo o cerca de acantilados.

Para las normales calcularía muestras adicionales alrededor del chunk. Esa banda exterior permite obtener pendientes sin tratar el borde como si el terreno terminara allí.

**La normal radial y la normal del terreno no son lo mismo.** La radial indica qué significa «arriba» respecto al planeta. La normal geométrica describe la inclinación de una montaña y determina su iluminación.

---

**El sellado de EditableMesh reduce memoria, pero exige gestionar toda la vida del chunk.**

El flujo documentado por CSOKA es:

`datos → EditableMesh A → EditableMesh B → MeshPart → destruir A`

Las llamadas concretas son:

| Operación | API |
|---|---|
| Crear la malla de construcción | `AssetService:CreateEditableMesh()` |
| Añadir geometría | `AddVertex`, `AddTriangle` |
| Crear atributos | `AddNormal`, `AddColor` |
| Asignarlos a caras | `SetFaceNormals`, `SetFaceColors` |
| Crear la copia de tamaño fijo | `CreateEditableMeshAsync(Content.fromObject(A), {FixedSize = true})` |
| Crear el objeto visible | `CreateMeshPartAsync(Content.fromObject(B), opciones)` |
| Liberar la construcción | `A:Destroy()` |

El `FixedSize = true` explícito haría visible la intención del código. Esa modalidad conserva edición de valores, pero impide añadir o quitar elementos y consume menos memoria. [Documentación de AssetService](https://create.roblox.com/docs/reference/engine/classes/AssetService#CreateEditableMeshAsync)

En STARWAKE cada chunk conservaría referencias a su `MeshPart` y a B. Al descargarlo se liberarían ambos cuando ya no los use ninguna representación.

El sistema también tendría que cubrir fallos:

- Si falla la creación de B, liberar A.
- Si falla el MeshPart, liberar lo que ya se creó.
- Si el jugador se aleja durante la construcción, descartar el resultado obsoleto.
- Si la nueva malla no está lista, conservar la anterior.
- Limitar la cantidad de construcciones simultáneas, porque A y B se solapan temporalmente.

**Sellar no reduce automáticamente la cantidad de triángulos ni elimina el presupuesto editable.** Por eso necesita al quadtree.

La documentación actual señala 60.000 vértices y 20.000 triángulos por EditableMesh, además de presupuestos de memoria del cliente. Las cifras históricas de «8 mallas» y «7.000 polígonos» no deben convertirse en constantes del motor de STARWAKE. [Límites de EditableMesh](https://create.roblox.com/docs/reference/engine/classes/EditableMesh#limitations)

También mantendría cada malla en coordenadas pequeñas respecto a un ancla cercana al chunk. Introducir posiciones enormes dentro de los vértices puede conservar problemas de precisión aunque movamos después el MeshPart.

**El bake estático sería una alternativa medida, no el procedimiento por defecto para todo.** Usaría `CreateDataModelContentAsync` para estudiar contenido que cambia poco y puede amortizar la conversión. El resultado pertenece a la sesión; no sustituye la persistencia del mundo. [Referencia de conversión](https://create.roblox.com/docs/reference/engine/classes/AssetService#CreateDataModelContentAsync)

---

**El servidor debe producir datos reutilizables y el cliente debe construir la representación que necesita.**

Para acercarnos a la descripción de octubre de PLANEX, la primera versión distribuida de STARWAKE podría funcionar así:

1. El cliente determina qué regiones necesita.
2. Envía solicitudes de chunks identificables.
3. El servidor valida las solicitudes.
4. Reutiliza una entrada de caché o calcula los datos.
5. Envía geometría y atributos empaquetados.
6. El cliente construye y sella las mallas.
7. El cliente retira las regiones que dejan de ser necesarias.

No enviaría una instancia EditableMesh esperando que Roblox replique su contenido como si fuera terreno convencional.

El servidor necesitaría una caché cuya clave incluyera:

`planeta + versión del generador + chunk + revisión del terreno`

Así, dos jugadores que solicitan la misma región pueden compartir el trabajo de generación.

También necesita límites: una caché ilimitada termina convirtiéndose en otro problema de memoria. Mantendría datos de uso reciente y eliminaría entradas antiguas cuando se alcance un presupuesto.

El cliente necesitaría una cola con prioridades:

- Suelo inmediatamente necesario.
- Terreno hacia el que se mueve.
- Regiones cercanas visibles.
- Detalle secundario.
- Prefetch distante.

Para una nave rápida, la prioridad debe anticipar la trayectoria. Cargar únicamente alrededor de su posición actual llega tarde.

**Mover trabajo al servidor no lo vuelve gratuito.** El coste puede pasar de CPU del cliente a CPU del servidor, tráfico y latencia de carga. Por eso los tiempos de generación, compresión, transferencia y construcción deben medirse por separado.

---

**La compresión de PLANEX es reproducible en sus principios, pero su formato binario exacto no está publicado.**

Las técnicas declaradas son cuantización, predicción MED, decorrelación de color, buffers, empaquetado y Zstd.

Para STARWAKE aplicaría esta progresión:

| Paso | Qué hace | Qué hay que vigilar |
|---|---|---|
| Formato binario | Sustituye estructuras textuales por datos compactos. | Versionado y validación del mensaje. |
| Eliminar redundancia | Evita repetir índices o coordenadas deducibles. | Que servidor y cliente compartan la misma interpretación. |
| Cuantización | Reduce precisión a un nivel suficiente. | Error visible y coincidencia entre bordes. |
| Predicción | Envía diferencias respecto a muestras vecinas. | Coste de codificar y reconstruir. |
| Compresión Zstd | Comprime el bloque resultante. | Ahorro real frente al tiempo consumido. |

Un ejemplo propio ilustra el potencial: un chunk de 33 × 33 muestras necesita **2.178 bytes** para alturas de 16 bits. Si añadimos RGB de 8 bits por muestra, serían otros **3.267 bytes**, antes de cabeceras, márgenes y compresión.

Eso no significa que ese sea el formato de PLANEX. Significa que, cuando la proyección es conocida, **enviar tres coordenadas completas por vértice puede ser redundante**.

Para cuantizar una altura dentro de un rango:

$$
q=\operatorname{round}
\left(
\frac{h-h_{\min}}{h_{\max}-h_{\min}}65535
\right)
$$

Debe existir una política coherente de rango y precisión. Si cada chunk cuantiza los bordes de manera distinta, podemos introducir grietas.

Roblox dispone actualmente de `EncodingService:CompressBuffer` con Zstd. Su nivel de compresión cambia el equilibrio entre tamaño y tiempo; lo elegiría mediante mediciones de los datos reales. [EncodingService](https://create.roblox.com/docs/reference/engine/classes/EncodingService#CompressBuffer)

Usaría mensajes fiables para datos completos, revisiones y cambios persistentes. Las posiciones visuales que se reemplazan continuamente podrían usar mensajes no fiables con secuencias y marcas temporales; Roblox distingue precisamente esos usos. [UnreliableRemoteEvent](https://create.roblox.com/docs/reference/engine/classes/UnreliableRemoteEvent)

La cifra de PLANEX de quedar al 41 % del tráfico inicial es un resultado de su prueba, no una promesa para STARWAKE. Además, equivale a una reducción del 59 %.

---

**El Floating Origin debe partir de un sistema de coordenadas lógico, no de mover objetos arbitrariamente.**

PLANEX confirma dos operaciones: recentrar viajes espaciales y colocar el planeta en el origen al aproximarse. Reconoce que no tiene resuelto el mismo procedimiento para recorrer superficies planetarias arbitrariamente grandes.

Para STARWAKE separaría tres niveles:

| Nivel | Representa |
|---|---|
| Coordenadas del universo | Identidad y posición lógica de sistemas y cuerpos. |
| Coordenadas relativas a un cuerpo | Posición alrededor de un planeta, estación o sistema. |
| Coordenadas locales de Roblox | Posiciones pequeñas usadas para dibujar y simular. |

Una representación posible para el universo sería:

`sector entero + desplazamiento local`

No almacenaría todo como un `Vector3` gigantesco para después restarle otro. La resta de componentes lógicos debe hacerse antes de convertir el resultado cercano a las estructuras utilizadas por la escena.

Para una referencia que solo se traslada:

$$
p_{\text{local}}=p_{\text{lógico}}-origen_{\text{lógico}}
$$

Para una referencia con orientación:

$$
p_{\text{local}}=
Q^{-1}(p_{\text{lógico}}-origen_{\text{lógico}})
$$

`Q` representa la orientación de esa referencia.

Al cambiar de origen deben mantenerse coherentes:

- Personaje y cámara.
- Naves y estaciones cercanas.
- Proyectiles.
- Marcadores.
- Efectos con posiciones acumuladas.
- Terreno y vegetación.
- Historiales utilizados por interpolación.

Un recentrado es un cambio de representación, no un desplazamiento real del jugador. No debería disparar daños por velocidad, distancias recorridas falsas ni efectos de teletransporte.

Para comenzar cerca del enfoque de PLANEX mantendría el planeta activo centrado y un radio moderado, validado con pruebas. **Los 20.000 studs de recentrado y los radios inferiores a 30.000 studs son referencias históricas, no valores obligatorios.**

---

**En STARWAKE, las naves y estaciones convierten la sincronización de referencias en una prioridad temprana.**

Dos clientes pueden representar a sus jugadores cerca de `(0,0,0)` y estar en sistemas diferentes. También pueden usar orígenes distintos mientras vuelan uno junto al otro.

Por eso una actualización de movimiento necesita más que una posición:

`EntityId + FrameId + posición relativa + orientación + velocidad + tiempo`

El servidor debe interpretar ese estado dentro de una referencia conocida. El cliente receptor lo transforma a su propia referencia y lo interpola.

Sin embargo, **representar correctamente una nave remota no basta para simular su colisión**.

Para STARWAKE distinguiría:

- Entidades distantes: datos y representación visual.
- Entidades próximas con interacción: simulación coherente en una región física.
- Cambios entre regiones: transferencia controlada de estado.

Mi propuesta inicial sería que los jugadores que combaten o atracan compartan una misma región de simulación física. Los objetos de otras regiones pueden existir lógicamente sin permanecer todos como cuerpos físicos activos en el mismo espacio de Roblox.

El servidor debe validar impactos y movimientos relevantes. Un relevo de posiciones proporcionadas por clientes, sin validación, no constituye una arquitectura suficiente para combate.

Las estaciones y los interiores añaden otra dificultad: un jugador caminando dentro de una nave en movimiento combina dos referencias. Al transferirlo a un planeta o a otra nave hay que preservar posición y velocidad relativas. Si la referencia gira, también interviene su velocidad angular.

PLANEX no publica cómo resuelve todos estos casos. **Este sería trabajo propio de STARWAKE, y conviene abordarlo antes de multiplicar el tamaño del universo.**

---

**El controlador superficial de PLANEX puede reproducirse, pero hay que igualar la superficie matemática con la superficie dibujada.**

La operación básica es:

1. Obtener la dirección desde el centro del planeta.
2. Consultar la altura.
3. Calcular la distancia radial a la superficie.
4. Aplicar movimiento tangencial y gravedad radial.
5. Resolver contacto, salto o caída.
6. Orientar cámara y personaje.

La dirección de gravedad es aproximadamente `−d`, y la vertical planetaria es `d`.

Para caminar, proyectamos el movimiento deseado sobre el plano tangente:

$$
v_{\text{tangente}}=v-(v\cdot d)d
$$

Pero existe una dificultad que suele pasar desapercibida: **una función continua y una malla triangular muestreada no coinciden exactamente entre vértices**.

Si el personaje consulta un heightmap de gran detalle mientras pisa un LOD grueso, puede parecer que flota o que atraviesa el suelo.

Para STARWAKE resolvería esto manteniendo alrededor del jugador una resolución de contacto estable y consultando la misma triangulación o interpolación que representa el suelo cercano. El LOD visual lejano puede variar sin cambiar continuamente el contacto bajo los pies.

También separaría:

- Apoyo del personaje en el suelo.
- Colisión lateral con montañas.
- Contacto con edificios.
- Aterrizaje de naves.
- Interacción con otros cuerpos.

El controlador radial no resuelve por sí solo esas cuatro últimas situaciones.

Para una nave podría utilizarse un conjunto de puntos de contacto y consultas al terreno, pero eso necesita una simulación específica. No copiaría el ejemplo `CollisionFidelity.Box` esperando que produzca una colisión planetaria precisa.

---

**La representación distante debe conservar la misma geografía, aunque tenga mucha menos geometría.**

PLANEX confirma ViewportFrames para mostrar cuerpos lejanos. Su composición exacta de cámara y escala no está publicada.

Para STARWAKE una implementación posible sería:

1. Generar una versión poco detallada del planeta.
2. Derivar su textura de la misma función planetaria.
3. Representarlo en una escena de escala reducida.
4. Transformar su posición relativa y tamaño con el mismo factor.
5. Igualar la orientación y perspectiva con la cámara principal.

Escalar posición y radio por un mismo factor conserva su tamaño angular:

$$
\frac{R'}{D'}=\frac{R}{D}
$$

El cambio a terreno cercano necesita una zona de transición donde se controlen cobertura, transparencia e iluminación.

Hay una limitación práctica: un ViewportFrame no comparte automáticamente todas las condiciones visuales del mundo. Roblox documenta diferencias de iluminación, ausencia de sombras y ausencia de determinados efectos de posprocesado. [ViewportFrame](https://create.roblox.com/docs/reference/engine/classes/ViewportFrame)

Por tanto, para STARWAKE habría que probar expresamente:

- Horizonte.
- Silueta de montañas.
- Dirección de la luz.
- Ocultación por objetos cercanos.
- Transición al entrar o salir de la atmósfera.
- Correspondencia de colores.

El desvanecimiento de PLANEX ayuda a disimular el cambio; no elimina la necesidad de que ambas representaciones concuerden.

---

**Los normal maps son una mejora de iluminación, no un sustituto de las montañas ni un requisito para empezar.**

Conviene distinguir cuatro datos:

| Dato | Qué cambia |
|---|---|
| Altura | Posición real de la superficie. |
| Normal geométrica | Iluminación según la forma de la malla. |
| Normal map | Apariencia de pequeños relieves mediante iluminación. |
| Roughness map | Cómo se distribuyen los reflejos. |

PLANEX confirma normales y colores en su generación, pero los normal maps procedimentales con SurfaceAppearance aparecen como trabajo experimental.

Para STARWAKE implementaría primero normales geométricas correctas y colores coherentes. Después añadiría mapas de material.

Para derivar un normal map de alturas necesitamos calcular variaciones de altura respecto a distancias de superficie. En una esfera no basta con copiar los componentes de la normal radial a RGB: el normal map debe usar la base tangente correspondiente a las UV, con una orientación consistente.

También hay que resolver las costuras de las texturas y los cambios de escala. Un normal map de detalle muy fino puede producir ruido visual a distancia si no se trata adecuadamente.

La documentación actual admite distintos tipos de contenido en `CreateSurfaceAppearanceAsync`, pero eso no confirma que el fallo histórico de PLANEX en ViewportFrame haya quedado resuelto. Lo probaría en una escena aislada antes de conectar toda la generación. [SurfaceAppearance mediante AssetService](https://create.roblox.com/docs/reference/engine/classes/AssetService#CreateSurfaceAppearanceAsync)

Los ejemplos de Enes seguirían siendo referencias externas. Su ruido, resolución y transferencia de píxeles no se incorporarían como si fueran el código de PLANEX.

---

**La galaxia debe funcionar principalmente como datos y como una imagen distante reutilizable.**

La técnica declarada por 4trd evita crear un objeto tridimensional convencional para cada estrella.

Para STARWAKE el catálogo estelar guardaría posiciones, colores, brillo y referencias a sistemas. El renderizador transformaría las estrellas visibles en puntos con un gradiente radial.

Para una estrella `S` y un observador `O`:

$$
d=\frac{S-O}{\lVert S-O\rVert}
$$

Esa dirección permite proyectarla en una representación del cielo.

Una implementación nuestra podría usar seis caras de un cubemap o una representación equivalente. Si almacena el cielo completo, girar la cámara cambia qué parte se observa; no obliga a calcular otra vez las posiciones de todas las estrellas.

La actualización respondería principalmente al cambio significativo de posición:

1. Identificar la región del observador.
2. Reutilizar el cielo mientras sea adecuado.
3. Preparar la siguiente representación al viajar.
4. Sustituirla cuando esté lista.
5. Gestionar la transición para evitar un salto visible.

No copiaría sin comprobar la cifra de «100 millones de studs» porque el mensaje original mezcla longitud y volumen. Para STARWAKE elegiría la distancia de actualización según el desplazamiento angular tolerable:

$$
\Delta\theta \approx
\frac{\text{desplazamiento transversal}}{\text{distancia a la estrella}}
$$

Cuanto más lejos está el fondo, menos cambia al movernos.

El mapa galáctico requiere otro presupuesto: allí la cámara puede recorrer enormes distancias rápidamente. Usaría selección espacial, LOD y representación agregada de estrellas lejanas, en lugar de actualizar todo con el mismo detalle.

También mediría memoria de imágenes. Seis caras RGBA de 512 × 512 ocupan **6 MiB solo en píxeles sin comprimir**; mantener dos conjuntos para una transición duplica esa parte. Además, Roblox documenta restricciones de actualización visible de EditableImages, por lo que no conviene diseñar suponiendo que muchas imágenes cambiarán inmediatamente en un mismo frame. [EditableImage](https://create.roblox.com/docs/reference/engine/classes/EditableImage)

---

**Agua, vegetación y erosión deben consumir los mismos datos planetarios sin depender del LOD visible.**

PLANEX utilizó agua mediante mallas y posteriormente reconoció que faltaba integrarla en los chunks cercanos. Para STARWAKE empezaría con un nivel del mar coherente entre la vista orbital y la superficie, dejando oleaje y efectos avanzados para después.

La vegetación necesita una distribución estable. **No la haría depender de los vértices de la malla visible**, porque al subdividir un chunk cambiaría su cantidad o posición.

Usaría celdas de distribución propias, semillas estables y reglas de altura, pendiente y bioma. Separaría objetos decorativos de recursos interactivos que deben tener identidad y estado del servidor.

Para asentamientos aplicaría una distinción similar:

- Terreno base procedural.
- Modificación controlada del terreno alrededor del asentamiento.
- Posición y orientación persistentes de estructuras.
- Reglas para que los cambios del generador no desplacen la instalación.

La erosión anunciada por 4trd mejora la forma del relieve, pero no conocemos su algoritmo completo. La referencia a un vídeo de erosión hidráulica no demuestra una copia literal.

En STARWAKE calcularía esa modificación en una escala estable y la cachearía. Erosionar cada chunk de LOD por separado puede crear bordes incompatibles y montañas que cambian al acercarnos.

La nieve según pendiente sí tiene una aplicación directa: comparar la normal del terreno con la radial para estimar inclinación, y combinarla con altura y condiciones ambientales. La función exacta de acumulación sería nuestra.

---

**La minería volumétrica debe añadirse sobre una base estable, con datos propios y una estrategia de unión.**

Marching Cubes convierte un campo tridimensional de densidad en triángulos. Su ventaja es representar cavidades y voladizos. Su coste crece con el volumen muestreado, no solo con una superficie.

Para STARWAKE propondría:

1. Mantener el planeta base como heightmap.
2. Crear regiones volumétricas donde exista edición o contenido que lo requiera.
3. Obtener su forma inicial a partir del planeta base.
4. Aplicar operaciones de extracción o colocación.
5. Reconstruir solo las regiones afectadas.
6. Guardar las modificaciones respecto al terreno original.
7. Replicar operaciones o revisiones validadas por el servidor.

**La unión entre la región volumétrica y el heightmap es un problema adicional.** No basta con generar una cueva y dejar dibujada encima la superficie anterior.

También aparecen grietas entre volúmenes con distintas resoluciones. Transvoxel es una técnica publicada para ese problema, pero **no hay evidencia de que PLANEX la use**, y tampoco resuelve automáticamente toda unión entre un heightmap y un volumen. [Descripción original de Transvoxel](https://transvoxel.org/)

La persistencia necesita versionado y límites operativos. La prueba de una herramienta que excava no demuestra que el mundo pueda conservar indefinidamente todas las modificaciones de todos los jugadores.

---

**La organización de STARWAKE debería reflejar estas responsabilidades para que puedan probarse por separado.**

Estos nombres son una propuesta de módulos, no scripts conocidos de PLANEX:

| Componente | Responsabilidad |
|---|---|
| `PlanetDefinition` | Semillas, parámetros y versiones. |
| `PlanetField` | Altura, color, pendiente y consultas del terreno. |
| `CubeSphere` | Transformaciones entre caras y direcciones. |
| `ChunkAddress` | Identidad estable de cada región. |
| `TerrainLOD` | Selección, división y unión del quadtree. |
| `ChunkScheduler` | Prioridades, cancelación y presupuesto de construcción. |
| `ChunkGenerator` | Producción de datos del terreno. |
| `ChunkCodec` | Empaquetado, cuantización y compresión. |
| `ChunkCache` | Reutilización y retirada de datos. |
| `MeshBuilder` | Construcción, sellado y liberación de mallas. |
| `SurfaceController` | Movimiento y contacto del personaje. |
| `CoordinateFrames` | Referencias espaciales y recentrado. |
| `EntityReplication` | Estados relativos de jugadores y naves. |
| `PlanetProxyRenderer` | Planetas distantes y transición. |
| `GalaxyRenderer` | Fondo estelar y selección galáctica. |
| `TerrainEdits` | Modificación y persistencia volumétrica futura. |

La regla de integración sería que **cambiar de origen no regenera el planeta**, cambiar de LOD no cambia su identidad, y cambiar la cámara no modifica el estado real del universo.

---

**El orden de construcción debe demostrar primero coherencia y después aumentar escala.**

| Fase | Implementación | Condición para avanzar |
|---|---|---|
| 1 | Un planeta determinista con Cube Sphere y heightmap. | Las seis caras coinciden y la semilla reproduce la misma superficie. |
| 2 | Chunks, normales y sellado. | Construcción y descarga repetidas sin crecimiento sostenido de recursos. |
| 3 | Quadtree y bordes entre niveles. | Recorrer y sobrevolar el planeta sin agujeros ni cambios continuos de LOD. |
| 4 | Movimiento superficial. | Caminar, saltar y atravesar bordes sin flotar ni hundirse. |
| 5 | Generación servidor→cliente, caché y formato de datos. | Dos clientes reciben una superficie coherente; se conocen tiempos y tráfico. |
| 6 | Coordenadas relativas y una nave. | Recentrar sin saltos de cámara, errores de velocidad ni desplazamientos aparentes. |
| 7 | Dos jugadores, interacción y estación. | Vuelo cercano, contacto y atraque coherentes para ambos clientes y servidor. |
| 8 | Planeta distante y transición orbital. | La geografía coincide desde suelo hasta órbita. |
| 9 | Varios cuerpos y cielo galáctico. | Viajar sin cargar físicamente todos los destinos ni reconstruir el fondo continuamente. |
| 10 | Materiales, vegetación, agua y erosión. | Mejora visual dentro de presupuestos medidos. |
| 11 | Minería y persistencia. | Ediciones coherentes entre clientes, recuperables y compatibles con los bordes del terreno. |

No usaría como objetivo «alcanzar los 220 FPS de PLANEX». Esa cifra depende de equipo, escenario y configuración.

Mediría:

- Tiempo total de frame y picos.
- Tiempo de generar, codificar, transferir y construir cada chunk.
- Chunks pendientes y cancelados.
- Memoria de datos, mallas e imágenes.
- Tráfico por cliente.
- Coste de servidor al separar jugadores por distintos planetas.
- Coherencia de movimiento bajo latencia.
- Recuperación al agotarse un presupuesto.

A 60 FPS existen unos **16,7 ms para el frame completo**. El terreno debe compartirlos con naves, personajes, interfaz, efectos y el resto del juego. El objetivo es que las tareas se distribuyan sin pausas perceptibles, no que un promedio alto oculte bloqueos.

Las pruebas decisivas serían: cruzar esquinas de la Cube Sphere, volar hacia terreno todavía no cargado, dar la vuelta rápidamente, cambiar de origen durante un encuentro, aterrizar junto a otro jugador y repetir largos recorridos observando si la memoria se estabiliza.

**La primera versión concreta que construiría para STARWAKE sería un planeta explorable con una nave, una estación cercana y dos jugadores, conectado mediante coordenadas relativas y transiciones orbitales coherentes.** Ese escenario obliga a resolver el núcleo de la tecnología que PLANEX conserva y, al mismo tiempo, las interacciones que STARWAKE necesita. Una vez estable, ampliar el catálogo de planetas y sistemas aprovecha una base comprobada; añadir minería, materiales avanzados o millones de estrellas deja de competir con problemas fundamentales todavía abiertos.
