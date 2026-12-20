---
actualizado: 2026-12-18
version: "4.55"
tags:
  - starwake
  - doc
  - terreno
---
# Starwake · 05 · Generador de planetas (terreno procedural)

**Fase 10b.4c — puerta geométrica de llegada y preflight de grupo, 18 dic 2026, v4.55.** BodyArrivalGate evalúa con la ficha canónica si la nave está fuera de la esfera nominal del destino, dentro de un margen de aproximación provisto expresamente por el sistema que la llame y si ese cuerpo es el más cercano por distancia a su superficie nominal. Entrega brecha radial, velocidad radial y causa de rechazo; no elige un umbral de jugabilidad ni dispara transición. BodyRouteService.arrival usa posición y velocidad reales del Rig.Root, solo con ruta vigente. BodyHandoffPreflight exige ruta, llegada y manifiesto de la misma revisión, además de cámara, foco, historial para cada entidad, modelos/estados de proyectiles y confirmación de que Flight, tripulación suelta, proyectiles y terreno están preparados. Con SceneRebase.prepare transforma todos los estados juntos al marco de destino o rechaza el grupo completo. BodyRouteService.preflight lo expone solo a código de servidor; el resultado se marca dryRun. No cambia SimulationRegions ni Model:PivotTo, cámara, física, quadtree o autoridad.

**Comprobación limitada en Edit:** BodyArrivalGate, BodyHandoffPreflight y BodyRouteService cargaron desde copias frescas; se rechazó la ausencia de margen y un grupo incompleto. No se hizo Play, cruce real de umbral, lectura de nave en vuelo ni prueba con dos jugadores. **Siguiente:** preparar el terreno/estado del cuerpo destino y definir un punto de sincronización con Flight; el movimiento físico sigue pendiente porque PilotController y FlightCamera no exponen un rebase coordinado y deben permanecer intactos según la preferencia vigente. Las lunas, el cielo galáctico y las pruebas finales siguen después. Miguel guarda/publica.


**Fase 10b.4b — destino en F6 y manifiesto de tripulación, 18 dic 2026, v4.54.** PlanetLab añade controles para recorrer los cuerpos secundarios del catálogo, solicitar la ruta elegida y cancelarla. El panel explica que la ruta solo informa dirección y distancia. Aprovecha los botones Activated existentes de LabUi, sin cambiar las teclas ni el control de vuelo. BodyTransferManifest, en el servidor, captura de forma conjunta el estado del Rig.Root de la nave y de cada jugador sentado en Seat/VehicleSeat, con ids estables, tiempo común, velocidad y pose relativa a la nave; exige piloto sentado y rechaza ocupantes no identificables o estados incompletos. BodyRouteService comprueba el manifiesto antes de aceptar la ruta y puede recapturarlo cuando un futuro coordinador lo necesite; invalida rutas si deja de haber vuelo, cambia el piloto o cambia la revisión. No aplica SimulationRegions.transfer ni mueve piezas.

**Alcance:** el manifiesto cubre jugadores sentados, no tripulantes sueltos, proyectiles, cámara, terreno, ni historiales de interpolación. Esos elementos y los estados privados de Flight deben coordinarse antes de un cambio físico real. **Comprobación limitada en Edit:** PlanetLab, BodyRouteClient, BodyTransferManifest y BodyRouteService cargaron desde copias frescas; el manifiesto rechazó una nave incompleta. Sin Play, piloto real, varios jugadores ni inspección visual del panel. **Siguiente 10b.4c:** completar el contrato de grupo y condiciones de llegada para una transferencia segura, sin ejecutar todavía el salto. PilotController y FlightCamera intactos; Miguel guarda/publica.


**Fase 10b.4a — intención de ruta validada por servidor, 18 dic 2026, v4.53.** BodyRoutePlan deriva del catálogo canónico la dirección, distancia y centro del destino en el marco actual de escena, junto con índice, identidad, revisión y marco del cuerpo. BodyRouteRequest solo acepta un índice: BodyRouteService deriva en el servidor la nave y posición reales desde ShipService, exige piloto y estado Flying, rechaza destinos inválidos y guarda una intención por nave. El índice 1 cancela la ruta. BodyRouteClient.request(index), requestPreview() y cancel() ofrecen una API al futuro panel de navegación; PlanetWorldClient.previewIndex() expone la elección local. La respuesta no autoriza movimiento: no se teletransporta la nave, no se cambia el planeta físico, no se modifica SimulationRegions ni se activa superficie secundaria. Las rutas se invalidan al cambiar piloto o revisión del catálogo y se liberan al salir el jugador.

**Comprobación limitada en Edit:** RemoteFunction presente; BodyRoutePlan, BodyRouteService, PlanetWorldClient y BodyRouteClient cargaron desde copias frescas; el plan rechazó el índice primary como destino nuevo. No se invocó una ruta con piloto real ni se probó multijugador. **Siguiente 10b.4b:** exponer selección y solicitud desde navegación, y preparar el manifiesto de nave/ocupantes para el traspaso coordinado. El movimiento físico y la cámara siguen bloqueados hasta integrar Flight con 7/8; PilotController y FlightCamera intactos. Play, visuales y rendimiento quedan para el cierre acordado. Miguel guarda/publica.


**Fase 10b.3c — cielo lejano durante el vuelo cercano, 18 dic 2026, v4.52.** OrbitalPlanet admite una variante de solo cielo: no construye el globo principal y dibuja los destinos secundarios a tamaño angular dentro de un ViewportFrame transparente, junto con las copias visuales de nave y estructuras registradas. PlanetLab conserva el quadtree cercano en Workspace, exige una nave válida antes de mostrar el visor y cambia entre cielo cercano y visor orbital completo con umbrales de 3,0 y 3,4 radios para evitar reconstrucciones repetidas en el límite. DistantBodyProjection clasifica como desconocida la oclusión si la cámara está dentro de la envolvente conservadora de relieve del planeta principal; tanto los rótulos como los globos de esta capa se ocultan en ese caso y en eclipses parciales para no atravesar suelo de Workspace. DistantBodyMarkers conserva la miniatura hasta que el globo del visor correspondiente esté listo y sea suficientemente visible. Los cuerpos secundarios continúan sin quadtree físico.

**Comprobación limitada en Edit:** los tres módulos modificados cargaron desde copias frescas; la variante de solo cielo se creó y terminó sin construir caras del planeta principal; la proyección devolvió oclusión desconocida dentro de la envolvente. No se hizo Play ni se verificaron visualmente horizonte, primer plano no registrado, profundidad, transición, tiempos de construcción o memoria de los destinos. **Siguiente:** cerrar el traspaso de destino a una región física usando las fases 7/8; después lunas y cielo galáctico, y las pruebas de juego y rendimiento al final de las fases. PilotController y FlightCamera intactos; Miguel guarda/publica.


**Fase 10b.3b — cuerpos lejanos en el visor orbital, 18 dic 2026, v4.51.** OrbitalPlanet reconstruye por turno cada cuerpo secundario con DistantBodyGeometry y lo sitúa, con su escala y posición lógica, en el mismo WorldModel del planeta principal y las copias visuales de nave y estructuras. La cámara orbital escala sus distancias con el mismo factor: conserva el tamaño angular, permite eclipses parciales y deja resolver la profundidad dentro del visor. PlanetLab solo activa estos cuerpos para la ficha canónica durante el vuelo; al cambiar el catálogo o destruir el visor libera los modelos anteriores y cancela resultados tardíos. DistantBodyMarkers conserva las miniaturas para el vuelo cercano o un visor aún no listo; esconde cada miniatura cuando el globo correspondiente aparece con suficiente opacidad. Sigue habiendo un solo quadtree físico, el de primary.

**Comprobación limitada en Edit:** OrbitalPlanet, PlanetLab y DistantBodyMarkers cargaron desde copias frescas; un modelo pequeño conservó pivote y escala con ScaleTo/PivotTo. Una construcción completa de un destino con copia fresca de PlanetWorld se dejó sin concluir porque excedía el tiempo de esta comprobación; la caché de Edit retenía el esquema 1 en el módulo original y Play cargará el esquema 2 actual. No se hizo Play ni se comprobó visualmente profundidad, oclusión, duración de construcción o memoria de cinco destinos. **Siguiente:** completar la presentación de cielo fuera del visor orbital y la transición del planeta cercano; después viaje físico de 7/8, lunas y cielo galáctico. PilotController y FlightCamera intactos; Miguel guarda/publica.


**Fase 10b.3a - proyeccion y visibilidad de cuerpos lejanos, 18 dic 2026, v4.50.** DistantBodyProjection calcula distancia, radio angular y radio aparente en pixeles para cada cuerpo desde la camara de vuelo. Clasifica la superposicion esferica del planeta principal como ninguna, parcial o completa; descarta cuerpos detras de la camara o fuera del area visible. DistantBodyMarkers usa este contrato para colocar y ocultar sus miniaturas. Un rotulo cuyo centro queda parcialmente tapado se oculta por ahora, para que no se dibuje atravesando el planeta principal. La miniatura sigue siendo un simbolo fijo de navegacion; aun no se escala el globo a su tamano aparente ni se compone con nave/estructuras en el mismo render.

**Comprobacion limitada en Edit:** el modulo y DistantBodyMarkers cargaron desde copias frescas; una camara de 1348 x 629 pixeles clasifico sin oclusion, oclusion completa, parcial y un destino detras. Para distancia 1.000 y radio 100 obtuvo radio angular de 0,10017 rad y radio aparente de 45,14 pixeles en esa camara. Sin Play, captura visual ni mediciones. **Siguiente 10b.3b:** representacion a tamano angular con profundidad de primer plano de nave y escena; despues viaje fisico, lunas y cielo galactico. PilotController y FlightCamera intactos; Miguel guarda/publica.


**Fase 10b.2c — mar recortado en miniaturas, 18 dic 2026, v4.49.** DistantBodyGeometry arma, después de cada cara de suelo de 8 celdas, la malla de SeaMesh para esa misma muestra; recorta el borde al triángulo visible y escala vértices, huesos y origen al icono del ViewportFrame. Respeta el tipo de líquido y la opacidad/color por profundidad de la ficha; el agua distante permanece quieta, como la órbita de fase 9. Si un cuerpo no tiene líquido, no crea esa pieza. Ante fallo de mar, destruye la cara incompleta y la miniatura en construcción. Conserva la preparación de un cuerpo y una cara por turno, sin nuevo quadtree físico.

**Comprobación limitada en Edit:** en la primera cara de un planeta de semilla 3 y radio 4.000 con 8 celdas se obtuvieron 128 triángulos de suelo y 207 de mar; el módulo nuevo cargó desde copia fresca. No se completó una miniatura en Play ni se revisó visualmente costa, color o coste de cinco cuerpos. **Siguiente 10b.3:** cuerpos lejanos a tamaño angular real y composición con nave/escena, antes de lunas y cielo galáctico. Las miniaturas siguen siendo símbolos de navegación; el viaje físico de 7/8 queda abierto. PilotController y FlightCamera intactos; Miguel guarda/publica.
**Fase 10b.2b — geografía reducida en marcadores, 18 dic 2026, v4.48.** OrbitalGeometry.face admite la resolución de 8 celdas por cara además de las 32 de la órbita cercana, sin alterar el valor anterior por defecto. DistantBodyGeometry construye por petición las seis caras del mismo ChunkGenerator y MeshBuilder, 768 triángulos de suelo por cuerpo (128 por cara), a escala reducida; devuelve un modelo sin parentar que el dueño puede liberar. DistantBodyMarkers crea un ViewportFrame pequeño en cada rótulo secundario y prepara una miniatura por cuerpo, una cara por cuadro; al cambiar el catálogo destruye rótulos y geometría viejos. Continúa habiendo un solo quadtree físico, el de primary. Las miniaturas son **símbolos de navegación de tamaño fijo**, no cuerpos a escala angular en el cielo; por ahora dibujan suelo y biomas sin el mar, nubes o materiales de superficie.

**Comprobación limitada en Edit:** una cara de 8 celdas de la semilla 3, radio 4.000, produjo 128 triángulos y se horneó como MeshPart; los módulos nuevos cargaron desde copias frescas. No se hizo Play, ni se midieron coste acumulado de cinco miniaturas, aspecto, textura del océano o transiciones. **Siguiente 10b.2c:** completar agua lejana y revisar si las miniaturas deben pasar a cuerpos del cielo con tamaño angular y oclusión de la escena; el viaje/rebase físico de 7/8 continúa abierto. PilotController y FlightCamera intactos; Miguel guarda/publica.
**Fase 10b.2a — marcadores de destinos lejanos, 18 dic 2026, v4.47.** DistantBodyMarkers se inicia desde PlanetsClient y proyecta en la cámara de vuelo los cuerpos secundarios del catálogo como puntos y nombres discretos. Convierte el origen lógico de cada registro al marco de la escena del planeta principal; actualiza los rótulos cuando llega otro WorldSnapshot y los esconde al salir del vuelo o abrir Freecam. Un cálculo de intersección con la esfera principal evita que un destino aparezca atravesando ese planeta. La representación es **navegación provisional**, no un globo que muestre aún su relieve, costa o nubes; solo se crean hasta cinco elementos de interfaz, sin segundo quadtree ni mallas de los cuerpos inactivos.

**Comprobación limitada en Edit:** el módulo nuevo cargó desde una copia fresca y PlanetsClient lo inicializa. No se hizo Play ni se inspeccionó el tamaño, posición y oclusión real de los rótulos. **Siguiente 10b.2b:** geometría lejana de bajo detalle derivada de la misma ficha para que la silueta geográfica de los cuerpos inactivos coincida al aproximarse. La selección de un destino no mueve la nave ni cambia la región física de 7/8. PilotController y FlightCamera intactos; Miguel guarda/publica.
**Fase 10b.1 — destino consultable y revisión por cuerpo, 18 dic 2026, v4.46.** PlanetWorldClient.read(index) resuelve una ficha elegida y la guarda por índice para evitar rehacer las demás; read() sin argumento sigue entregando primary a Flight, F6, contacto y autoridad. catalog() devuelve metadatos ligeros de 2 a 6 cuerpos y selectPreview(index)/preview() manejan un destino informativo local sin cambiar el cuerpo físico ni mover la cámara. Al cambiar WorldSnapshot se vacía la caché de definiciones; si desaparece un índice seleccionado, vuelve al primero. PlanetWorld.reconfigure acepta índice opcional y PlanetWorldService.configureBody revisa solo ese cuerpo desde el servidor, preservando el resto y aumentando la revisión global. configure continúa siendo el alias del principal. La ficha revisada se normaliza como JSON antes de calcular identidad.

**Comprobación limitada en Edit:** un sistema de seis cuerpos permitió revisar el cuarto, conservar la identidad de primary, subir revisión 1→2, recuperar el marco planet/4 y validar el catálogo tras JSON. El módulo cliente modificado cargó desde una copia fresca; la ejecución de selección/vista previa en Play no se probó. **10b sigue abierta:** mostrar cuerpos inactivos a distancia y enlazar el destino elegido con una región física solo cuando el traspaso de fase 7 esté listo. Ningún segundo quadtree ni planeta visual se carga por seleccionar la vista previa. PilotController y FlightCamera intactos; Miguel guarda/publica.
**Fase 10a — catálogo determinista de cuerpos, 18 dic 2026, v4.45.** PlanetWorld publica ahora un catálogo de 2 a 6 planetas por semilla de sistema (esquema 2). Cada registro tiene semilla derivada por índice, preset/radio/ficha/identidad independientes y marco lógico propio. El planeta primary conserva el origen y las APIs actuales para vuelo, F6, contacto y autoridad; los demás registros son **solo datos**, sin construir mallas, vistas orbitales, física ni cielos en la escena. Los orígenes secundarios usan provisionalmente pasos de un sector lógico (65.536 studs) sobre X para separar fichas y preparar navegación; la distribución final del sistema y las pocas lunas se deciden/desarrollan más adelante. Reconfigure revisa el principal sin borrar los otros registros, y frame puede obtener el marco de un índice elegido. La identidad se calcula a partir de la ficha normalizada por JSON, para que los ceros con signo no cambien al replicarse.

**Comprobación aislada en Edit:** 30 semillas produjeron entre 2 y 6 cuerpos; las 30 fichas pasaron por codificación/decodificación JSON y validación completa, y la revisión del principal conservó identidades y cantidad de secundarios. Una luna de la segunda semilla reveló el cero con signo y se corrigió antes de este resultado. No se hizo Play ni prueba de viaje, carga simultánea, tráfico, memoria o persistencia. **Siguiente 10b:** selección de cuerpo activo y representación lejana de los inactivos, sin activar varios quadtree. Las pruebas extensas permanecen al cierre de fases. PilotController y FlightCamera intactos; Miguel guarda/publica.
**Fase 9d.3 — primer plano ampliable del visor, 18 dic 2026, v4.44.** El visor de vuelo ya puede replicar la nave ocupada, otras naves registradas en Flight y modelos de estructuras marcados con la etiqueta StarwakeOrbitalForeground. StationDockLab lleva esa etiqueta. PlanetLab proyecta sus centros y tamaños a la cámara real, omite modelos fuera de la pantalla y sincroniza la pose de hasta ocho modelos en el mismo WorldModel que el globo. Al superar ocho candidatos visibles o fallar una copia, deja el quadtree cercano visible en vez de tapar una nave. Las copias eliminan todas sus etiquetas antes de entrar al visor, para no registrarse de nuevo como naves/estructuras. No altera los modelos físicos originales.

**Comprobación mínima en Edit:** carga fresca de PlanetLab; copia de Eagle-2 y StationDockLab, retirada parcial y total; las copias quedaron sin etiquetas y la estación original conserva la suya. No se hizo Play, inspección visual o medición de coste. La proyección de modelos muy grandes y sus piezas internas móviles, así como el parecido de materiales/luz del ViewportFrame con Workspace, siguen pendientes de la revisión final. No se afirma oclusión completa del juego base. Las fases 7/8 conservan su integración física y multijugador; PilotController y FlightCamera intactos. Miguel guarda/publica.
**Fase 9d.2 — terreno canónico automático en vuelo, 18 dic 2026, v4.43.** PlanetLab inicia un quadtree separado con la definición inmutable de WorldSnapshot cuando el jugador entra en una nave en el juego base. Usa la cámara real como foco, biomas y materiales del servidor, y la misma transición orbital de 9d.1 tras el paso de FlightCamera. El jugador ya no necesita pulsar Servidor y Quadtree en F6 para ver este planeta durante el vuelo. Al salir de la nave, abrir cámara libre, entrar en una vista de laboratorio o iniciar un quadtree manual F6, la representación automática se detiene y entrega sus piezas a la cola de liberación; F6 conserva prioridad sobre sus ajustes locales. Una nueva identidad publicada por el servidor reemplaza el quadtree automático. Esta etapa es **visual**: el planeta y el recentrado físico de 7/8, la caminata sin F6 y el atraque todavía no se activan automáticamente.

**Comprobación limitada en Edit:** PlanetLab cargó desde una copia fresca después del cambio. No se hizo Play, entrada/salida real de la nave ni medición de rendimiento por el acuerdo de aplazar esas pruebas hasta cerrar las fases. **9d sigue abierta** para cubrir otras naves, estructuras y piezas móviles del primer plano en el visor y comprobar la oclusión/continuidad real. PilotController y FlightCamera intactos; Miguel guarda/publica.
**Fase 9d.1 — cámara de vuelo y primer plano orbital, 18 dic 2026, v4.42.** Cuando F6 tiene activo el quadtree del planeta del servidor y el jugador pilota o viaja en una nave, el relevo orbital sigue la cámara activa después del paso de FlightCamera, sin tomar el control de esa cámara ni modificar los módulos de vuelo. La vista F6 local conserva su conducta anterior. En vuelo se exige una nave ocupada: OrbitalPlanet copia solo sus piezas visuales y las de StationDockLab al mismo WorldModel reducido que el planeta y sincroniza la pose de ambos modelos. Así el visor resuelve la profundidad de esa nave y estación frente al globo; si no puede construir la copia de la nave, mantiene visible el terreno cercano y no suspende el quadtree. Los scripts, juntas y actuadores de las copias se eliminan antes de parentarlas; no son entidades físicas.

**Comprobación limitada en Edit:** PlanetLab carga desde una copia fresca; OrbitalPlanet copió la Eagle-2 (233 descendientes visuales) y StationDockLab (10), ambas a escala 0,075 para radio 4.000, y las retiró al salir del modo de vuelo. No se hizo Play ni se evaluó la oclusión visual, la cabina, los cambios internos de geometría de la nave o el coste del visor. **9d sigue abierta:** todavía se entra por F6 → Servidor → Quadtree, no hay activación automática del planeta del servidor en el juego base, y otras naves/estructuras no se reflejan en el visor. Falta generalizar el primer plano de la escena y probarlo en vuelo/multijugador al cierre de fases. PilotController y FlightCamera intactos; Miguel guarda/publica.
**Fase 9c · costa y color del planeta orbital, 18 dic 2026, v4.41.** La malla orbital pasa de 16 a 32 celdas por cara (12.288 triángulos de suelo para las seis caras, antes 3.072); sigue siendo la misma función de altura y color de la superficie cercana, con un presupuesto visual provisional cuatro veces mayor. `SeaMesh.build` acepta una opción exclusiva del visor orbital para fijar los vértices recortados de costa sobre el borde del triángulo de terreno que realmente se dibuja, en lugar de la esfera ideal. El mar cercano no activa esa opción y conserva su geometría y animación previas. `OrbitalPlanet` sigue usando el mismo cálculo de color y opacidad por profundidad, pero el agua orbital permanece sin olas; el visor toma la dirección solar y la luz ambiental exterior de `Lighting` sin cambiar ese sistema. También recibe el modo de color F6 aplicado al terreno cercano (biomas, altura, trozos, niveles, temperatura o humedad) y se reconstruye cuando se aplica un modo distinto.

**Comprobación limitada en edición:** en una cara con costa de la semilla 3, radio 4.000, se obtuvieron 1.894 triángulos de mar; un vértice de orilla quedó a 0,00055 studs del borde de terreno calculado (precisión de `Vector3`). Cargaron los módulos modificados. No se hizo Play ni se aprobó apariencia, iluminación, coste de 32 celdas, costuras de las seis caras o fundido con agua cercana. La fase 9 sigue abierta para la integración orbital con vuelo y escena (9d) y para las pruebas finales acordadas. `PilotController` y `FlightCamera` intactos; Miguel guarda/publica.

**Fase 9b.2 · suspensión del quadtree lejano, 18 dic 2026, v4.40.** Solo cuando `OrbitalPlanet` termina las seis caras y la cámara F6 está a cinco radios o más, `TerrainLOD.setOrbitalDormant(true)` cancela solicitudes, detiene su selección periódica y libera las piezas de suelo y capas en grupos de hasta 24 por cuadro mediante la cola habitual. El mar cercano se libera con sus piezas fuente. Conserva los nodos lógicos y la ficha para despertar sin reconstruir el objeto quadtree entero. Las respuestas tardías de construcción se sueltan si llegó la suspensión. Al acercarse, se anula la liberación pendiente, se reinicia la selección desde la posición actual y la vista orbital permanece opaca hasta que el terreno y el agua cercanos estén preparados; entonces empieza el desvanecimiento de 9b. Si falla la vista orbital, el terreno cercano continúa.

**Comprobación y límites:** carga de `TerrainLOD` y recorrido aislado de entrar/salir del estado dormido en edición; no se generó un planeta completo ni se hizo Play. La cámara a menos de 1,5 radios conserva la prioridad de la vista cercana para evitar que el visor orbital quede dentro de la esfera, aunque puede mostrar carga si el regreso no terminó. Quedan revisar coste real de liberar/reconstruir, ausencia de huecos, memoria, mar/costa y oclusión visual en Play. La vista orbital sigue limitada al laboratorio F6; la integración con vuelo/escena y las fases 7/8 permanecen abiertas. `PilotController` y `FlightCamera` intactos; Miguel guarda/publica.

**Fase 9b · relevo visual y mar orbital inicial, 17 dic 2026, v4.39.** `OrbitalPlanet` construye además el mar lejano con `SeaMesh`: recorta los triángulos en la misma costa del terreno, conserva sus colores/opacidad calculados a escala real y escala malla y poses de huesos al radio de presentación. El mar orbital queda estático; sus olas y la iluminación del `ViewportFrame` requieren revisión visual. `TerrainLOD.setOrbitalOpacity` desvanece suelo y capas; `SeaRenderer` copia esa opacidad a las piezas de agua cercanas. Al alejarse a cinco radios, la representación cercana se oculta por completo y el mar cercano puede liberar sus mallas. Al regresar, `PlanetLab` mantiene el planeta orbital visible hasta que los trozos cercanos y su mar estén preparados; entonces cruza entre ambas imágenes. Si falla la preparación orbital, el quadtree permanece visible.

**Alcance y pendientes:** el quadtree todavía sigue seleccionando y conservando trozos mientras está oculto: no se ha descargado ni suspendido su cálculo. Tampoco está integrada la vista orbital en el vuelo normal, ni resuelta la oclusión con naves/estaciones. Si se llega a menos de 1,5 radios sin que el terreno cercano esté listo, la vista cercana toma prioridad para no dejar la cámara dentro de la esfera del visor; puede haber carga visible en ese caso. La transición y costa aún no se han visto en Play por la decisión de aplazar pruebas extensas. Comprobación mínima en edición: cargaron los módulos; una cara húmeda (semilla 3, radio 4.000) produjo 457 vértices, 604 triángulos y 81 huesos de mar; escalar un vértice y una pose dio error de posición 0. No hay medición visual ni de rendimiento. Siguiente 9b.2: suspender/soltar los trozos lejanos cuando el sustituto esté listo y reconstruir antes de mostrar el cercano; después 9c ajustar mar y costa, 9d integrar cámara/escena. `PilotController` y `FlightCamera` intactos. Miguel guarda/publica.

**Fase 9a · malla orbital preliminar, 17 dic 2026, v4.38.** `OrbitalGeometry` vuelve a muestrear las seis caras del mismo `ChunkGenerator` con 16 celdas por cara (3.072 triángulos), conservando semilla, relieve, biomas, normales y colores. Escala la geometría de forma uniforme a un radio visual de 300 studs. `OrbitalPlanet` construye seis piezas visuales en un `ViewportFrame` transparente, una por vez, y copia orientación y campo de visión de la cámara con la misma escala para la distancia al centro. `PlanetLab` lo solicita solo al alejar la vista orbital F6 más de 3,2 radios; aumenta su opacidad hasta 5 radios y lo libera al salir del quadtree o de esa vista. No altera `PilotController` ni `FlightCamera`.

**Estado:** fundamento conectado en Studio, con comprobación aislada de una cara: 512 triángulos, escala 0,075 para radio 4.000 y error de posición 0 en el vértice medido. Los 300 studs y los umbrales 3,2/5 radios son provisionales para el prototipo, no decisiones finales de aspecto o rendimiento. Todavía no hay relevo de carga de trozos cercanos, agua orbital, oclusión compartida con naves/estaciones ni prueba visual en Play. La fase 9 sigue abierta: 9b relevo de representación sin duplicar dibujo; 9c mar y transición de costa; 9d integración de cámara/escena y comparación geográfica desde suelo a órbita. Las fases 7 y 8 conservan sus integraciones físicas y multijugador pendientes. Miguel pidió aplazar pruebas extensas hasta el cierre de fases; guarda y publica el place él mismo.

**Fase 8d · estación de prueba accesible, 17 dic 2026, v4.37.** `Workspace.StationDockLab` ahora tiene un marco lateral visible, industrial y anclado: mamparo posterior, dos pilones, vigas y cuatro guías cian. El puerto mira hacia +Z; el piloto se aproxima desde ese lado con la nave apuntando hacia −Z. El marco deja una abertura nominal de 72 studs de ancho frente a los ~47,46 studs de ancho de `Eagle-2`; su centro sigue en `(0, −700, 0)`, por encima del punto superior de referencia del planeta. El ancla invisible del puerto conserva colisión apagada, y `DockPort.Enabled=true` activa su registro. La geometría es **provisional para desarrollo**, no una estación artística definitiva ni una decisión de escala para otras naves.

F6 añade «Solicitar reserva de atraque»: llama a `PlanetDockClient.request("lab/primary/01")` y muestra aceptación o causa de rechazo. Los límites del puerto siguen siendo valores de laboratorio (12 studs, 2 studs/s, 0,2 rad/s, alineaciones 0,95 y reserva 8 s). Una reserva no detiene ni ancla la nave; el texto lo indica. No se hizo prueba de vuelo/Play ni con dos jugadores, por decisión de Miguel de aplazar esas verificaciones hasta el cierre. Falta punto de acople diseñado para cada nave, atraque físico, ocupantes/estación y revisión de estética y escala. Fases 7/8 abiertas; `PilotController` y `FlightCamera` intactos. Miguel guarda/publica.

**Fase 8c · solicitud de atraque validada, 17 dic 2026, v4.36.** `ReplicatedStorage.Starwake.Planets.DockRequest` es un `RemoteFunction`; `PlanetDockClient.request(portId)` queda disponible para una futura interfaz, sin activación automática. `DockRequestServer` acepta únicamente el id de puerto, limita la frecuencia a una solicitud cada 0,35 s por jugador, busca en `ShipService` una nave que ese jugador pilote y deriva en el servidor el punto de acople. Usa un `Attachment` `DockingPoint` del modelo si existe; de lo contrario usa provisionalmente el centro de `Rig.Root`. La región física actual del place es `scene` para las naves registradas; el marcador `StationDockLab.DockPort` usa esa misma región pero permanece **desactivado**. `DockingAuthority` comprueba piloto, región, geometría y exclusividad, y responde aceptación o motivo de rechazo. El cliente no suministra posición, velocidad, región, límites ni nave. No se entrega el token interno de reserva al cliente.

Esta ruta solo **reserva** un puerto: no cambia el estado de Flight, ancla, suelda, mueve nave/tripulación ni habilita una estación visual. La región `scene` es la única región física efectiva del place actual; los cambios entre regiones lógicas de fases 7/8 aún no mueven instancias. Se comprobó en edición la presencia del remoto y de los scripts; no se ejecutó una solicitud con piloto real en Play por la decisión de Miguel de aplazar esas pruebas. Para una maniobra real faltan un punto `DockingPoint` diseñado para cada nave, un puerto de estación activado, condiciones finales de maniobra, interfaz y transferencia física coordinada. `PilotController` y `FlightCamera` intactos; Miguel guarda/publica.

**Fase 8b · puerto técnico y registro automático, 17 dic 2026, v4.35.** `DockPortRegistry` observa `Attachment` con la etiqueta `StarwakeDockPort` y registra o retira cada puerto mediante `DockingAuthority` según `Enabled`, `DockId`, `RegionId`, límites, vigencia y jerarquía; `DockPortServer` inicia el registro en el servidor. Si el puerto desaparece o cambia de lugar en la jerarquía, se actualiza. En `Workspace.StationDockLab` hay una ancla técnica a `(0, −700, 0)` con `DockPort` etiquetado, invisible, sin colisión y **`Enabled=false`**: no afecta al vuelo ni representa el diseño visual de una estación. Sus números (12 studs de distancia, 2 de velocidad, 0,2 de giro, alineaciones 0,95 y reserva 8 s) son valores de demostración desactivados, no decisiones finales de jugabilidad. Un futuro modelo de estación puede llevar varios puertos con los mismos atributos y activar cada uno cuando corresponda.

Comprobación mínima en edición: se leyó la etiqueta, el id `lab/primary/01`, su estado desactivado y la carga del módulo registrador; no se ejecutó Play ni reserva con nave real. Falta diseñar y situar una estación, asignar regiones de naves en tiempo de juego, exponer una solicitud validada y realizar el atraque físico. Fases 7 y 8 aún abiertas; pruebas extensas aplazadas. Flight sigue intacto. Miguel guarda/publica.

**Fase 8a · contacto y reserva de atraque, 17 dic 2026, v4.34.** `ReplicatedStorage.Starwake.Planets.DockingContact` evalúa dos puertos orientados: distancia, velocidad relativa en el punto de contacto (incluida la contribución del giro de nave/estación), giro relativo, oposición de ejes de aproximación y alineación vertical. Los límites de distancia/velocidad/ángulo deben ser provistos expresamente por el sistema de una estación; todavía no se fijan valores de jugabilidad. `ServerScriptService.Starwake.Planets.DockingAuthority` registra puertos mediante `Attachment` y región, asigna por código de servidor la región de cada nave registrada en `ShipService`, comprueba que el solicitante sea su piloto y reserva el puerto de forma exclusiva por un intervalo configurado. Rechaza naves no registradas, regiones distintas, puerto ocupado o contacto fuera de límites. La reserva no ancla, suelda ni teletransporta la nave; el atraque físico necesita integrarse con Flight y la simulación compartida.

No existe todavía una estación o puerto de atraque en `Workspace`, ni un RemoteEvent/acción para pedir atraque. Comprobación mínima en edición de contacto: puertos a 3 studs y enfrentados pasaron con límites de ejemplo; velocidad relativa 8 frente a un máximo de ejemplo 2 fue rechazada. Se comprobó que el módulo servidor carga sus funciones; no se simuló un piloto ni una reserva real. **La fase 8 permanece abierta** para modelo de estación, dos jugadores, región física efectiva, atraque y pruebas finales. La fase 7 también espera recentrado físico; `PilotController` y `FlightCamera` permanecen intactos, conforme a la indicación de Miguel de revertir cualquier cambio temporal. Pruebas extensas aplazadas hasta el cierre. Miguel guarda/publica.

**Fase 7e · regiones físicas lógicas, 17 dic 2026, v4.33.** `ReplicatedStorage.Starwake.Planets.SimulationRegions` agrupa entidades cercanas que interactúan bajo un mismo marco. `join`/`update` registran estados con id, posición, orientación, velocidad y tiempo. `transfer(source, destination, ids)` prepara todos los miembros antes de cambiar cualquiera de las dos regiones y conserva sus estados al transformarlos de marco; si falta un miembro o ya existe en destino, no mueve ninguno. `rebase(region, newFrame)` transforma el grupo entero, nunca solo la nave piloto, antes de sustituir el origen. Revisiones de región avanzan por cambio. El módulo no mueve instancias ni aplica física: el responsable de la escena deberá coordinar en el mismo paso nave, tripulación, cámara, terreno, proyectiles e historiales. Esto prepara la fase 8 de interacción entre jugadores.

Comprobación mínima en edición: una transferencia inválida de nave y miembro inexistente dejó ambas regiones intactas. Nave y piloto transferidos juntos de un marco cuyo origen era 0 a uno a 1.000, y recentrados después a 1.005, quedaron a X=0 y X=1 con velocidad X=12; un tercer miembro quedó en la región anterior. **No se modificaron `PilotController` ni `FlightCamera`**; por tanto no hay cambios en ellos que revertir. Se mantiene la preferencia de Miguel: si se usan cambios temporales en esos scripts, se restauran al terminar. La fase 7 sigue abierta para aplicar el cambio a la escena física y a la cámara; Play y pruebas extensas siguen aplazadas. Miguel guarda/publica.

**Fase 7d · escena y nave registrada, 17 dic 2026, v4.32.** `PlanetWorld.sceneFrame(snapshot)` expresa el origen de Roblox dentro del universo lógico: el centro del planeta está a `-(radio + 1.000)` en Y local, pero su origen lógico es el centro del cuerpo. El marco de escena agrega ese desplazamiento; la comprobación mínima con radio 4.000 convirtió el origen de Roblox en +5.000 dentro del marco planetario sin cambiar la velocidad. `EntityFrameStream` reconoce además el marco `scene`.

`ServerScriptService.Starwake.Planets.ShipFrameSource` lee, sin modificarlo, el registro real de `ShipService`: id, posición y orientación del `Rig.Root`, velocidad física y tiempo de servidor. `sample(ship)` convierte ese estado desde `scene` al marco canónico `primary` y prepara un paquete validado por `EntityFrameStream`. No ejecuta bucles, no crea remotos, no mueve la nave y no altera Flight. Esta fuente ya tiene un contrato para un productor de red futuro; **aún no se probó con una nave registrada en Play** ni se aplicó recentrado físico. El cierre de 7 requiere coordinar `PilotController`, `FlightCamera`, nave, terreno, proyectiles y tripulación; Miguel decide si se permite tocar Flight, pues el traspaso vigente protege los sistemas de otros chats. Las pruebas extensas siguen aplazadas; Miguel guarda/publica.

**Fase 7c · contrato de estados entre marcos, 17 dic 2026, v4.31.** `ReplicatedStorage.Starwake.Planets.EntityFrameStream` define el paquete de una entidad: esquema, revisión e identidad de ficha, `entityId`, `frameId`, posición relativa, orientación, velocidad y tiempo. El receptor valida formato, marco conocido y ficha vigente, convierte las muestras a su propio marco con `CoordinateFrames` y conserva las dos últimas para interpolar. Descarta tiempos repetidos o anteriores. `setViewer` transforma ambas muestras al cambiar de origen, de modo que una interpolación en curso no salte; `setSnapshot` limpia los historiales si cambia revisión o identidad. El módulo no concede autoridad de movimiento, no transporta paquetes ni resuelve colisión física; el servidor debe ser quien publique los estados válidos cuando se conecte la nave.

Comprobación mínima en edición con un planeta canónico y una nave: dos muestras dieron posición interpolada X=105 en el marco del espectador; tras cambiar ese marco 100 studs, X=5, sin cambiar su posición lógica; un paquete duplicado fue rechazado. No se creó un RemoteEvent ni se modificó Flight. **La fase 7 sigue abierta:** faltan la aplicación coordinada del recentrado a la física/cámara/terreno y el productor de estados de una nave; la colisión y atraque entre dos jugadores pertenecen a la fase 8. Play, visuales y mediciones siguen aplazadas por Miguel hasta el cierre. Miguel guarda/publica.

**Fase 7b · preparación de recentrado de escena, 17 dic 2026, v4.30.** `ReplicatedStorage.Starwake.Planets.SceneRebase` construye una transacción de cambio de origen sin mover instancias: `at(frame, localAnchor)` fija el nuevo origen lógico en un punto cercano, y `prepare(from, to, scene)` transforma juntos estados de entidades, cámara, foco e historiales de interpolación. Exige estados con su `frameId` y rechaza escenas incompletas antes de entregar un resultado. En una comprobación mínima en edición, un recentrado de 20.000 studs llevó la nave de X=20.005 a X=5; al invertirlo regresaron exactamente cámara, nave, velocidad e historial. No se escogió 20.000 como umbral del juego: fue solo el desplazamiento de esa muestra.

**Integración física pendiente de 7b:** `PilotController` lee `Root.CFrame` y velocidades físicas en su paso de vuelo; `FlightCamera` conserva `StartCFrame`, velocidades filtradas y estado suavizado, y escribe la cámara después de la prioridad Camera. La transacción aún no se aplica a `Model:PivotTo`, cámara activa, proyectiles, terreno, tripulación ni a esos estados privados de Flight. Desplazar solo las piezas provocaría saltos falsos; la aplicación necesita un punto coordinado con el sistema de vuelo y la región física compartida por jugadores cercanos. No se tocó Flight ni se activó recentrado automático. Play, visuales, multijugador y rendimiento permanecen para el cierre acordado. Miguel guarda/publica.

**Fase 7a · marcos de coordenadas, 17 dic 2026, v4.29.** Nuevo módulo compartido `ReplicatedStorage.Starwake.Planets.CoordinateFrames`: posición lógica con sector entero y desplazamiento normalizado, marco con id/origen/orientación/velocidades lineal y angular, y estado de entidad con `entityId`, `frameId`, posición, orientación, velocidad y tiempo. `position`, `add` y `difference` hacen la resta lógica antes de crear un `Vector3` próximo; `toLocal`/`toLogical` convierten entre universo y marco. `transform` cambia el estado de una nave o personaje de un marco a otro conservando posición, orientación y velocidad, incluido el movimiento angular del marco. El sector interno mide 65.536 studs como partición numérica provisional; no fija la distancia de recentrado ni el tamaño final del universo. Una conversión local rechaza posiciones separadas más de 10 millones de studs.

`PlanetWorld` incluye en la ficha canónica el origen lógico del planeta principal (`0,0,0` por ahora), lo valida y expone `frame(snapshot)`. `PlanetSurfaceAuthority.sample` entrega también `frameId` y `logicalPosition` desde el centro local del planeta. Comprobación mínima en edición: ficha reconstruida tras JSON (4.890 bytes con semilla fija de Studio), sector normalizado al cruzar su borde, e ida/vuelta de un estado de nave entre dos marcos con errores cero de posición, orientación y velocidad. **Aún no hay recentrado físico de cámara, nave, terreno, proyectiles ni historiales; no se modificó Flight.** La integración 7b coordinará esos objetos y una nave. Play, visuales, multijugador y rendimiento siguen aplazados por Miguel hasta el cierre de las fases. Miguel guarda/publica.

**Fase 6b · consulta y puerta de autoridad superficial, 17 dic 2026, v4.28.** `ServerScriptService.Starwake.Planets.PlanetSurfaceAuthority` consulta en el servidor la definición canónica vigente y la misma función continua de altura de `PlanetField`. `sample(planetId, worldPosition)` devuelve punto de suelo, radio, altitud, revisión e identidad; rechaza planetas o vectores inválidos. `authorize(player, planetId, revision, identity, target, maxRange, maxGroundDistance)` compara la ficha vigente con la declarada, lee la posición real del `HumanoidRootPart` en el servidor, comprueba distancia de interacción y cercanía radial al suelo. Devuelve una muestra validada para que minería, colocación y otras acciones futuras apliquen después sus reglas de propiedad, permisos y tiempos. Los límites pertenecen al sistema que llame; todavía no se eligieron distancias de jugabilidad ni se conectó un RemoteEvent o una acción real. Esto tampoco sustituye la futura autoridad de movimiento y combate.

Comprobación mínima en edición: una muestra del punto de suelo regresó altitud ~−0,000016 studs por precisión numérica y un id distinto fue rechazado; se restauró `WorldSnapshot` al terminar. Play, avatar real, dos clientes, cambios de revisión y mediciones siguen aplazados por decisión de Miguel hasta el cierre del desarrollo de las fases. El siguiente trabajo de sistemas es el contrato de coordenadas y marcos de referencia de fase 7; la fase 6 conserva pendientes de integración y validación.

**Fase 6a · ficha canónica por servidor, 16 dic 2026, v4.27.** El servidor inicia `PlanetWorldService` y publica una ficha JSON en `ReplicatedStorage.Starwake.Planets.WorldSnapshot` (`StringValue`), disponible también para quien entra tarde. `PlanetWorld` comparte entre servidor y cliente el esquema 1, revisión, semilla de sistema, semilla derivada del planeta principal, nombre, radio, preset, rasgos de atmósfera/flora, parámetros completos de relieve/clima/biomas/materiales/mar y semillas separadas de vegetación/objetos. La ficha incluye versión del generador e identidad; `PlanetWorldClient` la reconstruye con `PlanetDefinition` y rechaza una versión o identidad incoherente. No se transmiten triángulos ni mallas. El `JobId` da la semilla de cada servidor público; en Studio se usa una semilla fija. Esta ficha todavía no persiste entre servidores ni reinicios.

F6 tiene **«Cargar planeta del servidor»**: activa explícitamente el quadtree local construido con esa ficha y permite volver al planeta local. La ficha editable de F6 permanece local y no puede aplicar cambios al planeta canónico; generar o iniciar pruebas locales devuelve el modo local. `PlanetWorldService.configure` permite a futuros sistemas del servidor publicar nuevos parámetros como revisión creciente; un cliente que tenga activo el planeta canónico cambia su quadtree al recibir una identidad nueva. Solo existe un planeta canónico por servidor en esta entrega. En modo edición se verificó codificación y reconstrucción de la identidad (4.840 bytes en la semilla fija de Studio) y revisión 1→2; **no se hizo prueba de Play ni de dos jugadores**. Miguel decidió trasladar las pruebas visuales, de rendimiento y de los elementos de las próximas fases al cierre de desarrollo, conservando las comprobaciones mínimas de consistencia al escribir código. Para cerrar fase 6 faltan ejecución real en dos clientes, sincronía al entrar tarde/cambiar revisión, tiempos y tráfico, y definir autoridad de interacción; la persistencia y varios cuerpos se coordinan con fase 10. También siguen abiertas las revisiones de las fases 4 y 5 ya registradas. Miguel guarda/publica el place.

**Fase 5f · seguimiento de olas visibles, 16 dic 2026, v4.26.** `SeaRenderer.surfaceOffset` consulta por clave del chunk de contacto un trozo de mar visible y animado y reconstruye la altura radial combinando las cuatro muestras de huesos que usa `SeaMesh`, con la misma función `Sea.wave`, tiempo de servidor, pesos y atenuación por distancia. Si ese trozo no está listo o no se anima, devuelve el nivel medio. `PlanetWalkMotor` suaviza la altura recibida al cambiar de LOD o al aparecer/desaparecer un trozo (factor exponencial de 6/s), y `PlanetSwim` la usa para flotación, entrada al agua y límite superior. Las olas no cambian el suelo ni alteran los otros tipos de líquido.

Prueba en Play con semilla 3/radio 4.000: el punto de descenso +Y se encuentra exactamente en una unión de trozos, cuyos huesos de borde están inmóviles; allí la altura de ola fue 0, coherente con la malla. Tras nadar hacia el interior de un trozo visible y animado, se leyó desplazamiento radial instantáneo de ~0,0216 studs y el nadador usó ~0,0192 studs tras suavizado; continuó nadando sin perder contacto. Al salir, desplazamiento y atributo `PlanetSwimming` volvieron a cero; Play detenido. La inspección temporal de huesos se retiró. Falta revisar visualmente la costa y una ola de mayor amplitud, así como colisión exacta contra vértices recortados y faldones; el suavizado admite una diferencia momentánea con la malla. Miguel guarda/publica.

**Fase 5e · nado inicial integrado, 16 dic 2026, v4.25.** El módulo compartido `PlanetSwim` determina si el avatar está en **agua** (tipo 1, mar habilitado), con el radio base del planeta como nivel medio y el mismo contacto radial del fondo. `PlanetWalkMotor` alterna entre caminata y nado durante el recorrido optativo de F6, compensa la gravedad vertical mientras nada, evita atravesar el fondo y espera inmóvil si falta contacto del siguiente trozo. WASD mueve horizontalmente; Espacio asciende y Ctrl desciende mediante la acción `Dive` añadida al contexto `StarwakePlanetWalk`. El atributo local `PlanetSwimming` comunica el modo y se apaga al salir. Cerca de una costa donde el fondo supera el nivel de flotación, el paso devuelve el control a caminar. Velocidad de nado de 7 studs/s, aceleración de 20 studs/s² y ascenso/descenso de 3,5 studs/s son valores provisionales.

Prueba pura: agua permite nado y lava no; desde radio 980 se descendió a 979,88 o ascendió a 980,12 en 1/30 s, con movimiento horizontal; al cruzar a costa con fondo radial 1.002 el avatar quedó a radio 1.005 y salió del modo nado; sin dato de suelo esperó sin moverse. Prueba integrada en Play con semilla 3, radio 4.000 y fondo a ~3.976 bajo el punto +Y: flotación del root a radio 4.000,15, descenso con Ctrl hasta ~3.979,15 (pies sobre fondo), subida con Espacio hasta el límite 4.000,65, movimiento horizontal activo y salida del recorrido con contexto y atributo apagados y avatar restaurado. Play detenido. **Pendientes:** prueba visual de costa real, animación y cámara bajo el agua; olas de `SeaRenderer` son decorativas para el nadador y este usa el nivel medio, por lo que puede verse una diferencia de hasta la altura local de la ola. Lava, tóxico y exótico aún no tienen reglas de daño ni flotación. No validado en servidor publicado ni con dos jugadores. Miguel guarda/publica el place.

**Fase 5d.2 · deslizamiento provisional, 16 dic 2026, v4.24.** `PlanetKinematics.step` acepta un umbral opcional de pendiente y, cuando la normal del triángulo lo supera, acelera al avatar cuesta abajo; la entrada conserva una parte de dirección lateral y no puede impulsarlo cuesta arriba en esa superficie. `PlanetWalkSession` activa provisionalmente un límite de 50°, velocidad objetivo de deslizamiento de 20 studs/s, aceleración 25 studs/s² y dirección lateral al 35 %. Son parámetros del prototipo, todavía pendientes de la preferencia y la revisión de Miguel. En laderas fuertes, la tolerancia de apoyo considera la bajada esperada durante el cuadro y queda acotada a 2 studs; los cambios de chunk mantienen su margen de transición.

Comprobación aislada en Play: con normal de 60° y entrada nula se inició velocidad cuesta abajo de 0,83 studs/s en 1/30 s; con 30° no hubo movimiento espontáneo. El recorrido normal F6 siguió apoyado tras pasar de nivel 2 a 4, despeje final ~3,15 studs; se detuvo caminata y Play. **No se ha comprobado todavía la sensación ni el comportamiento sobre una ladera real muy empinada.** La fase 5d sigue abierta para esa revisión y el contrato de apoyo en estructuras, que deberá coordinarse con los objetos de fase 13; ningún objeto del place está etiquetado como superficie planetaria caminable. Después queda nado/líquidos en fase 5. Miguel guarda/publica.

**Fase 5d.1 · adherencia en transición, 16 dic 2026, v4.23.** `PlanetKinematics.step` conserva el apoyo al cambiar el chunk de contacto con una tolerancia vertical acotada de 1,5 studs para ese paso; sobre un mismo chunk sigue usando el margen ordinario de 0,4 studs. El motor recuerda la clave del contacto anterior, de modo que también tolera el reemplazo de un trozo por otro nivel de detalle bajo los pies. Un salto abandona el apoyo normalmente. En una prueba pura con un escalón descendente de 1,1 studs entre dos chunks, el personaje siguió apoyado a ~3 studs y el salto posterior salió con velocidad radial positiva (~36 studs/s).

Prueba integrada corta en Play con avatar sobre radio 4.000: 480 cuadros de caminata, cinco cambios de clave de contacto, cero cuadros sin apoyo y cero esperas de datos; despeje muestreado de 3,07 a 3,23 studs. Se salió de la caminata con el contexto y atributo apagados y se detuvo Play. Esto **no cierra toda 5d**: faltan observar y definir movimiento en pendientes muy inclinadas, escalones mayores y contacto con estructuras (coordinado con fase 13); tampoco valida otros radios, servidores ni rendimiento sostenido. La tolerancia es provisional y local a las transiciones, no un parámetro de la ficha. Después sigue el nado y los líquidos de fase 5. Miguel guarda/publica el place.

**Fase 5c integrada en Studio · 16 dic 2026, v4.22.** El panel F6 tiene «Caminar planeta»: prepara el suelo visible del punto de descenso, coloca allí al avatar y activa `PlanetWalkSession` con `PlanetWalkMotor` y `PlanetWalkCamera`. Movimiento WASD, salto Espacio y mirada con mouse se leen del contexto optativo `ReplicatedStorage.Inputs.StarwakePlanetWalk` (apagado fuera de la caminata). La cámara de hombro cede por el atributo `PlanetWalkActive` y lo recupera al salir; el botón permite cancelar la preparación o volver a la posición anterior. El recorrido se detiene también al parar o rehacer el quadtree o activar vuelo/cámara libre. Se modificó `ShoulderCameraController` solo para reconocer esa cesión y ocultar su mira mientras dure.

La primera prueba integrada reveló una caída bajo el suelo al avanzar: se seguía aplicando gravedad radial física mientras el estado calculado estaba apoyado y una corrección de más de 1 stud se descartaba. `PlanetWalkMotor` ahora compensa completamente la gravedad física cuando hay apoyo, acepta la posición confirmada por el contacto y espera inmóvil si falta el dato del siguiente trozo. Tras la corrección, en Play el avatar avanzó por varios chunks sin hundirse; en reposo el despeje volvió a unos 3,15 studs, altura de sus pies. En una muestra intermedia quedó momentáneamente sin apoyo con despeje 4,22 antes de recuperar el suelo: adherencia a pendientes y cambios de LOD todavía requieren 5d. Espacio alcanzó un despeje máximo de 6,47 studs y aterrizó. Al salir: contexto y atributo apagados, Humanoid restaurado, restricciones retiradas, avatar de vuelta cerca del origen y cámara de hombro activa. Play detenido. Prueba corta de Studio; no valida servidores, varios radios, pendientes extremas, agua ni rendimiento continuo. Miguel guarda/publica el place.

**Sigue fase 5d:** ajustar apoyo y deslizamiento en laderas/cambios de detalle y añadir superficies de estructuras; después, nado y comportamiento de líquidos dentro de la fase 5. La revisión visual y de rendimiento extensa de la fase 4 continúa pendiente por decisión de Miguel.

**Fase 5c en curso · 9 dic 2026, v4.21.** En Studio se añadieron `PlanetWalkMotor` y `PlanetWalkCamera` como módulos optativos, sin arranque automático ni cambios en las cámaras de vuelo/hombro o las teclas del lugar. El motor recibe la entrada y el contacto como funciones, desactiva temporalmente la máquina de estados del Humanoid, compensa la gravedad vertical de Roblox con `VectorForce`, aplica la gravedad radial y usa `AlignOrientation` para mantener el eje superior planetario. Su parada elimina restricciones y restaura los estados originales. La cámara optativa construye vista con horizonte radial y admite un proveedor de mirada y consulta de suelo; todavía no compite por la cámara en el juego.

Prueba corta en Play con avatar sobre un chunk real (semilla 12345, radio 4.000): el motor arrancó, estuvo apoyado a 3,071 studs de la superficie para un pie a 3, no quedó esperando datos y restauró `Humanoid.EvaluateStateMachine=true` al detenerse. Prueba de cámara independiente en un punto del lado +X: eje superior alineado con la vertical planetaria (producto escalar 0,9999993) y distancia configurada de 9 studs; se detuvo y retiró el objeto temporal. Todavía falta conectar al panel F6 y probar teclado/cámara juntos antes de llamar terminada a 5c.

**Ajuste de apoyo que prepara 5d:** `PlanetKinematics.step` admite `stepDown` opcional y elimina la velocidad radial residual mientras hay contacto y no se salta. Con dos chunks reales, a 16 studs/s durante 240 cuadros, cruzó el borde con 0 cuadros sin apoyo (antes 3); una orden de salto aún despegó. Son parámetros de ensayo y por ahora no sustituyen una validación de pendientes, edificios ni superficies móviles.

**Fase 5b · 9 dic 2026, v4.20.** `PlanetContact.fromVisible` recorre el detalle de más fino a más grueso, busca el chunk visible que corresponde a la dirección radial y consulta sus mismos triángulos; considera ambos lados de un borde y las dos caras en una costura del Cube Sphere. `TerrainLOD.contact` lo conecta a los nodos mostrados y a `ChunkCache`; conserva hasta ocho datos de contacto próximos y recupera un dato expulsado fuera de la llamada de movimiento, con máximo dos preparaciones simultáneas. Nunca fabrica terreno de forma síncrona dentro de esa consulta. `PlanetKinematics.step` acepta tanto un chunk único como un proveedor de contacto por posición; los llamadores anteriores siguen funcionando.

Comprobación aislada con semilla 12345 y radio 4.000: consulta a 4 studs sobre puntos a cada lado de un borde y de una costura entre caras, con distancias devueltas cercanas a 4 (desvío máximo 0,00055 studs en esas muestras); si faltan datos devuelve `nil`; si el detalle fino no existe usa el chunk grueso disponible. En 85 pasos simulados se cruzó del chunk `1/2/1/1` al `1/2/2/1` y se terminó apoyado. Hubo nueve cuadros de despegue corto en la pendiente (despeje 3,125–3,155 para pie a 3 studs), no huecos de consulta: corresponde resolver la adherencia de pendiente en 5d. La ruta pública `TerrainLOD.contact` cargó y devolvió contacto sobre un nodo simulado con datos reales; una caché simulada vacía devolvió `nil` primero y contacto tras una preparación diferida. No se ha recorrido con avatar ni medido el coste por cuadro en juego. **Siguiente 5c:** controlador optativo de personaje y orientación radial, coordinando cámara y entradas sin alterar Flight/Freecam/ShoulderCameraController. La ausencia transitoria de datos de contacto deberá tratarse antes de activar caída real del avatar.

**Fase 5a · 9 dic 2026, v4.19.** Se añadió `PlanetKinematics.step`, función pura que toma posición, velocidad, movimiento deseado, salto, gravedad y constantes suministradas por quien la llame. Proyecta el movimiento sobre la tangente, integra la gravedad radial y resuelve el apoyo con `PlanetContact.onChunk`. Prueba aislada con un trozo real (radio 4.000): 60 cuadros en reposo, distancia al apoyo con error de 0,000024 studs; salto con velocidad positiva, altura máxima 4,79 studs y aterrizaje dentro de 120 cuadros. No se ha conectado a un Humanoid, ni a cámara/Flight/Freecam; faltan cambio de chunk, apoyo en estructuras, deslizamiento en laderas, nado y pruebas en el juego. Los valores de la prueba fueron locales, no parámetros elegidos para el producto.

**Transición 4 → 5 · 9 dic 2026, v4.18.** Se cumplió la condición técnica de salida de la fase 4 con tres fichas generadas desde F6, todas completas (96/96 trozos, rejilla 4×4, semilla 12345, radio 4.000): templado con agua (mar medido 60,1 %, huella de superficie 9DF14D89, 96 trozos de líquido y 0 fallos); volcánico con lava (45,0 %, huella 757BE497, 92 trozos de líquido y 0 fallos tras terminar su cola); luna con cráteres (huella 37881463, 0 trozos de líquido). El porcentaje de la luna bajo el nivel base se midió en 5,6 % por el relieve de los cráteres aun con `seaPercent=0`: **es seca porque su tipo de líquido es ninguno**. Los tres planetas dibujaron 196.608 triángulos de suelo cada uno, con huellas distintas. Borrar dejó 0 piezas de líquido; Play detenido. La revisión visual y de rendimiento extensa se mantiene aplazada por Miguel. No equivale a aprobar la estética ni a resolver sombras/carga. Las fases 11 y 12, no la 4, dibujarán atmósfera y flora.

**Fase 5a iniciada:** se añadió `PlanetContact.onChunk` como consulta pura de la superficie: busca la intersección radial con los mismos dos triángulos por celda que dibuja `MeshBuilder`, sin usar la colisión Box de los `MeshPart` ni modificar personaje, vuelo o cámara. Control en un trozo real para radios 4.000 y 22.000: cinco vértices y un interior de triángulo por radio, error máximo de distancia al suelo 0,00061 y 0,00321 studs, normales exteriores. Es una base matemática; todavía no hay controlador de caminar/saltar/nadar ni colisión con estructuras. Siguiente: un controlador superficial aislado y optativo, seguido de integración con cámara y contacto de otros cuerpos en sus etapas.

**Modo aleatorio persistente · 9 dic 2026, v4.17.** Corregido el caso en que cambiar la semilla después de pulsar «Aleatorio desde la semilla» dejaba cargada la ficha vieja. La ficha mantiene el modo aleatorio y recalcula preset y variaciones con la semilla vigente cada vez que se genera; elegir un preset, cambiar un valor manualmente o restaurar valores por defecto vuelve al modo manual. El radio se elige determinísticamente entre los tres del panel (4.000, 10.000, 22.000 studs); las lunas usan 4.000 y el oceánico 22.000. Los metadatos `world.preset`, `world.atmosphere` y `world.flora` se incorporaron a la definición y a su identidad, sin modificar Lighting ni generar vegetación. Las lunas quedan sin atmósfera ni flora previstas, y sin líquido.

**Comprobación corta:** en Play, con modo aleatorio ya activo, cambié la semilla 1521289797 por 12345 y pulsé Generar. El resultado fue Desértico, radio 10.000, 10 % bajo el nivel base, líquido 0 y temperatura 35 °C, iguales a la salida del selector con esa semilla. La generación se canceló con Borrar y Play se detuvo. Se cambió el contador genérico del panel de «Mar» a «Líquido». La atmósfera y la flora son todavía datos de preparación para sus fases: su representación y colocación no están implementadas. La revisión visual de varios planetas y las mediciones extensas siguen aplazadas por petición de Miguel hasta completar fase 4.

**Fase 4e · 8 dic 2026, v4.16.** Implementadas en Studio las diez fichas iniciales aprobadas (templado, desértico, helado, volcánico, oceánico, selvático, rocoso árido, exótico/tóxico, luna con cráteres y luna helada) en `PlanetPresets`. La ficha F6 tiene un botón por preset; al elegirlo carga sus valores editables y deja «Aplicar» como única regeneración. Se conserva la semilla y el radio existentes. Los valores de relieve, clima, biomas y tipo de líquido son propuestas iniciales de cada ficha; Miguel puede afinarlos después.

**4e.2 implementada funcionalmente:** «Aleatorio desde la semilla» deriva el preset y variaciones moderadas de continente, montañas, cráteres, temperatura, humedad y porcentaje bajo el nivel del mar, sin tocar el tipo de líquido salvo la alternancia tóxico/exótico. Las lunas siempre conservan 0 % de mar y ningún líquido. En 500 semillas de control se obtuvieron los diez presets; la misma semilla dio los mismos valores, y el botón de la ficha cargó «Luna helada» para 1521289797 sin regenerar hasta «Aplicar». Play inicia y queda detenido después de la prueba. La coherencia de atmósfera, flora y objetos de fase 4e.2 sigue **pendiente** porque esos sistemas aún no forman parte de esta ficha; también falta revisar visualmente varios planetas y la condición final de salida de la fase 4. Miguel pidió aplazar las pruebas minuciosas hasta terminar la fase 4.

**Cambio de orden · 8 dic 2026, v4.15.** Miguel pidió continuar con las siguientes partes y aplazar el diagnóstico minucioso y las mediciones adicionales hasta completar toda la fase 4. Se pasa a 4d.2 con los pendientes de 4d.1 registrados, sin dar por resuelta la mancha del cráter ni por aprobada la calidad visual final. Para los líquidos eligió paleta industrial: lava naranja oscuro, tóxico verde y exótico violeta.

**4d.2 implementada en Studio:** la ficha incorpora `seaLiquidType` (0 ninguno, 1 agua, 2 lava, 3 tóxico, 4 exótico) y pares de colores editables por tipo. `Sea.appearance` selecciona esos colores; `SeaMesh` y `SeaRenderer` omiten la malla con tipo 0; lava usa `Neon` y reflejo 0, los demás `SmoothPlastic`. Se conservan la geometría, el presupuesto y los parámetros generales de transparencia y olas. `Sea.key` incluye tipo y paleta en la identidad. Prueba breve: los cinco tipos producen identidades distintas y colores esperados; Play inicia sin errores nuevos del sistema de planetas. Falta la revisión visual de cada variante, aplazada por Miguel. Nadar, daño y efecto al tocar líquidos siguen fuera de fase 4; el efecto exótico sigue por decidir.

Versión 4.55 · 18 dic 2026 · chat del terreno procedural (de la 4.8 a la 4.55, el detalle por versión está en los bloques del principio y en [[04 Registro de cambios]] · 3.1: Fase 0 en servidor real y Fase 1 hecha en Studio · 3.2: Fase 2 hecha en Studio · 3.3: Fase 3 hecha en Studio · 3.4: cambios contra el cuelgue de Roblox y traspaso a un chat nuevo · 3.5: Fase 3b, Fase 3 cerrada y plan de la Fase 4 · 3.6: Fase 4a.1, faldones a la medida y cálculo en paralelo · 3.7: Fase 4a.2, montañas · 3.8: Fase 4a.3, colinas, mesetas y dunas · 3.9: Fase 4a.4, cráteres y cañones · 4.0: Fase 4b.1, clima · 4.1: Fase 4b.2, biomas y color · 4.2: Fase 4b.3, nieve, playas y sombras, y el 23 nov las sombras con largo fijo y la prueba 4c.1 · 4.3: Fase 4c.2, material principal por trozo · 4.4: segunda capa implementada · 4.5: tres vuelos, cámaras fijas y comprobación del anillo · 4.6: MicroProfiler de los tirones en Studio · 4.7: coste por etapa, tamaño de triángulos y plan de continuación)

**Diagnóstico del cráter · 8 dic 2026, v4.14.** `ChunkGenerator.surfaceNormal` usa tres muestras de altura en ejes cartesianos y proyecta el gradiente sobre la tangente de la esfera. El cambio anterior de eje auxiliar en `|dy| = 0.9` provocaba saltos de normal de hasta 24.27° entre puntos separados por unos 0.01 studs; ahora el máximo muestreado es 0.051° con radio 22,000 y 0.061° con radio 4,000. La mancha grande del cráter **persiste** con las normales corregidas; desaparece al desactivar sombras globales o la proyección de sombras de todos los trozos de suelo. Su origen exacto sigue sin aislarse. 4d.1 activa; 4d.2 sin iniciar.

**Para seguir en un chat nuevo** (de Claude o de otra IA): empezar por [[Terreno traspaso]], que resume dónde vamos, qué falta, las pruebas de Miguel y lo aprendido con Studio. El borrador del aviso a Roblox está en [[Terreno aviso DevForum]].

**Cambio de arquitectura el 15 nov 2026.** Miguel adopta entera la arquitectura de [[06 Arquitectura planetaria (PLANEX)]]: planetas esféricos reales con Cube Sphere, función de altura, quadtree y mallas. Esta versión sustituye a la 2.0 del 14 nov (superficies planas con el Terrain de Roblox). La herramienta de generación se mantiene con todas sus funciones. Lo marcado **(propuesta)** todavía no lo ha confirmado Miguel. Lo que afecta a otros chats se avisa en 04.

**Ajuste del agua · 8 dic 2026, v4.13.** Miguel pidió ajustar el agua antes de continuar; **4d.1 sigue activa y 4d.2 no se inicia**. Se verificó el código conservado en Planetas y se corrigió un fallo del anclaje de costa en `SeaMesh`: los vértices recortados a profundidad 0 recibían pesos de huesos interiores móviles. Ahora se vinculan con peso 1 al hueso fijo de la esquina. Se conservan colores, opacidades, parámetros de olas, geometría y presupuestos; la elección estética consultada sigue sin respuesta específica.

Validación antes/después: 191 vértices de orilla en tres muestras, 0 con movimiento tras la corrección; antes se movían 166. Los máximos reconstruidos desde los pesos y la fórmula de olas eran 0.03270 y 0.04690 studs en las dos muestras afectadas. Sin añadir triángulos, vértices ni huesos; se mantiene el movimiento interior. Prueba integrada con radio 4,000: muestra con 204 trozos de agua, 143,675 triángulos, 0 pendientes del mar en las tres categorías y 0 fallos. Limpieza al parar: 0 piezas, huesos, triángulos y pendientes del mar.

**Estado de entrega:** corrección en Studio, verificada en modo edición; pendiente de guardar/publicar por Miguel. Play detenido y pruebas temporales retiradas. La arista oscura del cráter observada el 6 dic persistió al ocultar agua/capas y usar material liso en el suelo: no se atribuye a este fallo de costa ni se da por resuelta. Falta revisar aspecto y continuidad visual; la espera de carga al cambiar de altura y el detalle limitado siguen pendientes. Mediciones en [[05 Terreno procedural]], §8 y pendiente 56. Después siguen líquidos → presets → aleatorio coherente → movimiento/gravedad.

### Antecedentes de validación · 6 dic

**Ampliación de la 4d.1 · 6 dic 2026 (documentación v4.12).** Completados dos recorridos adicionales de 120 s: semilla 123456789 con radio 4,000 y semilla 1521289797 con radio 22,000. En ambos, las muestras de 40/80/120 s tuvieron 0 pendientes de agua en pantalla y 0 fallos. Al subir hubo carga visible pendiente durante unos 8 s. En el radio 4,000 quedaron 92 refinamientos del mar esperando presupuesto al regresar; en el radio 22,000 terminaron en 0 las tres categorías de pendientes del mar. El detalle del terreno sigue limitado por su presupuesto (55).

Se observaron cráteres inundados y el degradado de profundidad; la animación de huesos respondió en la segunda semilla. Las capturas también muestran aristas/cambios de tono en algunos cráteres: no se da por aprobada la calidad visual ni se atribuye su causa sin aislarla. Pendiente la decisión visual de Miguel sobre conservar el aspecto actual o ajustarlo. **4d.1 sigue activa; 4d.2 no iniciada.** Ambas partidas se detuvieron y se verificaron 0 piezas y huesos de agua al parar. Sin errores del mar ni Script timeout. No se modificaron scripts ni parámetros permanentes, ni se guardó/publicó el place.

Siguiente: resolver la revisión visual y acordar el tratamiento de la espera de carga; después 4d.2 (líquidos), 4e.1 (10 presets), 4e.2 (aleatorio coherente) y fase 5 (movimiento y gravedad). Las pruebas de rendimiento adicionales de 4c.3 siguen aplazadas. Datos y límites en [[05 Terreno procedural]], §8, y pendiente 56.

### Antecedente de la primera verificación del 6 dic

**Verificación de la 4d.1 · 6 dic 2026 (documentación v4.11).** Los módulos y la reserva final de v4.10 se conservaron al reabrir Planetas. Se completó el recorrido de 150 s bajo→alto→bajo con semilla 1521289797, radio 4,000, detalle Media y materiales/capas activos. En las muestras de 49, 99 y 150 s hubo 0 pendientes de agua en pantalla y 0 fallos. Esto no significa ausencia de carga transitoria: al arrancar hubo hasta 26 pendientes (segundos 1–4) y al subir hasta 10 (51–59); desde el segundo 60 hasta el 150, ninguno.

**Presupuesto y detalle:** al subir quedaron 40 cambios de detalle del mar esperando presupuesto y al regresar, 33. Se conserva cobertura mientras esos refinamientos esperan; no se ha validado alcanzar todo el detalle solicitado. Los topes siguen en 180,000 triángulos de agua y 1,000,000 compartidos. La reserva del 15 % del mar y 5 % compartido permite uniones y cobertura visible; los refinamientos ocultos no la usan. No se cambiaron parámetros ni código permanente el 6 dic.

**Limpieza comprobada:** Parar quadtree dejó 0 piezas de agua, 0 huesos de agua, 0 triángulos y 0 pendientes de todas las categorías. Play detenido; ajustes temporales de cámara retirados al salir. Sin fallos del mar ni Script timeout en esta partida. El código persistido está comprobado; publicación no comprobada. Miguel guarda/publica.

**Fase activa 4d.1:** pendiente revisar visualmente costa, olas y el intervalo de carga al subir; ampliar a otras semillas/radios antes de cerrar. Después: 4d.2 (líquidos), 4e.1 (10 presets), 4e.2 (aleatorio coherente), fase 5 (movimiento y gravedad, incluido nadar). Las pruebas adicionales de 4c.3 y la optimización de normales siguen aplazadas. Mediciones completas en [[05 Terreno procedural]], §8; pendientes 55–56.

El 6 dic se verificó el código persistido de v4.10 y se actualizó la documentación; no se introdujeron cambios permanentes nuevos en Studio.

## 1. Decidido por Miguel

| Tema | Decisión | Fecha |
|---|---|---|
| Reinicio | Se empieza de cero, sin tomar nada del prototipo del 12 nov. El sistema tiene que ser profesional, completo y ordenado, y es solo para Starwake. | 14 nov |
| Referencia | Planetas como los de No Man's Sky: flora, biomas y atmósfera distintos en cada uno, con atmósfera o sin ella. El aspecto, como las 12 fotos de la sección 2. | 14 nov |
| Arquitectura | La del doc 06, entera. | 15 nov |
| Forma | **Esferas reales**: se rodean volando y se aterriza sin cortes (antes, 14 nov: superficies planas). | 15 nov |
| Suelo | **Mallas generadas por código**, con color por vértice y, donde se quiera, un material PBR del paquete del place (antes, 14 nov: Terrain de Roblox). | 15 nov |
| Aspecto del suelo | Liso y con material, como la pieza D de la prueba. Las caras planas de la pieza A, descartadas. | 15 nov |
| Paso entre materiales | En degradado, con una segunda capa de malla con transparencia por vértice (pieza E). El corte en triángulos de la pieza D, descartado. | 15 nov |
| Pasto | Briznas propias de triángulo alargado, por parches alrededor del jugador (pieza F), y con viento. Tamaño, densidad y color se ajustan después; Miguel cambiará la malla de la brizna por una más bonita. | 15 nov |
| Generación en multijugador | **Todo lo construye el jugador**: el servidor guarda la semilla, la versión del generador y los cambios, y cada jugador arma sus mallas. Es global porque todos usan la misma semilla: en un mismo punto del planeta todos ven lo mismo (antes, ese mismo día: principalmente del lado del servidor). | 15 nov |
| Modo solitario | Miguel está pensando en un modo solitario en el que cada jugador tenga su propio universo, con planetas generados por semilla que se quedan así para siempre. | 15 nov |
| Herramienta (forma) | Panel dentro del juego. El plugin de Studio queda como opción para después. | 15 nov |
| Radios de prueba | 4,000 studs (luna), 10,000 (planeta medio) y 22,000 (grande, como el de la foto de referencia). El definitivo se decide viéndolos. | 15 nov |
| Código | Nombres de módulos, funciones y variables en inglés; textos en pantalla en español. | 15 nov |
| Agua | Mar de malla propia, como la prueba del 15 nov: color y transparencia por profundidad, reflejo del cielo y olas con huesos. Nadar y la vista bajo el agua se hacen aparte. El agua del Terrain de Roblox queda como experimento para las fases finales. | 15 nov |
| 4d.1 · Mar | Aprobados los tres puntos al continuar el 24 nov: agua en cráteres cuyo fondo queda bajo el nivel del mar; altura de playa de 6 studs mientras se revisa con agua; segunda capa de material únicamente en fondos someros. Los 6 studs son altura, no ancho horizontal de playa. | 24 nov; registrado 4 dic |
| Líquidos | Agua, lava, ácido o tóxico y exóticos (colores raros, metano). | 15 nov |
| Presets | Los 10 de la lista C1. | 15 nov |
| Modelos | Origen mixto: lo importante (árboles, estructuras) lo hace o trae Miguel; el relleno (rocas, matas) lo genera este chat con las herramientas de Studio y Miguel lo aprueba. | 15 nov |
| Materiales sin ColorMap | Se usan tal cual (184 de 205): el color lo ponen los vértices y del material se ve el relieve fino. | 15 nov |
| Fauna | El generador solo decide dónde y qué criaturas aparecen en cada bioma. Las criaturas (modelos, IA y animaciones) son otro sistema. | 15 nov |
| Nave de prueba | `Eagle-2`, que Miguel puso en «Planetas», para las fases 7 y 8. La estación de prueba se decide en la fase 8. | 15 nov |
| Mallas | Se hornea todo lo que no cambia y se sella solo lo que tiene que cambiar después de creado, como el terreno que se excava (decidido tras la Fase 0; antes, ese mismo día: primero sellar y hornear solo si no alcanza). | 15 nov |
| Orden de fases | Aprobado el de la sección 7. | 15 nov |
| Fase 0 | Aprobada y hecha el 15 nov, incluida la prueba en servidor real que hizo Miguel (resultados en la sección 8). Los scripts temporales se borraron después. | 15 nov |
| Fase 1 | Aprobada así: módulos compartidos y del jugador de la sección 6, el planeta **debajo del origen** (centro a radio + 1,000 studs hacia abajo), el panel con **F6** y **4 × 4 trozos por cara** de 32 × 32 celdas (96 trozos, 196,608 triángulos). Con 10,000 y 22,000 studs ese detalle choca con el límite de 2,048 studs por malla (sección 8), así que **al elegir el radio el panel pone el detalle mínimo que Roblox acepta**: 4 × 4 con 4,000, 16 × 16 con 10,000 y 32 × 32 con 22,000. La vista lejana buena de los planetas grandes llega en la fase 9. «Ver planeta» toma la cámara con `FreecamActive`. | 15 nov |
| Fase 2 | Aprobada así (16 nov): caché de datos, cola con prioridad y cancelación, gestor del presupuesto, streamer de trozos y, en el panel F6, las pruebas «Ciclos» y «Recorrido». **Tope de 500,000 triángulos** de suelo horneado en el jugador (se cambia en el código; subido a 1,000,000 en la Fase 3). Sellar se deja para la fase 15. La prueba de memoria en el juego publicado la corre Miguel, como en la Fase 0. | 16 nov |
| Fase 3 | Aprobada así (16 nov): quadtree por cara; el trozo padre sigue en pantalla hasta que sus hijos están listos; el detalle sigue a la cámara (Freecam con Shift + P o «Sobrevuelo» con alturas); no se dibuja lo que queda tras el horizonte; normales con paso fijo, iguales en todos los niveles; modo Quadtree en el panel F6. Costuras: **faldones**. Cambio de detalle: **lejos**, sin transición (se añade un fundido solo si se nota). Celda más fina: **unos 2 studs**. Después, al probar: **tope de 1,000,000 triángulos** (antes 500,000), **trozos lejanos con menos celdas** (4, 8 o 16 por lado) para los planetas grandes, y se acepta por ahora que el horizonte de un planeta de 22,000 studs tarde unos 45 s en llenarse a baja altura (lo cercano sale primero; la llegada desde el espacio es de la fase 9). La prueba larga en el juego publicado la corre Miguel. Ante los cuelgues de Roblox (pendiente 33), primero se investigó y luego Miguel aprobó: **horizonte con la altura real del suelo**, **piezas dentro de la cámara** (`Workspace.CurrentCamera`, sin física) y **tope de 600 trozos vivos** (lo más lejano que sobre no se dibuja), manteniendo los trozos de 32 × 32 celdas. El 21 nov, tras aislar la causa del cuelgue en un experimento (§8), aprobó la **Fase 3b: anillo de mallas selladas, midiendo**: contar los horneados por nivel, usar mallas selladas que se reescriben para los trozos más cercanos del nivel más fino y medir cuánto baja el horneado. Después, **guardar las piezas para reusarlas**. Con la prueba publicada, **dio por cerrada la Fase 3** y pasó a planear la Fase 4; el congelón al salir y los trozos negros quedan pendientes (37 y 38). | 16 y 21 nov |
| Fase 4 | Planeada el 21 nov y **sin empezar**: Miguel pidió guardar el plan y no desarrollar todavía. Va en **14 partes pequeñas** (sección 7, «Plan de la Fase 4»); cada una se construye, se prueba en Studio, se mide (unos 6 ms de Lua por trozo como máximo) y se aprueba antes de la siguiente. **Altura del relieve por preset, del 2 al 8 % del radio** (5 % por defecto; antes fija en 5 %). **Capa doble de materiales dentro de la Fase 4**, no después, y **solo en los trozos cercanos donde cambia el material**; antes, una prueba corta (4c.1). **Panel F6 con todos los parámetros**: cada parte le añade sus ajustes en cuanto existen, y los cambios se aplican con un botón **«Aplicar»** que regenera el planeta una sola vez. Es la **versión 2 del generador**: las semillas actuales darán otros planetas (todavía no hay ninguno en el canon). **22 nov, 4a.1**: el **nivel del mar es siempre el radio base** y el ajuste es el **% de la superficie bajo el mar** (calibrado al crear la ficha); los ajustes van en una **ventana aparte, «Ficha del planeta»**, a la izquierda del panel, con **− / + y casilla para escribir**; valores por defecto: relieve 5 %, mar 60 %, continentes 1.5, deformación 0.5, plataforma 0.08, fondo 0.7, tierra 0.15, relieve suave 0.3; color de prueba azul por profundidad bajo el mar. Tras ver que el relieve nuevo pesaba (5 ms por trozo, antes 2.7): **faldones a la medida de cada trozo** y **cálculo de los trozos en paralelo con 4 hilos** (Actors), aprobado tras una prueba corta. **22 nov, 4a.2**: **cordilleras tierra adentro** (una máscara decide por dónde pasan; nunca llegan al mar), **crestas afiladas con ajuste «Agudeza»**, cumbres por defecto a **0.5 del relieve** sobre la meseta, y 5 ajustes nuevos en la ficha (altura 0.5, cordilleras 35 % de la tierra, tamaño 2.5, agudeza 0.6, distancia a la costa); la distancia a la costa por defecto pasó de 2 a **1** tras ver las dos. **22 nov, 4a.3**: **colinas por zonas** con llanuras entre ellas, **zonas de mesetas con escalones** (acantilados; 0 escalones = cima plana) y **dunas ya, por zonas y en studs** (iguales en cualquier radio; en la 4b se podrán atar a los biomas secos), con 10 ajustes nuevos: colinas 0.08, 40 %, tamaño 6; mesetas 0.12, 15 %, tamaño 4, 3 escalones; dunas 10 studs, cada 120 studs, 10 %. **22 nov, 4a.4**: **cráteres en todo el planeta** (tierra y fondo del mar; el % de mar se calibra con ellos), **cuenco con borde y, en los grandes, fondo plano y pico central**, y **cañones tierra adentro que nunca bajan del nivel del mar, con paredes en escalones**, con 9 ajustes nuevos: cráteres densidad 0.15, de 60 a 1,500 studs de diámetro, hondura 0.15 del diámetro; cañones 0.15 del relieve, 20 % de la tierra, tamaño 5, anchura 0.06, 2 escalones. Después, al ver las pruebas: **se acepta el coste por trozo de 8 a 10 ms y se vigila** en cada parte de la 4b, y **los escalones de los cañones son más anchos** (40 % de cada banda; las mesetas siguen con 12 %). **22 nov, 4b.1 (clima)**: **temperatura en °C**; **polos en un eje sacado de la semilla** (cada planeta el suyo; servirá para el día y la noche); **humedad por el mar, el ruido y bandas de latitud** como en la Tierra (ecuador húmedo, seco hacia 30°, húmedo hacia 60°, polos secos); **frío en altura relativo al relieve** (igual en cualquier radio); **humedad media de la tierra calibrada, exacta**; vista de depuración en **COLOR del panel F6** («Temperatura» y «Humedad») con **escala fija de −50 a +50 °C** (blanco en 0 °C); grupo «CLIMA» de la ficha con 10 ajustes: temperatura media 15 °C, ecuador–polos 50 °C, frío en altura 30 °C, variación 4 °C, humedad media 50 %, humedad del mar 0.4, alcance del mar 1.5 anchos de plataforma, bandas de latitud 0.5, variación 15 %, tamaño de las manchas 3. **22 nov, 4b.2 (biomas y color)**: **9 biomas como la Tierra** (Hielo, Tundra, Taiga, Estepa fría, Pradera, Bosque templado, Desierto, Sabana y Selva) por temperatura y humedad; **colores editables en la ficha** (los presets traerán sus paletas en la 4e.1); **mezcla suave** entre biomas, y cada punto guarda su bioma principal; **dunas solo en Desierto y Estepa fría**; límites editables: hielo bajo −12 °C, tundra hasta −3, frío hasta 7, cálido desde 20, seco bajo 30 %, húmedo desde 55 % (en lo frío, Taiga desde 30 %), paso de 4 °C y 8 %, bordes irregulares 0.5; paleta Hielo E6EDF2, Tundra 8C8A6C, Taiga 3F5B3B, Estepa fría A89D74, Pradera 8DA650, Bosque templado 4D7B3B, Desierto D4B47C, Sabana BCA75A, Selva 2E6A2F, Roca 7C7269; **roca en pendientes ya en la 4b.2** (desde 30°, del todo a 45°) y variación de color del 6 %; **fondo del mar de arena y lodo** en «Biomas» (los colores, C8B68C y 4E4A44, los eligió este chat; se cambian en la ficha) y «Altura» conserva los azules de prueba; «Biomas» es el color de inicio del panel. **22 nov, 4b.3 (nieve, playas y sombras)**: **nieve por temperatura y pendiente**, sobre cualquier bioma y solo en tierra: bajo −5 °C con un paso de 4 °C (del todo a −7, nada a −3), no se sostiene en laderas de más de 40° (se desvanece entre 35° y 45°), color F2F5F8; **playas como franja junto al mar**: arena en tierra desde el nivel del mar hasta 6 studs (del todo hasta 3.6, se desvanece hasta 6), solo en suelo de menos de 15° (se desvanece entre 10° y 20°), color D9C79B; en las costas heladas la nieve va encima; **sombras con la malla del trozo**: hondonadas hasta un 30 % más oscuras y crestas hasta un 15 % más claras, sensibilidad 4 (una hondonada de una décima del espacio entre puntos ya oscurece casi la mitad de lo máximo), solo en el color «Biomas»; todo **dentro de «BIOMAS»** de la ficha, con subtítulos «NIEVE», «PLAYAS» y «SOMBRAS». Después, al verlo (23 nov): **sombras con largo fijo**: la hondura de un punto frente a la media de sus 4 vecinos, entre el espacio al cuadrado, por 49 studs, para que se vean igual de cerca y de lejos (antes, entre el espacio sin más: de cerca casi desaparecían; pendiente 49); y **el ancho de las playas se decide con el agua de la 4d.1** (mientras tanto, 6 studs; pendiente 50). **23 nov, 4c.1 (prueba corta de la segunda capa)**: en **modo edición y en Play**; **pasto abajo y roca encima** (03_048_Grass001 y 03_131_Rock002, con la roca donde la pone la pendiente); **sin y con coordenadas de textura**, con la baldosa de cada material (su StudsPerTile, hoy 10 studs); la capa **en su sitio y levantada 0.05 studs**, para elegir mirando; **código temporal**, que se borra al terminar. **23 nov, 4c.2 (material principal)**: cada trozo lleva el material de **lo que más ocupa**, contando biomas, roca, nieve, playa y fondo del mar (lo demás llega como segunda capa en la 4c.3); **material en todos los niveles**, para que no cambie el brillo donde cambia el detalle (se mide el coste y, si algo falla lejos, se pasa a solo cerca); el material de cada cosa **se elige con una tabla de muestras** en modo edición y **va en la ficha, en «BIOMAS»**, con el nombre del material y comprobado contra la lista del place. Después, a petición de Miguel (más variedad): **cada bioma (y roca, nieve, playa, arena y lodo) tiene una lista de 2 a 4 materiales**, en una casilla de la ficha con los nombres separados por comas; **cada planeta elige con su semilla un material principal** de la lista y, además, **manchas de un segundo** de la misma lista (manchas de unos **300 studs** que ocupan un **30 %**, editables; sus bordes van con la segunda capa de la 4c.3); **si un material no está en el place, se usa el siguiente de la lista** y, al final, el plástico liso; **lista más larga con copias de los materiales del place** que entren en las listas, con baldosas de **5 y 20 studs** además de la de 10 (la rugosidad de Roblox solo cambia cambiando el mapa, así que las copias solo cambian el tamaño); **el color sigue saliendo de los puntos**; las listas las propone este chat y Miguel las corrige. **Aprobado al final (23 nov)**: las **14 listas que propuso este chat, tal cual** (05 §6, 4c.2); el principal sale **con pesos según el puesto** en la lista (con n materiales, el primero pesa n y el último 1) y el de las manchas es **otro de la misma lista**, elegido igual; **cada uno con su baldosa, sacada también de la semilla**: 5, 10 o 20 studs (25, 50 y 25 %); las copias van en **`MaterialService.Starwake`** con los nombres **`<nombre>_T5` y `<nombre>_T20`** (64: los 32 materiales de las listas por 2 tamaños); en la ficha, **subtítulo «MATERIALES» dentro de «BIOMAS»**, con el tamaño y la parte de las manchas y **las 14 listas** (se puede escribir el nombre corto, como Grass008, o Grass008_T5 para fijar la baldosa; un nombre que no esté en el place se rechaza). **23 nov, 4c.3 (segunda capa)**, con la medición de §8: capas en **los dos niveles más finos** (celdas de unos 1.5 a 2 y de 3 a 4 studs: 6 y 7 con radio 4,000, 7 y 8 con 10,000, 8 y 9 con 22,000); **hasta 2 capas por trozo**, los dos materiales que más ocupan sin contar el principal; un trozo lleva capa **si en algún punto otro material pesa 50 % o más**; las capas del nivel más fino van **en el anillo sellado si hay hueco** (si no, se hornean); **primero sale el trozo y sus capas llegan después** (el detalle no se frena); **sin capa en los trozos enteros bajo el mar** por ahora (se revisa en la 4d.1). Aprobada también la propuesta de este chat: pesos sumados por material en los hilos; transparencia tal cual los pesos (el de los materiales sin capa se reparte entre los que sí), sin ajuste nuevo de nitidez; la capa con los mismos puntos, colores y faldones que su trozo, `Transparency` 0.02, sin sombra ni colisión; se muestra, se guarda y se suelta con su trozo; interruptores «Capas: Con / Sin» y «Materiales: Con / Sin» en el panel; las capas en vivo y en el informe. Después, al ver que las capas llenaban el tope de triángulos (§8): **recortar las capas horneadas** a los triángulos donde está su material (las del anillo, enteras) y **ceden las capas**: solo se arman mientras el presupuesto esté por debajo del 70 %, y si el detalle o una zona vacía esperan sitio se sueltan primero las capas más lejanas (el trozo siempre va antes). | 21, 22 y 23 nov |
| Herramienta | Se mantiene y se integra con todas sus funciones: semillas, presets listos, modo aleatorio por semilla única, valores ajustables y varios planetas a la vez. Las semillas se reutilizan. | 14 y 15 nov |
| Por servidor | De 2 a 6 planetas, con muy pocas lunas, más la zona de espacio. | 14 nov |
| Universo | Fijo: cada servidor tiene su semilla guardada y todos los jugadores encuentran los mismos planetas, se ven e interactúan. | 14 nov |
| Objetos | El sistema también genera objetos, props, naves, estructuras, grupos y modelos que se adaptan al terreno. | 14 nov |
| Extras | Entran todos los del 14 nov. Lo que la malla no da de entrada (agua realista, cuevas, ríos y terreno modificable) **se aplaza a las fases finales**. | 14 y 15 nov |
| Texturas | Se usan los MaterialVariant nuevos del place (205, en una carpeta de MaterialService). | 14 nov |
| Dónde | Place «Planetas» (Miguel lo llama «Planets»). | 14 nov |
| Forma de trabajo | Por fases, con preguntas antes de elegir, crear o cambiar algo. | 14 nov |

**Sin efecto desde el 15 nov** (eran de la versión 2.0): el diseño de bordes y paso al espacio del mapa plano · el reparto de los 62 huecos de material del Terrain · la primera prueba con superficies planas de 4,096, 8,192 y 16,384 studs · «todo del lado del servidor» (ahora el servidor produce los datos y cada cliente construye su malla).

## 2. Referencias

- **Arquitectura**: [[06 Arquitectura planetaria (PLANEX)]], el documento que Miguel pasó el 15 nov. Distingue lo que PLANEX tiene documentado, lo que tiene pendiente y lo que se propone para Starwake.
- **No Man's Sky**, para la variedad de planetas.
- **12 fotos de referencia** (14 nov; están en el chat, no en la bóveda). Salen de un motor de este tipo:
  - Dunas y colinas de relieve suave, con el color cambiando en degradado según la altura y la pendiente: naranjas y rojos, rosados y grises verdosos.
  - Costa con montañas nevadas de caras planas, playa y mar.
  - Pasto denso de briznas con el color de cada planeta (verde, amarillo) y matas sueltas en el desierto.
  - Árboles sueltos y bosques sobre colinas de pasto.
  - Sol con destello, neblina en los valles, atardeceres y cielo de color distinto por planeta.
  - Luna gris sin atmósfera: cielo negro, estrellas y cráteres.
  - Horizonte curvo y borde de atmósfera vistos desde altura.
  - Mapa de galaxia con latitud y longitud y la ficha del planeta (radio, temperatura, gravedad, duración del día y lunas).

## 3. Arquitectura (resumen de 06 aplicado a Starwake)

Un planeta tiene una sola identidad y unos datos comunes, pero varias representaciones. El planeta visto desde una estación y el suelo bajo los pies tienen que coincidir.

| Capa | Cómo se representa | Para qué |
|---|---|---|
| Universo lógico | Sistemas, planetas y posiciones como datos | Saber qué existe y dónde está |
| Galaxia lejana | Cielo de estrellas guardado como imagen | Mostrar muchas estrellas sin que sean objetos |
| Planetas lejanos | Versión simplificada con la misma geografía | Ver el cuerpo entero desde el espacio |
| Superficie cercana | Función de altura, trozos, quadtree y mallas | Dibujar detalle donde está el jugador |
| Movimiento | Consulta matemática de la altura | Mantener al personaje sobre la esfera |
| Red | Datos de generación y posiciones relativas | Que todos los clientes vean lo mismo |
| Terreno modificable | Volumen aparte, sobre la base | Excavar y cuevas (aplazado) |

Reglas que se toman de 06:

1. **Semilla + versión del generador.** La semilla sola no garantiza el mismo planeta si el generador cambia. Semillas separadas para terreno, vegetación y objetos.
2. **Cube Sphere.** Seis caras de un cubo proyectadas a esfera. El relieve se evalúa en la dirección 3D, con la misma función para las seis caras, para que coincidan. Los bordes compartidos salen de índices enteros, no de cálculos por separado.
3. **Función de altura.** Da una sola altura por dirección: sirve para montañas, valles y cráteres, y no para cuevas ni arcos.
4. **Quadtree.** Un árbol por cara. Un trozo grande se divide en cuatro al acercarse el jugador. Cada trozo se identifica por planeta, cara, nivel, X e Y. Dos umbrales distintos para dividir y para volver a unir, y el trozo padre no se retira hasta que sus hijos estén listos.
5. **Costuras.** Se resuelven por separado las grietas entre trozos del mismo nivel, las de niveles distintos, las líneas de luz y el salto al cambiar de detalle.
6. **Mallas.** Se construye la malla, se deja en su forma final (sellada u horneada, según lo que midan las pruebas), se crea la pieza y se libera lo temporal. Coordenadas pequeñas dentro de cada malla.
7. **Servidor y cliente.** El servidor publica la ficha canónica y valida las interacciones importantes. Cada cliente calcula sus trozos deterministas, construye la malla y retira lo que ya no necesita. La caché con límite y la cola con prioridades existen en el cliente. La propuesta anterior de enviar desde el servidor los datos de cada trozo queda sustituida por la decisión multijugador del 15 nov (§1); la validación de impactos y movimientos importantes sigue pendiente.
8. **Coordenadas.** Tres niveles: universo, relativas a un cuerpo y locales de Roblox. Recentrar es cambiar de representación, no mover al jugador.
9. **Movimiento.** El personaje pisa la altura matemática, con gravedad hacia el centro. El contacto usa la misma triangulación que el suelo cercano, para no flotar ni hundirse.
10. **Vista lejana.** El planeta lejano conserva la geografía con mucha menos geometría, y el paso al terreno cercano tiene una zona de transición.
11. **Vegetación y objetos.** Se reparten por celdas propias y semillas estables, no por los vértices de la malla visible.

## 4. Requisitos y funciones (v0.4)

Lo que no lleva marca sale de lo que pidió Miguel o de la arquitectura de 06 que adoptó. Lo marcado **(propuesta)** lo propuso este chat: Miguel aceptó las propuestas en bloque el 14 nov, y el detalle de cada una se confirma en su fase.

### A · Núcleo y portabilidad

1. Un solo paquete que se copia a cualquier place y funciona sin depender de nada más.
2. Una sola puerta de entrada: generar, borrar, regenerar y consultar (altura, bioma y color en un punto).
3. Funciona en Studio sin dar Play, para ver y ajustar, y también en el juego. **(propuesta)**
4. Determinista: misma semilla y misma versión del generador = mismo planeta en cualquier servidor.
5. Varios planetas a la vez, cada uno con su ficha.
6. Construcción repartida en el tiempo, con progreso y cancelación, para no congelar Studio ni el juego. **(propuesta)**
7. En multijugador, el servidor guarda la semilla, la versión y los cambios, y cada jugador construye sus mallas. Que el jugador calcule él mismo los datos de cada trozo a partir de la semilla, sin que el servidor se los mande, es **(propuesta)**.
8. Nombres del código en inglés, como el sistema de vuelo; textos en pantalla en español. Tipos estrictos de Luau **(propuesta)**.

### B · Ficha del planeta

1. Identidad: id, nombre, clase (planeta o luna) y radio.
2. Semilla y versión del generador; semillas separadas para terreno, vegetación y objetos.
3. Relieve: llanuras, colinas, montañas, cañones, mesetas, dunas y cráteres; escala y altura máxima.
4. Nivel del mar y líquido: tipo (agua, lava, ácido o tóxico, exótico o ninguno), colores, transparencia, brillo, olas y efecto al tocarlo.
5. Clima: temperatura y humedad, que deciden los biomas.
6. Biomas: cuáles tiene, cuánto ocupa cada uno y sus reglas (altura, pendiente, clima).
7. Colores y materiales por bioma y por capa (orilla, suelo, roca, cumbre).
8. Atmósfera: tiene o no; cielo, niebla, sol y duración del día.
9. Flora, objetos y estructuras: qué puede tener y cuánto.
10. Marco espacial: sistema, posición y orientación del cuerpo.
11. Gravedad, recursos y vetas, zonas de peligro, fauna y puntos de interés.
12. Revisión de modificaciones, para el terreno modificable de las fases finales.

### C · Presets, aleatorio y semillas

1. Presets listos para usar (lista aprobada el 15 nov): templado tipo Tierra · desértico · helado · volcánico · oceánico con islas · selvático · rocoso árido · exótico o tóxico · luna con cráteres · luna helada.
2. Modo aleatorio: de una sola semilla sale el planeta entero (tipo, radio, relieve, biomas, colores, atmósfera y flora).
3. Reglas de coherencia para el aleatorio **(propuesta)**: por ejemplo, una luna sin atmósfera no tiene flora ni agua líquida.
4. Semilla única por planeta y reutilizable: se copia, se pega y se guarda.
5. Semilla de sistema: cada servidor tiene la suya guardada, y de ella salen sus 2 a 6 planetas y sus lunas.
6. Preset + semilla + ajustes manuales encima, y guardar el resultado como preset nuevo.
7. Exportar e importar la ficha como texto, para pasarla al canon o a otro place. **(propuesta)**
8. Nombres generados para los planetas. **(propuesta)**

### D · Motor planetario

1. Cube Sphere con relieve coherente entre las seis caras.
2. Función de altura compartida por todo lo que necesita el terreno: malla, color, pendiente, contacto y colocación de objetos.
3. Trozos de malla por quadtree, con más detalle cerca del jugador.
4. Bordes sin grietas entre trozos y entre niveles de detalle, y sin líneas de luz.
5. Construcción, forma final y liberación de cada malla, sin que la memoria crezca al recorrer el planeta.
6. Datos de trozos producidos en el servidor, con caché, y mallas construidas en el cliente, con cola de prioridades que se adelanta a la trayectoria.
7. Formato compacto y compresión de los datos, después de medir. **(propuesta de 06)**

### E · Relieve, biomas y color

1. Relieve por capas: grandes masas, montañas y mesetas, detalle fino y modificadores regionales (cráteres, cañones, zonas de aterrizaje).
2. Biomas repartidos por temperatura, humedad, altura y pendiente, con transiciones suaves.
3. Color por vértice con degradado continuo según altura, pendiente y bioma.
4. Sombras por la forma del relieve: más oscuro en las hondonadas y más claro en las crestas. **(propuesta)**
5. Material PBR tomado del paquete del place, con paso en degradado entre materiales mediante una segunda capa (sección 5).
6. Nieve según la pendiente y la altura.
7. Aspecto liso con material, como la pieza D de la prueba. Las caras planas quedan descartadas.
8. Sellos hechos a mano **(propuesta)**: formas diseñadas (un volcán, un cráter, una meseta) que el generador coloca y funde con el relieve.
9. Erosión calculada a una escala estable y guardada, no por cada trozo. **(propuesta de 06)**

### F · Movimiento y contacto

1. Gravedad hacia el centro del planeta.
2. Personaje que camina, salta y cae sobre la esfera pisando la altura matemática.
3. Cámara y personaje orientados con el «arriba» del planeta.
4. Contacto aparte para laderas, edificios, naves que aterrizan y otros cuerpos.

### G · Coordenadas y red

1. Coordenadas del universo, relativas a un cuerpo y locales de Roblox.
2. Recentrado sin saltos de cámara ni velocidades falsas.
3. Jugadores y naves replicados con su marco de referencia: id, marco, posición relativa, orientación, velocidad y tiempo.
4. Los jugadores que interactúan (combate, atraque) comparten una misma región de simulación física. **(propuesta de 06)**
5. El servidor valida impactos y movimientos importantes.

### H · Vista lejana y espacio

1. El planeta visto desde el espacio conserva la misma geografía que el suelo.
2. Transición entre el planeta lejano y el terreno cercano, sin corte al entrar o salir.
3. De 2 a 6 planetas y muy pocas lunas por servidor, sin cargarlos todos con detalle.
4. Cielo galáctico como imagen que solo se rehace al viajar lejos.
5. Lunas, anillos y otros planetas visibles en el cielo. **(propuesta)**

### I · Flora

1. Flora distinta por planeta y por bioma.
2. Colocación por celdas propias y semilla de vegetación, con reglas de pendiente, altura y bioma.
3. Variación de tamaño, giro y color.
4. Pasto propio de briznas de triángulo alargado, por parches alrededor del jugador, del color del suelo de cada planeta y con viento. La malla de la brizna la cambiará Miguel por una más bonita.
5. Biblioteca de modelos por bioma. Origen mixto (15 nov): lo importante lo hace o trae Miguel; el relleno lo genera este chat y Miguel lo aprueba.
6. Carga alrededor del jugador y tope de piezas. **(propuesta)**

### J · Objetos, estructuras y grupos

1. Qué coloca: props sueltos, modelos, naves (posadas o estrelladas), estructuras (puestos, ruinas, plataformas de aterrizaje) y grupos de varias piezas.
2. Biblioteca **(propuesta)**: una carpeta donde se sueltan los modelos; cada uno lleva sus reglas como atributos.
3. Adaptación al terreno, cinco modos **(propuesta)**: apoyar · enterrar · aplanar el terreno debajo · pilotes · excavar.
4. Reglas por pieza **(propuesta)**: bioma, altura, pendiente máxima, distancia al agua, distancia mínima a otras piezas, rareza y cantidad por planeta.
5. Buscador de sitios **(propuesta)**: busca un lugar del tamaño de la pieza que cumpla sus reglas. Sirve también para zonas de aterrizaje y puntos de aparición.
6. Grupos **(propuesta)**: plantillas del tipo «puesto = 1 edificio central + 3 a 6 módulos + props», con distancias, orientación y caminos.
7. La flora no nace dentro ni encima de una estructura. **(propuesta)**
8. Lugares fijos puestos a mano (los del canon) que el generador respeta, con posición guardada para que un cambio del generador no los mueva.
9. Variantes por planeta **(propuesta)**: color, desgaste y estado (intacto, abandonado, destruido).
10. Marcas para el HUD: los tags que ya lee el minimapa (`MapaEdificio`, `MapaZona`, `MapaCrater`, `MapaVeta`, `MapaCamino`).

### K · Atmósfera, cielo y clima

1. Planetas con atmósfera o sin ella.
2. Perfil por planeta: color del cielo, niebla, nubes, sol y duración del día.
3. Sin atmósfera: cielo negro con estrellas y sin niebla.
4. El perfil se aplica a cada jugador según el planeta donde está, con transición. **(propuesta)**
5. Clima dinámico por bioma: lluvia, nieve, tormentas de arena y niebla.
6. Día y noche con duración propia por planeta. **(propuesta)**
7. Sonido ambiente por bioma. **(propuesta)**

### L · Recursos, peligros, fauna y escaneo

1. Recursos y vetas repartidos por bioma, con la marca `MapaVeta`.
2. Zonas de peligro: radiación, toxicidad y temperatura extrema, para conectar con el traje.
3. Fauna: el generador decide dónde y qué criaturas aparecen por bioma. Las criaturas en sí son otro sistema.
4. Mapa del planeta para el HUD, con latitud y longitud, sacado del mismo generador.
5. Datos de escaneo: clima, flora y recursos del planeta.

### M · Aplazado a las fases finales

1. Ríos y lagos. Experimento con el agua del Terrain de Roblox sobre la esfera (sección 5, Agua y líquidos).
2. Cuevas y subsuelo.
3. Terreno modificable: excavar y minar, con guardado y visible para todos.

### N · Herramienta de pruebas

1. Panel dentro del juego (decidido el 15 nov) para elegir preset, escribir o tirar una semilla, mover valores y generar, borrar o regenerar. Un plugin de Studio queda como opción para después.
2. Varios planetas generados a la vez, para compararlos.
3. Vista previa rápida del planeta entero a baja resolución antes del detalle. **(propuesta)**
4. Guardar la ficha como preset y copiar la semilla.
5. Mediciones en pantalla: tiempos, memoria, trozos y fps. **(propuesta)**
6. Ir a cada planeta con un clic. **(propuesta)**
7. Ficha técnica del planeta **(propuesta)**: porcentaje de agua, reparto de biomas, altura máxima y sitios para aterrizar.
8. Capas de depuración **(propuesta)**: biomas, pendientes, humedad, bordes de trozos y nivel de detalle.
9. Semillas favoritas y vetadas. **(propuesta)**

### O · Calidad y rendimiento

1. Solo PC.
2. Se mide por separado: tiempo de cuadro y sus picos · tiempo de generar, codificar, enviar y construir cada trozo · trozos pendientes y cancelados · memoria de datos, mallas e imágenes · tráfico por cliente · coste del servidor con jugadores en planetas distintos.
3. Prueba de semillas en lote **(propuesta)**: revisa muchas semillas solo en datos y marca las raras o rotas.
4. Validación de fichas con mensajes claros. **(propuesta)**
5. Prueba de que nada cambió **(propuesta)**: una semilla guardada sigue dando el mismo planeta después de cada actualización del generador.
6. Pruebas decisivas de 06: cruzar las esquinas de la Cube Sphere · volar hacia terreno sin cargar · dar la vuelta rápido · recentrar durante un encuentro · aterrizar junto a otro jugador · recorridos largos mirando si la memoria se estabiliza.

### P · Integración (al final)

1. Consultas para los otros sistemas: altura del suelo, «arriba» del planeta, bioma, temperatura, hora local, coordenada y nombre del planeta.
2. Contrato con vuelo, cámara, HUD e iluminación, escrito en 04.

## 5. Materiales, color, pasto y agua en la malla

Comprobado el 15 nov en «Planetas», en modo edición, con las piezas de prueba A a G.

- **El color es por vértice y no tiene límite.** Cada punto de la malla lleva su propio color: degradados, sombras y biomas salen de ahí.
- **El material es uno por pieza de malla.** Una pieza es un trozo del quadtree (un MeshPart). No se puede poner un material distinto a cada triángulo de la misma pieza.
- **El material PBR se aplica a la propia pieza**: su relieve fino se ve sobre el color de los vértices.
- **No hay tope global de materiales.** Sirven los 205 MaterialVariant del paquete, también los que no valían para el Terrain. El tope de 62 era del Terrain.
- **Varios materiales en la misma zona (decidido el 15 nov)**: una segunda capa de malla con el otro material, pegada encima, cuya transparencia va por vértice: opaca donde manda ese material, invisible donde manda el de abajo y a medias en la franja de paso (pieza E). Partir el trozo en piezas por material (pieza D) se descartó, porque el corte se ve en los triángulos.
- La transparencia por vértice solo se dibuja si la capa tiene algo de transparencia propia (0.02 en la prueba). Con 0 sale opaca entera.
- **Comprobado en trozos reales del planeta el 23 nov (4c.1, §8)**: horneada y con los faldones del trozo de abajo, la capa da el degradado suave y el relieve fino del material se ve sin coordenadas de textura; en los mismos puntos que el trozo de abajo no parpadea.
- La capa va solo donde hay un segundo material y solo cerca del jugador. Cada material extra es otra capa: lo razonable son 2 o 3 por zona. No proyecta sombra propia y puede dar problemas de orden con el agua.
- **Lejos**: un material por trozo, o ninguno, y solo color.
- **Desde la 4c.2 (23 nov)** cada trozo lleva, en todos los niveles, el material de lo que más ocupa en él (un bioma, la roca, la nieve, la playa o el fondo del mar), sacado de la lista de esa superficie en la ficha, con manchas de un segundo material; el color sigue saliendo de los puntos (§6 y §8). Los bordes entre materiales llegan con la segunda capa de la 4c.3.

**Pasto** (piezas F y G)

- El pasto nativo del Terrain no se puede poner sobre una malla. Se hace propio: briznas de triángulo alargado, generadas por parches con la función de altura.
- Cada brizna toma el color del suelo donde nace y se aclara hacia la punta. Nace según las reglas del terreno: nada en roca, arena baja ni nieve.
- Las dos caras de cada brizna llevan la normal hacia arriba, para que ninguna salga oscura.
- 4,948 briznas (9,896 triángulos) se generaron en 57 ms.
- **Viento**: la malla generada admite huesos. Con un hueso para las puntas y otro para las bases, mover el hueso de las puntas inclina todo el parche sin mover las bases (pieza G). Hay que crear en la pieza las instancias Bone con los mismos nombres que en la malla. Un hueso por parche, movido con una onda según la posición, da el viento. **(propuesta)**

**Agua y líquidos** (prueba del 15 nov, `Workspace.PlanetGen_WaterTest`, en modo edición)

- Mar de malla propia al nivel del mar: color y transparencia por profundidad, calculados con la misma función de altura. En la orilla es turquesa y casi transparente, y se ve la arena; mar adentro, azul oscuro. La orilla sale suave, sin línea dura.
- Refleja el cielo con `Reflectance` 0.2 sobre SmoothPlastic, y necesita `Transparency` 0.02 para que la transparencia por vértice se dibuje.
- Olas con 49 huesos (7 × 7) movidos con ondas; 967 triángulos, construido en 6 ms.
- Sin refracción, espuma ni salpicaduras: el fondo se ve a través de la transparencia, sin distorsión.
- Hay que hacer aparte: nadar, la vista bajo el agua (niebla y color al meter la cámara), que las naves floten con la misma fórmula de las olas y el daño de los líquidos peligrosos.
- Decidido el 15 nov: mar de malla propia, como la prueba. El agua del Terrain de Roblox queda como experimento para las fases finales: solo funcionaría si el mundo se gira para que el «arriba» del jugador sea el del mundo, porque el Terrain va alineado con el mundo; no está comprobado, el aspecto del agua es uno por place y quedaría una costura con el mar lejano de malla.
- Líquidos (decidido el 15 nov): agua (se nada), lava (brilla y quema), ácido o tóxico (daña el traje) y exóticos (colores raros, metano; efecto por decidir). Cada planeta lleva tipo, color de orilla y de fondo, transparencia, brillo, olas (altura y velocidad) y efecto al tocarlo **(propuesta)**.

## 6. Módulos (propuesta de 06, con tres añadidos de este chat)

| Módulo | Qué hace |
|---|---|
| `PlanetDefinition` | Ficha: semillas, parámetros y versiones |
| `PlanetPresets` (añadido) | Presets listos |
| `PlanetRandomizer` (añadido) | Planeta entero a partir de una semilla, con reglas de coherencia |
| `PlanetField` | Altura, color, pendiente y consultas del terreno |
| `CubeSphere` | Paso entre caras y direcciones |
| `ChunkAddress` | Identidad estable de cada trozo |
| `TerrainLOD` | Elegir, dividir y unir trozos del quadtree |
| `ChunkScheduler` | Prioridades, cancelación y presupuesto de construcción |
| `ChunkGenerator` | Datos de cada trozo |
| `ChunkCodec` | Empaquetado, cuantización y compresión |
| `ChunkCache` | Reutilizar y retirar datos |
| `MeshBuilder` | Construir, dejar en forma final y liberar mallas |
| `SurfaceController` | Movimiento y contacto del personaje |
| `CoordinateFrames` | Marcos de referencia y recentrado |
| `EntityReplication` | Estados relativos de jugadores y naves |
| `PlanetProxyRenderer` | Planetas lejanos y transición |
| `GalaxyRenderer` | Cielo de estrellas |
| `PlanetLab` (añadido) | Herramienta de pruebas |
| `TerrainEdits` | Terreno modificable (fases finales) |

Regla de integración de 06: cambiar de origen no regenera el planeta, cambiar de detalle no cambia su identidad y mover la cámara no modifica el estado del universo.

**Código hecho en la Fase 1 (15 nov)**

Compartido, en `ReplicatedStorage.Starwake.Planets` (lo pueden usar el servidor y el jugador; sin instancias salvo `MeshBuilder`):

| Módulo | Qué hace |
|---|---|
| `Seeds` | Semilla de 32 bits a partir de un número o de cualquier texto; semillas derivadas por uso (murmur3 y FNV-1a, solo con enteros exactos) |
| `PlanetDefinition` | Ficha inmutable: versión del generador (1), semilla, radio, centro, detalle (nivel y celdas por trozo) y las 8 capas de altura sacadas de la semilla. La identidad es versión + semilla + radio |
| `CubeSphere` | Cube Sphere equiangular sobre una red de enteros: un punto de un borde o una esquina tiene los mismos enteros desde cualquier cara, y la tangente se calcula con sumas y productos, así que las seis caras cierran sin hueco en cualquier equipo |
| `PlanetField` | Altura por dirección (relieve provisional de la fase 1: 8 octavas de ruido, 5 % del radio) y color de prueba por altura |
| `ChunkAddress` | Identidad del trozo: cara, nivel, columna y fila (`cara/nivel/x/y`) |
| `ChunkGenerator` | Datos de un trozo: posiciones respecto a su origen, normales (con un anillo de puntos que pasa a la cara vecina, así los bordes comparten normal), alturas, puntos de borde y tamaño |
| `MeshBuilder` | Malla con normales y color por vértice, horneada, y su pieza; rechaza los trozos de más de 2,048 studs |
| `PlanetChecks` | Huella del planeta (alturas en 4,096 direcciones fijas), huella de la superficie y prueba de bordes |

Del jugador, en `StarterPlayerScripts.Starwake.Planets`: `PlanetBuilder` (arma el planeta trozo a trozo en `Workspace.PlanetLab`, solo en ese jugador; cancela, borra y comprueba), `PlanetLab` (panel F6) y el LocalScript `PlanetsClient` que lo arranca.

**Código hecho en la Fase 2 (16 nov)**

| Módulo | Dónde | Qué hace |
|---|---|---|
| `ChunkCache` | Compartido | Guarda los datos de los trozos ya calculados, con tope de memoria (32 MB por defecto). La clave lleva versión, semilla, radio y celdas, así que no se mezclan planetas. Retira primero lo que hace más que no se usa |
| `MeshBudget` | Jugador | Gestor del presupuesto: tope de 500,000 triángulos horneados y como mucho 2 mallas vivas (Roblox deja 8). Se reserva antes de armar y se devuelve al liberar. Cuenta las veces que Roblox devolvió vacío |
| `ChunkScheduler` | Jugador | Cola con prioridad (primero lo más cercano) y cancelación, en dos etapas a la vez: preparar (datos y malla, con tope de 6 ms de Lua por cuadro) y hornear (horneado y pieza, de a uno). Si el presupuesto está lleno, la cola espera; si Roblox devuelve vacío, el trozo vuelve a la cola y se reintenta a los 0.25 s. Un trozo cancelado mientras se prepara u hornea se descarta y devuelve su espacio |
| `ChunkStreamer` | Jugador | Recibe la lista de trozos que deben verse: pide los que faltan, cambia la prioridad de los que esperan, cancela los que ya no hacen falta y libera las piezas que sobran (las destruye y devuelve sus triángulos) |
| `PlanetRuntime` | Jugador | Lo compartido: una caché, una cola (una sola fila de horneado para todo), la carpeta local y la lectura de memoria |
| `RouteTest` | Jugador | La prueba «Recorrido» |

`PlanetBuilder` arma ahora el planeta entero a través del streamer, y suma la prueba «Ciclos». `MeshBuilder` separa el paso de colocar la pieza (`placePart`).

Panel F6, sección Fase 2: **Ciclos** (3, 5 o 10 vueltas: arma el planeta entero con el radio y detalle elegidos, mide la memoria, lo borra, espera 2 s y vuelve a medir) y **Recorrido** (250, 500 o 1,000 studs/s: un punto da la vuelta al planeta por un círculo máximo; cuatro veces por segundo se piden los trozos a menos de 1,600 studs, con trozos de unos 400 studs y 32 × 32 celdas, y la cámara lo sigue; la rueda acerca o aleja). Cada prueba termina con un informe en un cuadro que se selecciona y se copia con Ctrl + C, y que también sale en la consola (F9).

**Código hecho en la Fase 3 (16 nov)**

| Módulo | Dónde | Qué hace |
|---|---|---|
| `TerrainLOD` (nuevo) | Jugador | Quadtree de un planeta. El nivel más grueso es el primero cuyos trozos caben en el límite de 2,048 studs (2 con radio 4,000, 4 con 10,000 y 5 con 22,000); el más fino, el de celdas de unos 2 studs (7, 8 y 9). Lejos, los trozos del nivel más grueso usan 4, 8 o 16 celdas por lado en vez de 32: cada paso funciona como un nivel más, con un solo hijo, y sus puntos son parte de la red completa, así que la superficie y los bordes son los mismos. Divide y une con dos distancias (con «Media», a 2 y 2.5 veces el tamaño). El cambio avanza un paso cada vez y por grupos enteros: un trozo se cambia por sus hijos cuando están todos armados, y los hijos vuelven a su padre cuando él está armado; el cambio se hace en un solo cuadro con `LocalTransparencyModifier`. Orden de armado: primero lo que no tiene nada en pantalla (de grueso a fino), después las divisiones (lo más cercano a donde estará la cámara en 1 s) y al final las uniones. Las divisiones solo llenan el presupuesto hasta el 85 %; el resto queda para tapar huecos y unir. Los trozos gruesos van en grupos de 8 × 8 y un grupo tras el horizonte no se recorre. Se actualiza cada 0.15 s. Trae «Comprobar» (huecos, solapes y saltos entre niveles frente a los faldones) e informe al parar |
| `ChunkGenerator` | Compartido | Normales con paso fijo (1/2048 rad), iguales en todos los niveles; ya no usa el anillo de puntos de la Fase 1. Guarda el tamaño de celda |
| `MeshBuilder` | Compartido | Faldones: una tira que baja desde los cuatro bordes, de una celda de hondo, con las normales y los colores del borde. Color «Nivel» |
| `PlanetDefinition` | Compartido | `withCells`: el mismo planeta con otro número de celdas por trozo |
| `MeshBudget` | Jugador | Tope de 1,000,000 triángulos. Cada pedido puede limitarse a una parte del presupuesto |
| `ChunkScheduler` | Jugador | Toma el pedido más urgente que cabe en el presupuesto, así uno lejano que espera no frena a uno cercano. Acorta el faldón si un trozo grueso pasaría del límite de 2,048 studs. Avisa en la consola de cada paso lento (`[Planets] slow call`: más de 50 ms de Lua, o más de 1 s esperando el horneado o la pieza; diagnóstico temporal) |

Cambios de la Fase 3 contra los cuelgues (16 nov, aprobados por Miguel):

- `PlanetRuntime`: la carpeta de las piezas va dentro de `Workspace.CurrentCamera` (se dibujan igual, pero Roblox no les calcula física); si la cámara cambia, la carpeta se muda. También avisa de destrucciones lentas.
- `TerrainLOD`, horizonte con la altura real: al crear el planeta mide el suelo en 2,048 direcciones (más un 10 % de margen) y usa como esfera que tapa la de radio + suelo más bajo; cada trozo usa su propia altura máxima, que guarda al armarse (o la de su padre más un 5 % del relieve, o el suelo más alto). Antes se usaba el relieve máximo teórico para todo.
- `TerrainLOD`, **tope de 600 trozos vivos** (`MAX_ALIVE`): si se quieren más, se ordenan por distancia y los más lejanos no se dibujan. El panel lo muestra en vivo («tope de 600 trozos: N lejanos sin dibujar, más allá de X studs») y en el informe.

**Fase 3b: anillo sellado y piezas guardadas** (21 nov, aprobado por Miguel; guardado y publicado)

| Módulo | Dónde | Qué cambia |
|---|---|---|
| `SealedRing` (nuevo) | Jugador | Grupo fijo de mallas selladas (hasta `MAX_SLOTS` = 32), cada una con su pieza, en la carpeta `SealedRing` dentro de la carpeta del planeta. Se hacen una vez por partida desde una plantilla horneada, después de guardar sitio para las 2 mallas vivas del horneado (en Studio caben **25**). Un trozo que consigue hueco se escribe en una malla sellada en vez de hornearse; al soltarlo se oculta la pieza y el hueco queda libre (nunca se destruye) |
| `MeshBuilder` | Compartido | Las mallas de los trozos y la plantilla salen de la misma función (`fillMesh`), así tienen los mismos triángulos. Nuevas: `buildTemplate`, `mapSealed` (averigua qué punto, normal y color de la copia sellada es cada uno; tras hornear, los puntos del faldón tienen su propia normal y color) y `writeSealed` |
| `ChunkScheduler` | Jugador | Un pedido puede preferir el anillo (`preferRing`): si al prepararlo hay hueco, se escribe en él (sin malla viva, sin horneado y sin gastar el tope de triángulos horneados); si no, se hornea como siempre. Cuenta las escrituras |
| `PlanetRuntime` | Jugador | Hace el anillo al cargar. Una pieza del anillo que llega a la cola de liberación vuelve al anillo en vez de destruirse |
| `TerrainLOD` | Jugador | Los trozos del nivel más fino piden el anillo (`USE_SEALED_RING` = true; en false se hornea todo, para comparar). Cuenta lo armado por nivel, horneado o en el anillo |
| `PlanetLab` | Jugador | Línea nueva en vivo: «Horneados N (X por minuto) · anillo sellado: U de S en uso · R reescrituras · guardadas G ocultas · reutilizadas · soltadas»; en el informe, eso y «Armados por nivel» |
| `TerrainLOD`, piezas guardadas | Jugador | Una pieza horneada que ya no hace falta se guarda oculta en vez de destruirse (`KEEP_HIDDEN` = true), así se reusa sin hornear si vuelve a hacer falta: el padre cuando sus hijos se unen, los hijos si la cámara vuelve, lo que quedó tras el horizonte. Las guardadas pueden ocupar hasta el 25 % del tope de triángulos (`KEEP_SHARE`); se sueltan primero las más viejas, y todas las que haga falta si las divisiones o los huecos esperan sitio. Las del anillo no se guardan (su hueco vale más libre) |

Panel F6, sección Quadtree (Fase 3): distancia de cambio (Corta ×1.5, Media ×2, Larga ×3), altura del sobrevuelo (Suelo · 20, Baja · 300 y Alta · 3,000 studs), Quadtree / Parar quadtree, Comprobar quadtree y Sobrevuelo (la cámara da la vuelta al planeta a la velocidad elegida en la sección de la Fase 2). En vivo muestra los trozos y triángulos por nivel, lo que se está armando, las zonas sin dibujar, el detalle frenado por el tope, los cambios por segundo, el cuadro más lento, los nodos del árbol y lo que tarda cada actualización. El color «Nivel» da un tono por nivel. Al parar sale el informe, como en las otras pruebas.

Panel F6 (Fase 1): semilla (número o texto, y «Aleatoria»), radio (4,000 · 10,000 · 22,000), detalle (4 × 4, 8 × 8, 16 × 16 o 32 × 32 trozos por cara; al elegir el radio se pone el mínimo que cabe, y avisa si se elige uno más grueso), color (altura o trozos, este último con un tono por cara y los trozos en damero), atmósfera (con o sin, solo en la pantalla de quien prueba), Generar, Borrar, Ver planeta (vista en órbita: clic derecho y arrastrar para girar, rueda para acercar) y Comprobar (bordes, repetición y misma semilla). Con el panel abierto el mouse queda libre. «Ver planeta» usa el atributo `FreecamActive` del jugador, la señal con la que la cámara de hombro y el vuelo ya ceden la cámara (aprobado el 15 nov).

**Fase 4a.1: ficha v2, continentes, ficha del planeta, faldones a la medida y cálculo en paralelo** (22 nov, aprobado por Miguel; guardado en el place)

| Módulo | Dónde | Qué cambia |
|---|---|---|
| `Relief` (nuevo) | Compartido | Ajustes del relieve de la ficha (`SETTINGS`: rango, valor por defecto, paso y decimales), capas de ruido sacadas de la semilla (cada capa con su propia semilla), forma (`sample`, `profile`, `combine`) y calibración del mar (`calibrate`: mide 4,096 direcciones y elige el corte de la costa que deja bajo el mar el porcentaje pedido). Límite suave: la altura nunca pasa de ± la altura del relieve |
| `PlanetDefinition` | Compartido | Generador **v2**. La ficha lleva `relief` (los 8 ajustes), `reliefHeight` (% del radio), `layers`, `seaThreshold`, `seaMeasured` e `identity` (versión, semilla, radio y relieve en un texto). Nueva `paramsOf`; `samePlanet` compara `identity` |
| `PlanetField` | Compartido | Altura con `Relief`. Color de prueba: azules que se oscurecen con la profundidad bajo el mar y la rampa de antes contada desde la costa |
| `ChunkCache` | Compartido | La clave lleva `identity`: cambiar un ajuste nunca reusa datos viejos. Nueva `has` |
| `ChunkGenerator` | Compartido | Cada trozo guarda `stepOne` y `stepTwo`: el salto de su borde frente a un vecino uno y dos niveles más grueso |
| `MeshBuilder` | Compartido | Nueva `skirtFor`: faldón = el mayor entre el pedido y el salto de dos niveles × 1.1 (`SKIRT_STEP_MARGIN`) |
| `PlanetChecks` | Compartido | Solo el comentario (la huella depende de `identity`) |
| `LabUi` (nuevo) | Jugador | Paleta, fuentes, formato de números (con `parseNumber`, que acepta «2,5» y «1,234.5») y botones; lo comparten el panel y la ficha |
| `PlanetSheet` (nuevo) | Jugador | Ventana «Ficha del planeta», a la izquierda del panel: grupo «Relieve» plegable con los 8 ajustes (− / + con pasos fijos y casilla para escribir), nota en studs según el radio, «Aplicar» y «Valores por defecto». Un valor distinto del que está en uso se ve en amarillo |
| `PlanetLab` | Jugador | Usa `LabUi` y `PlanetSheet`. Generar, Quadtree, Sobrevuelo, Ciclos y Recorrido toman los valores de la ficha al empezar. «Aplicar» rehace lo que esté en marcha (el quadtree se cambia en el mismo cuadro, así un sobrevuelo sigue). Cabeceras e informes con el relieve y la línea de los hilos de cálculo |
| `TerrainLOD` | Jugador | La comprobación usa el faldón real y dice qué trozo es cada zona sin dibujar (hasta 3) |
| `ChunkWorkers` (nuevo) y `Workers.ChunkWorkerTemplate` (Actor con el LocalScript `ChunkWorker`, apagado) | Jugador | Hace 4 copias de la plantilla (`WORKER_COUNT`), que calculan los datos de los trozos fuera del hilo principal con el mismo código y los devuelven por un BindableEvent. Hasta 12 trabajos a la vez; uno sin respuesta en 5 s cuenta como perdido |
| `ChunkScheduler` | Jugador | Etapa 0: los 8 pedidos más urgentes que se podrían armar ya (`DATA_AHEAD`) piden sus datos a los hilos, y un trozo se prepara solo cuando sus datos están en la caché. Sin hilos listos, o tras un fallo, se calcula en el hilo principal como antes. El faldón sale de `skirtFor` |
| `PlanetRuntime` | Jugador | Arranca los hilos al cargar |
| `RouteTest`, `PlanetBuilder` | Jugador | Usan el relieve de la ficha (`RouteTest.start` lo recibe; la comprobación del planeta entero rehace la ficha con `paramsOf`) |

**Fase 4a.2: montañas con crestas** (22 nov, aprobado por Miguel; guardado en el place)

| Módulo | Dónde | Qué cambia |
|---|---|---|
| `Relief` | Compartido | 5 ajustes nuevos: `mountainHeight` (0.5), `mountainCoverage` (35 %), `mountainScale` (2.5), `sharpness` (0.6) y `mountainInland` (1). Capas nuevas: `ranges`, una máscara de 2 octavas sobre la misma dirección deformada que los continentes, y `ridges`, 5 octavas de ruido de crestas multifractal: cada octava pesa según la anterior, y la potencia de la cresta es 1 + 2 × agudeza. El valor de las crestas se reparte de 0 a 1 entre sus percentiles 5 y 99.5, medidos para cada agudeza. Las montañas empiezan a `mountainInland` × plataforma de la costa y suben a lo largo de una plataforma más (las faldas); el borde de la cordillera es suave. Nueva `evaluate`, que no calcula nada de montaña donde no hay cordillera; `calibrate` devuelve además el corte de la máscara que da la parte de tierra pedida (y el mar medido con montañas). Nueva `limit`, el tope suave |
| `PlanetDefinition` | Compartido | Campo nuevo `rangeThreshold`; los ajustes nuevos forman parte de `identity` |
| `PlanetField` | Compartido | La altura sale de `Relief.evaluate` |
| `PlanetSheet` | Jugador | Subtítulo «MONTAÑAS» con los 5 ajustes; la nota dice hasta dónde llegan las cumbres. La barra de desplazamiento va en el margen derecho, sin hueco propio (con hueco, Roblox medía las ayudas largas con un ancho y las dibujaba con otro, y se montaban sobre la fila siguiente) |
| `PlanetLab` | Jugador | El informe lleva los ajustes de montañas |

**Fase 4a.3: colinas, mesetas en escalones y dunas** (22 nov, aprobado por Miguel; guardado en el place)

| Módulo | Dónde | Qué cambia |
|---|---|---|
| `Relief` | Compartido | 10 ajustes nuevos: `hillHeight` (0.08), `hillCoverage` (40 %), `hillScale` (6), `plateauHeight` (0.12), `plateauCoverage` (15 %), `plateauScale` (4), `plateauSteps` (3), `duneHeight` (10 studs), `duneSpacing` (120 studs) y `duneCoverage` (10 %). Cada forma tiene su máscara de zonas (2 octavas) y su forma, y solo se calcula dentro de su zona y en tierra. **Colinas**: 3 octavas suaves que alcanzan toda su altura a una plataforma de la costa. **Mesetas**: el ruido de meseta se corta en escalones (`terrace`) con escalones cortos y redondeados (12 % de cada banda, unos 50°); sin escalones, una cima plana con borde empinado. La zona encoge las mesetas hacia su borde en vez de bajarlas, y acaban un poco antes de la playa. **Dunas**: van en studs (por eso `buildLayers` recibe el radio). Las crestas siguen el ángulo desde un eje de viento sacado de la semilla, así la separación es igual en todo el planeta; el ruido las tuerce y cambia su altura, y cada una tiene un lado largo suave y otro corto empinado (25 %). Mesetas y dunas no salen dentro de las cordilleras. Nuevo tipo `Thresholds` (costa y cortes de las 4 zonas); `calibrate` los mide todos, vuelve a buscar la costa con las formas puestas y devuelve el mar medido; `evaluate` recibe los `Thresholds` |
| `PlanetDefinition` | Compartido | Campo nuevo `thresholds`; se quita `rangeThreshold`; `buildLayers` recibe el radio |
| `PlanetField` | Compartido | `Relief.evaluate` con `definition.thresholds` |
| `PlanetSheet` | Jugador | Subtítulos «COLINAS», «MESETAS» y «DUNAS» con sus 10 ajustes; la nota dice el tamaño de cada forma en studs |
| `PlanetLab` | Jugador | El informe lleva los ajustes de colinas, mesetas y dunas |

**Fase 4a.4: cráteres y cañones** (22 nov, aprobado por Miguel; guardado en el place)

| Módulo | Dónde | Qué cambia |
|---|---|---|
| `Relief` | Compartido | 9 ajustes nuevos: `craterDensity` (0.15), `craterMax` (1,500 studs), `craterMin` (60 studs), `craterDepth` (0.15 del diámetro), `canyonDepth` (0.15 del relieve), `canyonCoverage` (20 %), `canyonScale` (5), `canyonWidth` (0.06) y `canyonSteps` (2). **Cráteres**, en todo el planeta (tierra y fondo del mar) y en studs, iguales en cualquier radio: 3 tamaños repartidos entre el menor y el mayor diámetro, cada uno en 2 redes de celdas de igual ángulo sobre las 6 caras del cubo (la segunda movida media celda), 6 redes en total. Una celda tiene cráter si su número sacado de la semilla cae bajo la densidad; el centro va al azar y el cráter solo se pone si cabe entero, borde incluido, en su celda (`CRATER_FILL` 0.3: el mayor de un tamaño ocupa el 30 % de la celda). Así cada punto solo mira su celda en cada red y los trozos siempre coinciden. Forma: cuenco con borde levantado (`RIM_WIDTH` 0.35, `RIM_SHARE` 0.22); los pequeños tienen la hondura pedida y, cuanto más grandes, menos hondos (hasta la mitad), con fondo plano más ancho (hasta 45 % del radio) y pico central (35 % de la hondura). Los que se solapan se suman. Si un cráter no cabe en el radio, se achica (como mucho 0.3 π × radio de diámetro). Cada red recuerda la última celda que calculó (`lastCells`, una memoria por hilo, débil): solo acelera, nunca cambia el resultado. **Cañones**: zonas con su máscara; los cauces van donde un ruido de 2 octavas pasa por 0, con fondo plano (30 % del ancho) y paredes en escalones (la misma función `terrace` que las mesetas, que ahora recibe la parte de la banda que ocupa el escalón: 12 % en las mesetas, `TERRACE_EDGE`, y 40 % en los cañones, `CANYON_TERRACE_EDGE`; 0 escalones = paredes lisas). Empiezan tierra adentro y el corte nunca deja el fondo a menos de `CANYON_DRY` (0.02 del relieve) sobre el mar, así nunca se inundan ni mueven la costa. `evaluate`: perfil + relieve suave; en tierra, formas y luego el corte del cañón; al final se suman los cráteres y el tope suave. `calibrate`: los cráteres de cada dirección cuentan en la costa y en qué es tierra, la segunda pasada de la costa incluye los cañones, nuevo corte `Thresholds.canyons`, y el mar medido es la misma suma que `evaluate` |
| `PlanetDefinition` | Compartido | Solo el comentario (los ajustes nuevos forman parte de `identity`) |
| `PlanetSheet` | Jugador | Subtítulos «CRÁTERES» y «CAÑONES» con sus 9 ajustes; la nota dice la hondura de los cañones y el diámetro y la hondura de los cráteres, y avisa si con ese radio no caben los más grandes |
| `PlanetLab` | Jugador | El informe lleva los ajustes de cráteres y cañones |

**Fase 4b.1: clima** (22 nov, aprobado por Miguel; en Studio, sin guardar: lo guarda Miguel)

| Módulo | Dónde | Qué cambia |
|---|---|---|
| `Climate` (nuevo) | Compartido | 10 ajustes (`SETTINGS`): `temperatureMean` (15 °C, de −200 a 500), `equatorPole` (50 °C), `altitudeCooling` (30 °C), `temperatureNoise` (4 °C), `humidityMean` (50 %), `seaMoisture` (0.4), `seaReach` (1.5 anchos de plataforma), `latitudeBands` (0.5), `humidityNoise` (15 %) y `climateScale` (3). Con `sanitize`, `defaults`, `get`, `toValues`, `key` y `extremes` (°C del ecuador y de los polos a nivel del mar). `build` saca de la semilla el **eje de los polos** (`climate/axis`, repartido por la esfera) y los ruidos (2 octavas cada uno, `climate/temperature` y `climate/humidity`), y **calibra la base de la humedad**: mide las 4,096 direcciones de la costa con el relieve terminado y busca por bisección la base que deja la media de la tierra en `humidityMean`. `at` da la temperatura y la humedad de un punto. **Temperatura** = media + `equatorPole` × (1/3 − sen² de la latitud) (el término da 0 de media en la esfera: ecuador media + 1/3, polos media − 2/3) − `altitudeCooling` × altura en unidades de relieve (bajo el mar cuenta 0) + ruido (`temperatureNoise` × 2 × ruido). **Humedad** = base + `seaMoisture` × mar + `latitudeBands` × 0.5 × cos(6 × latitud) + ruido, entre 0 y 1; el mar es 1 en el agua y 1 / (1 + (e / (`seaReach` × plataforma))²) en tierra (a `seaReach` anchos de la costa, la mitad); el coseno sale de un polinomio del cos² de la latitud. Solo aritmética y `math.noise`, sin exp ni trigonometría al calcular un punto |
| `Relief` | Compartido | Nueva `evaluateWithCoast`: la altura y el valor continental «e» del punto (para la distancia al mar); `evaluate` la usa y devuelve solo la altura |
| `PlanetDefinition` | Compartido | Campos `climate`, `climateLayers` y `humidityMeasured`; `Params.climate`; la identidad lleva también `Climate.key` (versión:semilla:radio:relieve:clima); `paramsOf` lleva el clima |
| `PlanetField` | Compartido | Nueva `sampleAt`: punto, altura, temperatura y humedad. Colores de depuración `temperatureColor` (escala fija de −50 a +50 °C: azul oscuro, azul claro, blanco en 0 °C, amarillo, naranja y rojo) y `humidityColor` (marrón seco, arena, verde oliva, verde y verde azulado); bajo el mar, los mismos colores al 60 % |
| `ChunkGenerator` | Compartido | Cada trozo guarda `temperatures` y `humidities` (f32 por punto), calculados una vez por punto (las normales no los necesitan) |
| `ChunkCache` | Compartido | Cuenta los dos búferes nuevos (unos 8.7 KB más por trozo de 32 × 32) |
| `MeshBuilder` | Compartido | `ColorMode` suma `"temperature"` y `"humidity"`; el color del punto se lee de sus búferes (también al escribir en el anillo sellado) |
| `PlanetSheet` | Jugador | Grupo nuevo «CLIMA» con los 10 ajustes, subtítulos «TEMPERATURA», «HUMEDAD» y «LAS DOS», y una nota con los °C del ecuador y los polos y el frío de lo más alto del relieve. Una sola tabla de valores para el relieve y el clima (sus claves no se repiten). La API pasa a `values()` y `take()`, que dan `{relief, climate}` |
| `PlanetLab` | Jugador | COLOR en dos filas que funcionan como una sola elección: «Altura», «Trozos», «Nivel» y, debajo, «Temperatura» y «Humedad». El planeta, el quadtree y el recorrido toman el relieve y el clima de la ficha. Línea «Clima: …» en los tres informes |
| `RouteTest` | Jugador | `start(seed, radius, relief, climate, mode, speed, onUpdate)` |

**Fase 4b.2: biomas y color** (22 nov, aprobado por Miguel; en Studio, sin guardar: lo guarda Miguel)

| Módulo | Dónde | Qué cambia |
|---|---|---|
| `Biomes` (nuevo) | Compartido | 24 ajustes (`SETTINGS`): 6 límites (`iceLimit` −12 °C, `tundraLimit` −3, `coldLimit` 7, `warmLimit` 20, `dryLimit` 30 %, `wetLimit` 55 %), `temperatureBlend` (4 °C), `humidityBlend` (8 %), `irregularity` (0.5), `rockStart` (30°), `rockFull` (45°), `colorVariation` (6 %) y 12 colores (los 9 biomas, `rockColor`, `sandColor` y `mudColor`, como números 0xRRGGBB). `LIST` (los 9 biomas con su nombre; el índice es el id que guarda cada punto, 0 = fondo del mar), `COLOR_KEYS`, `colorCode` y `parseColorCode`. `build` saca de la semilla los ruidos de los bordes (3 octavas, frecuencia 6) y de la variación (2 octavas, una mancha cada 300 studs, igual en cualquier radio), y prepara la paleta y los cosenos de la roca. **Elección**: cinco bandas de temperatura y tres de humedad, cada límite con un paso suave del ancho pedido y centrado en él, encadenados para que los pesos de los 9 biomas sumen siempre 1; antes, un ruido mueve un poco la temperatura y la humedad del punto (`irregularity` × ancho del paso). En la banda fría, Taiga o Estepa fría; en la templada, Estepa fría, Pradera o Bosque templado; en la cálida, Desierto, Sabana o Selva. `weights` da los 9 pesos; `desertShare`, la parte de Desierto y Estepa fría (donde salen las dunas); `colorAt`, el color y el bioma principal (el de más peso): la mezcla de colores por peso, o bajo el mar arena hasta el 4 % de la hondura del fondo y lodo desde el 30 %; encima, roca según la pendiente (paso suave entre los cosenos de `rockStart` y `rockFull`) y la variación clara y oscura |
| `Relief` | Compartido | Nueva `evaluateParts`: la altura sin dunas (antes del tope suave), las dunas aparte y «e». `evaluateWithCoast` y la calibración del mar suman todas las dunas (son pocos studs). Los cañones cortan ahora el suelo sin dunas |
| `Climate` | Compartido | `build` devuelve también las direcciones de tierra que midió (5 números cada una), para medir los biomas |
| `PlanetDefinition` | Compartido | Campos `biomes`, `biomeLayers` y `biomeShares` (parte de la tierra de cada bioma, medida en las mismas direcciones que la humedad); `Params.biomes`; la identidad lleva `Biomes.key`; `paramsOf` lleva los biomas |
| `PlanetField` | Compartido | La superficie es `limit(base + dunas × parte seca)`: donde hay dunas se calcula el clima del suelo sin ellas y la parte de Desierto y Estepa fría; donde no hay, cuesta lo de antes. `heightAt`, `surfaceAt` y `sampleAt` usan la misma función, así las normales y los bordes coinciden |
| `ChunkGenerator` | Compartido | Cada trozo guarda `colors` (r, g, b en u8 por punto) y `biomes` (bioma principal en u8 por punto), calculados en los hilos con el clima, la altura y la pendiente (la normal del punto) |
| `ChunkCache` | Compartido | Cuenta los dos búferes nuevos (unos 4.4 KB más por trozo de 32 × 32) |
| `MeshBuilder` | Compartido | `ColorMode` suma `"biomes"`: el color sale del búfer `colors` del trozo |
| `PlanetSheet` | Jugador | Grupo nuevo «BIOMAS» con subtítulos «LÍMITES», «PASO ENTRE BIOMAS», «ROCA Y VARIACIÓN», «COLORES» y «FONDO DEL MAR». Los colores van en una casilla con el código (acepta «7A9A50» y «#7A9A50») y una muestra en lugar de − / +; solo el primero lleva ayuda. `Choice` suma `biomes`. La ayuda de «Dunas» dice que solo salen en Desierto y Estepa fría |
| `PlanetLab` | Jugador | COLOR: «Biomas», «Altura», «Trozos» y «Nivel», y debajo «Temperatura» y «Humedad»; «Biomas» es el de inicio. Línea «Biomas: …» en los tres informes, con los límites, los colores y la parte de la tierra de cada bioma |
| `RouteTest` | Jugador | `start(seed, radius, settings, mode, speed, onUpdate)`: `settings` lleva `relief`, `climate` y `biomes` |

**Fase 4b.3: nieve, playas y sombras** (22 nov, aprobado por Miguel; guardado en el place. El largo fijo de las sombras, del 23 nov, está en Studio sin guardar)

| Módulo | Dónde | Qué cambia |
|---|---|---|
| `Biomes` | Compartido | 10 ajustes nuevos (34 en total): `snowLimit` (−5 °C), `snowBlend` (4 °C), `snowSlope` (40°), `snowColor` (F2F5F8), `beachHeight` (6 studs), `beachSlope` (15°), `beachColor` (D9C79B), `hollowShade` (30 %), `ridgeLight` (15 %) y `shadeSensitivity` (4); `snowColor` y `beachColor` entran en `COLOR_KEYS`. Constante `SHADE_LENGTH` = 49 studs (23 nov). `build` prepara los colores y los cosenos de las pendientes de la nieve y de la playa (5° de paso a cada lado del límite). `colorAt` recibe también la altura en studs, y el orden es: biomas o fondo del mar, **playa** (en tierra: del todo hasta el 60 % de `beachHeight` y nada desde ella, solo en suelo más suave que `beachSlope`), roca, **nieve** (en tierra: `1 − paso(T, snowLimit, snowBlend)`, solo en laderas más suaves que `snowSlope`) y variación. Nueva `shade(settings, c)`: en una hondonada (c > 0), `1 − hollowShade × min(c × sensibilidad, 1)`; en una cresta, `1 + ridgeLight × min(−c × sensibilidad, 1)` |
| `ChunkGenerator` | Compartido | La primera pasada guarda los colores sin redondear y las alturas en una rejilla con una fila más alrededor. Nueva `shadeColors` (segunda pasada): calcula esa fila de fuera con `CubeSphere.latticePoint`, `CubeSphere.wrap` (un paso fuera de una cara cae en la cara vecina) y `PlanetField.heightAt` (4 × 33 alturas más por trozo de 32 × 32); curvatura = (media de los 4 vecinos − altura) × `SHADE_LENGTH` / tamaño de celda² (desde el 23 nov; antes, / tamaño de celda), sumando por parejas (izquierda + derecha) + (abajo + arriba) para que cualquier cara dé los mismos bits; en las 8 esquinas del cubo, los 3 vecinos que hay, ordenados antes de sumar. Luego aplica `Biomes.shade` y pasa el color a u8. Con la sensibilidad a 0 (o los dos porcentajes a 0) no calcula la fila de fuera |
| `PlanetSheet` | Jugador | En «BIOMAS», subtítulos «NIEVE», «PLAYAS» y «SOMBRAS» con sus 10 ajustes y las dos muestras de color nuevas; la descripción del grupo nombra la nieve, las playas y las sombras. La ayuda de «Sensibilidad» dice desde el 23 nov «Igual de cerca y de lejos» |
| `PlanetLab` | Jugador | La línea «Biomas: …» suma la nieve, las playas, las sombras y los dos colores nuevos. **Arreglo**: las líneas «Clima: …» y «Biomas: …» de la 4b.1 y la 4b.2 no salían en los informes (las funciones estaban escritas, pero no se llamaban); ahora van en los tres |

**Fase 4c.2: material principal por trozo** (23 nov, aprobado por Miguel; en Studio, sin guardar: lo guarda Miguel)

| Módulo | Dónde | Qué cambia |
|---|---|---|
| `Materials` (nuevo) | Compartido | **14 superficies** (`SURFACES`, en orden de id): los 9 biomas con los ids de `Biomes.LIST`, roca 10, nieve 11, playa 12, arena del fondo 13 y lodo del fondo 14 (`ROCK`, `SNOW`, `BEACH`, `SAND`, `MUD`, `COUNT`). Cada una tiene una lista por defecto, con los nombres separados por comas (hasta `MAX_LIST` = 6). **Listas por defecto** (nombres cortos; en el código van completos, `03_NNN_…`): Hielo Ice003, Ice004, Snow006 · Tundra Ground009, Moss004, Gravel020 · Taiga Moss004, Moss003, Grass003 · Estepa fría Ground047, Ground009, Gravel024 · Pradera Grass001, Grass005, Grass004 · Bosque templado Moss003, Grass008, Moss004 · Desierto Ground080, Ground096B, Ground110 · Sabana Ground048, Grass003, Ground097 · Selva Grass008, Moss003, Grass005 · Roca Rock002, Rock020, Rock027, Rock043S · Nieve Snow003, Snow009A, Snow010A · Playa Ground096B, Ground080, Ground003 · Arena del fondo Ground003, Gravel009, Ground098 · Lodo del fondo Ground054, Ground068, Ground112. 2 ajustes (`SETTINGS`): `patchSize` (300 studs, de 50 a 5,000, paso 50) y `patchShare` (30 %, de 0 a 100, paso 5); la clave de cada lista es `<superficie>Materials` (`listKey`). `build(seed, settings, radius)` saca de la semilla, para cada superficie, el **principal** (pesos n, n − 1… 1 según el puesto), el **de las manchas** (otro de la misma lista, elegido igual) y la **baldosa de cada uno** (5, 10 o 20 studs, pesos 1, 2, 1), y el ruido de las manchas (2 octavas, frecuencia radio / `patchSize`, así su tamaño en studs es igual en cualquier radio); el corte se mide en 4,096 direcciones (Fibonacci) para que las manchas cubran `patchShare` %. `patchWeight` da la parte de mancha de un punto (paso suave `PATCH_BLEND` 0.05). `resolve` busca en `MaterialService` (con caché): el nombre con su baldosa, el mismo con la de 10, los siguientes de la lista y, al final, `SmoothPlastic`. Además `forChunk`, `lookup` (nombre corto o completo, sin distinguir mayúsculas), `names`, `shortName`, `sanitize`, `defaults`, `toValues`, `key` y `clearCache`. Todo es dato puro, igual en el servidor, en cada jugador y en cada hilo; solo `resolve` mira el place |
| `Biomes` | Compartido | `colorAt` recibe una tabla `surfaces` (opcional) y la llena con la parte de cada una de las 14 superficies en el punto: arena y lodo bajo el mar, los pesos de los biomas en tierra, y la playa, la roca y la nieve con la misma mezcla que el color (`overlay`) |
| `ChunkGenerator` | Compartido | En cada punto suma, para cada superficie, su parte × (1 − mancha) y su parte × mancha (28 sumas); el trozo toma la mayor y guarda `materialSurface` (1 a 14) y `materialSlot` (1 principal, 2 mancha) en `ChunkData`. Lo calculan también los hilos, con el mismo resultado |
| `PlanetDefinition` | Compartido | Campos `materials` y `materialLayers`; `Params.materials`; la identidad lleva también `Materials.key` (versión:semilla:radio:relieve:clima:biomas:materiales); `paramsOf` lleva los materiales |
| `MeshBuilder` | Compartido | `placePart` pone `Material` y `MaterialVariant` con `Materials.forChunk`, en todos los niveles y con cualquier COLOR. Es el mismo paso para las piezas horneadas y para las del anillo sellado (`ChunkScheduler.fillRing` lo llama después de escribir) |
| `PlanetSheet` | Jugador | Subtítulo «MATERIALES» al final de «BIOMAS»: el tamaño y la parte de las manchas (− / +) y una casilla ancha por superficie con su lista (muestra los nombres cortos; ayuda solo en la primera). Al escribir una lista, cada nombre se busca en el place con `Materials.lookup`; si falta alguno, la nota dice «No están en el place: …» y la lista no cambia. «Valores por defecto» repone también las listas. `Choice` suma `materials` (números y listas) |
| `PlanetLab` | Jugador | Línea «Materiales: …» en los tres informes: las manchas y, por superficie, el principal y el de las manchas que eligió la semilla, tal como los encuentra el place (con su baldosa). Pasa `materials` a `PlanetDefinition.new` |
| `RouteTest` | Jugador | Los ajustes llevan `materials` |
| `MaterialService.Starwake` (carpeta nueva) | Place | 64 copias de los 32 MaterialVariant de las listas: `<nombre>_T5` (`StudsPerTile` 5) y `<nombre>_T20` (20). La baldosa de 10 es el original, en `MaterialService.Materials` |

**Fase 4c.3: segunda capa de material** (23 nov, aprobado por Miguel; código hecho y guardado en el place, comprobado al reabrir Studio a las 21:40; pruebas en Play a medias, pendiente 54)

| Módulo | Dónde | Qué cambia |
|---|---|---|
| `Materials` | Compartido | **Grupos**: `build` reúne en un grupo las superficies y ranuras (principal o mancha) que muestran el mismo material elegido (mismo nombre y baldosa): `Layers.groupOf` (índice (id − 1) × 2 + ranura → grupo), `groupFirst` (primer índice de cada grupo) y `groupCount`; `surfaceSlot(índice)` da superficie y ranura. Constantes `MAX_OVERLAYS` 2, `OVERLAY_MIN_PEAK` 0.5 y `OVERLAY_MAX_CELL` 6 studs (solo los trozos con celdas de hasta 6 studs guardan datos de capas: los dos niveles más finos tienen celdas de 1.4 a 5.7 studs) |
| `ChunkGenerator` | Compartido | Las partes de cada punto se suman **por grupo**; el material del trozo es el grupo más pesado (**cambio frente a la 4c.2**, que elegía entre 28 sumas de superficie y ranura: dos superficies con el mismo material ahora suman juntas). En los trozos con celdas de hasta 6 studs guarda el peso de cada grupo en cada punto y elige **hasta 2 capas**: otros grupos que pesan 0.5 o más en algún punto, de más a menos peso; **ninguna si el trozo entero está bajo el mar** (altura máxima ≤ 0). `ChunkData.overlays`: lista de `{ surface, slot, alpha }` (alpha: u8 por punto). Transparencia: los pesos del material del trozo (w0) y de sus capas (w1, w2) se reparten entre ellos (lo de los demás materiales queda fuera); la capa 2 va encima: alfa2 = w2 / total, alfa1 = w1 / total / (1 − alfa2) |
| `ChunkCache` | Compartido | Cuenta los búferes de las capas |
| `MeshBuilder` | Compartido | `fillMesh` acepta `alpha` (transparencia por punto) y `present` (malla recortada: un triángulo se queda si alguna de sus esquinas tiene la capa; un trozo de faldón, si alguno de los dos puntos de su borde). Los puntos se crean al usarse; sin `present` todo sale igual que antes (la plantilla del anillo no cambia). `buildMesh(..., overlay)` hace la capa recortada con su transparencia; `overlayTriangleCount(data, capa, conFaldones)` cuenta sus triángulos. `writeSealed(..., overlay, resetAlpha)` escribe la transparencia en una malla del anillo (plantilla entera) o la vuelve opaca. `applyMaterial(definition, pieza, superficie, ranura, encendido)` (material o plástico liso). `placeOverlay`: material de la capa, `Transparency` 0.02 (`OVERLAY_TRANSPARENCY`), sin sombra, nombre `<trozo>/layer<n>`, atributos `ChunkKey` y `Overlay`. `placePart` pone ahora `Transparency` 0 (una ranura del anillo pudo tener una capa) |
| `SealedRing` | Jugador | `Slot.hasAlpha`; `write(..., overlay)` |
| `ChunkScheduler` | Jugador | `request(..., preferRing, options)` con `RequestOptions { overlay, triangles }`: una capa usa los mismos datos y pasos que su trozo (`hasLayer` comprueba que exista, `placeFor` coloca trozo o capa). Una capa horneada pide sus propios triángulos (recortada). Las capas que esperan sitio no marcan «esperando el presupuesto» (eso es para los trozos) |
| `TerrainLOD` | Jugador | `new(..., splitFactor, options)` con `Options { materials, overlays }`. `OVERLAY_LEVELS` 2 (los dos niveles más finos: 6 y 7 con radio 4,000) y `OVERLAY_SHARE` 0.7. Al armarse un trozo (`onBuilt`) guarda su material, cuántas capas tiene su dato y los triángulos de cada capa recortada. `prepareOverlays` y `syncOverlays` (en `keepOrRelease`, en cada actualización): los trozos en pantalla o pedidos piden sus capas con la prioridad de una división a su distancia, hasta el 70 % del presupuesto; las del nivel más fino prefieren el anillo; los que no, las cancelan. `show`/`hide` muestran y ocultan las capas; `releasePart` → `dropOverlays` las suelta; un trozo guardado conserva sus capas horneadas (cuentan en lo guardado) y devuelve las del anillo. **Ceder sitio**: si las divisiones o las zonas vacías esperan sitio, tras soltar las piezas guardadas se sueltan las capas horneadas de los trozos más lejanos (se vuelven a pedir cuando el presupuesto baje del 70 %). `setMaterials` y `setOverlays` en marcha. Estadísticas nuevas: `materialsOn`, `overlaysOn`, `nearShown`, `layeredShown`, `overlaysShown`, `maxOverlaysShown`, `overlayTriangles`, `overlayLoading`, `overlayBaked`, `overlayRing`, `overlayFailed`, `overlaysLetGo`; `baked` y `ringWrites` incluyen las capas y los triángulos en pantalla también |
| `PlanetLab` | Jugador | En la sección del quadtree: «MATERIALES: Con / Sin» y «CAPAS DE MATERIAL: Con / Sin» (se cambian al momento, también en un sobrevuelo) y una nota. Línea en vivo «Capas de material: N a la vista (triángulos) · trozos cercanos con capas · cargando · horneadas · en el anillo · soltadas para hacer sitio». En el informe, «Horneados … (… de ellos capas)» y la línea «Materiales con · capas de material con · como mucho N capas a la vista · …» |

**Fase 4d.1 · Mar** (código recuperado y revisado el 4 dic; implementación en validación)

| Módulo | Estado actual |
|---|---|
| `Sea` | Ajustes compartidos, color y opacidad según profundidad y campo de olas determinista. |
| `SeaMesh` | Recorta cada triángulo contra altura 0. Superficie esférica al radio base, con faldones y hasta 81 huesos por trozo. Reduce la rejilla en aguas profundas y simplifica interiores sumergidos suaves con perímetros completos (v4.10). Centra vértices y poses de huesos en los límites de la malla recortada, para conservar la posición de la orilla. Desde v4.13, los vértices recortados de costa usan un hueso fijo y no heredan las olas interiores. |
| `SeaRenderer` | Cola del agua en cliente, visibilidad y liberación ligadas a los trozos del terreno, presupuesto compartido y tope interno de 180,000 triángulos de agua. Crea las instancias Bone que CreateMeshPartAsync no entrega; anima como máximo 16 trozos cercanos. Ocultos más de 2 s liberan la malla de agua. |
| `PlanetDefinition`, `PlanetSheet`, `PlanetLab`, `RouteTest` | Ajustes del mar en la identidad y en el grupo MAR de F6. Estado del mar visible y actualizado también después de terminar la generación fija. |
| `ChunkGenerator` | Capas sumergidas con límite inicial editable de 12 studs, desvanecidas en el último 30 % de esa profundidad; sin capas en fondos profundos. |
| `ChunkScheduler` | Registra cada trozo de suelo con SeaRenderer. Si una solicitud se devuelve a la cola, espera un Heartbeat antes de reintentar; evita bloquear el hilo cuando otros constructores ocupan las mallas vivas. |
| `TerrainLOD` | Desde v4.10 espera al agua de reemplazo antes de dividir o unir un grupo. |
| `MeshBudget` | Desde v4.10 reserva el 5 % del tope para cobertura visible y para terminar uniones del agua. `reserveBaked` y `canReserveBaked` aceptan la clasificación opcional de transición; el total sigue siendo 1,000,000. |
| `MeshBuilder` | Serializa las llamadas a horneado y creación de MeshPart, con liberación del turno tras pcall. |

Valores iniciales de implementación, **pendientes de revisión visual de Miguel**: colores somero 66BDB5 y profundo 163B58; transición de profundidad 40 studs; opacidad 0.18–0.92; reflejo 0.12; altura de olas 0.6 studs, longitud 90, velocidad 12 y alcance 800. Se ajustan en MAR. Nadar y la vista bajo el agua siguen para su fase.

## 7. Fases (orden aprobado el 15 nov)

**Actualización de la 4c.3, 23 nov por la noche.** Los tres vuelos y la prueba estática están hechos (§8). La fase sigue abierta para la revisión de Miguel.

Es el orden de 06 con la herramienta y el contenido de Starwake intercalados.

| Fase | Qué se hace | Condición para avanzar | Estado |
|---|---|---|---|
| 0 · Mediciones de malla | Sellar bien primero y hornear solo si no alcanza; presupuesto de mallas del jugador sellando y horneando; triángulos por trozo, tiempos y memoria; si los huesos (pasto y olas) siguen funcionando tras sellar y hornear; la capa de materiales, el pasto y el agua en Play; que el servidor y el jugador calculen la misma altura | Se sabe cuánto terreno cabe y cómo dejar cada malla | **Hecha (15 nov)**, también en un servidor real |
| 1 · Planeta determinista | Ficha con versión, semillas, Cube Sphere y función de altura; herramienta mínima (semilla, generar y borrar) | Las seis caras coinciden y la semilla da siempre la misma superficie | **Hecha en Studio (15 nov)**: bordes con separación 0 y la misma huella al repetir. Falta que Miguel la pruebe con el panel F6 |
| 2 · Trozos y mallas | Trozos, normales, forma final y liberación | Construir y descargar muchas veces sin que crezca la memoria | **Hecha (16 nov)**, también en el juego publicado: la memoria no crece y el borrado repartido quitó el tirón |
| 3 · Quadtree y costuras | Detalle por distancia y bordes entre niveles | Recorrer y sobrevolar sin agujeros ni parpadeos de detalle | **Hecha (21 nov)**, también en el juego publicado: sin huecos ni solapes en vuelo y los faldones tapan todos los saltos. Con la Fase 3b (anillo sellado y piezas guardadas) el juego publicado ya no se cuelga al volar (hasta 13,515 mallas horneadas en una sesión, 60 fps). Miguel la dio por cerrada con dos pendientes: el congelón de más de 1 minuto al salir del juego (37) y trozos negros por un momento, rara vez (38) |
| 4 · Relieve, biomas, color y mar | Capas de relieve, biomas, color, materiales, mar y líquidos, presets y modo aleatorio | Varios planetas distintos generados desde la herramienta | **En curso.** Planeada el 21 nov en 14 partes (plan debajo de esta tabla). **4a.1 hecha en Studio (22 nov)**: ficha v2 con continentes y mar, «Ficha del planeta», faldones a la medida y cálculo en paralelo. **4a.2 hecha en Studio (22 nov)**: cordilleras con crestas. **4a.3 hecha en Studio (22 nov)**: colinas, mesetas en escalones y dunas. **4a.4 hecha en Studio (22 nov)**: cráteres y cañones. Las cuatro, guardadas en el place. **4b.1 hecha en Studio (22 nov)**: clima (temperatura y humedad, con vista de depuración). **4b.2 hecha en Studio (22 nov)**: biomas y color. **4b.3 hecha en Studio (22 nov)**: nieve, playas y sombras; el 23 nov, sombras con largo fijo. Las tres, guardadas en el place (al reabrir Studio el 23 nov estaban); el largo fijo, sin guardar. Falta que Miguel las pruebe y las vea en Play. **4c.1 hecha en Studio (23 nov)**: la segunda capa funciona en trozos reales; coste medido (§8). **4c.2 hecha en Studio (23 nov)**: material principal por trozo, en todos los niveles, con una lista por superficie, manchas de un segundo material y copias de 5 y 20 studs; sin guardar. Falta que Miguel la vea en Play (pendiente 53). **4c.3 programada en Studio (23 nov)**: segunda capa de material con degradado en los dos niveles cercanos, recortada y cediendo sitio a los trozos; probada solo en parte (pendiente 54) y quizá sin guardar (pendiente 28). **Al 20 dic:** 4d.1 a 4e.2 implementadas en Studio (4–9 dic); 4d.1 sin aprobación visual final (pendiente 56); salida técnica de la fase 4 comprobada el 9 dic con tres fichas (v4.18); las pruebas adicionales de 4c.3 siguen aplazadas |
| 5 · Movimiento | Gravedad hacia el centro, personaje sobre la esfera y nado | Caminar, saltar, nadar y cruzar bordes sin flotar ni hundirse | **5a–5f en Studio (9–16 dic, v4.19–v4.26):** contacto, cinemática, caminata F6 con cámara radial, adherencia entre trozos, deslizamiento provisional (50°), nado y olas; comprobaciones cortas en Play. Faltan ladera real, estructuras (fase 13), cámara y animación bajo el agua y daño de otros líquidos |
| 6 · Servidor y jugador | El servidor reparte la semilla, la versión y los cambios; cada jugador calcula y construye su terreno | Dos jugadores ven la misma superficie; tiempos y tráfico medidos | 6a: ficha, revisión y construcción optativa (16 dic); 6b: consulta y validación superficial para acciones futuras (17 dic). Integración real y pruebas multijugador/mediciones aplazadas al cierre |
| 7 · Coordenadas y una nave | Marcos de referencia y recentrado | Recentrar sin saltos de cámara ni velocidades falsas | **7a–7e en Studio (17 dic, v4.29–v4.33):** marcos de coordenadas, `SceneRebase`, `EntityFrameStream`, `ShipFrameSource` y `SimulationRegions`; solo comprobaciones aisladas en Edit. Falta el rebase físico coordinado con Flight (`PilotController` y `FlightCamera`) |
| 8 · Dos jugadores y una estación | Interacción entre jugadores | Vuelo cercano, contacto y atraque coherentes para todos | **8a–8d en Studio (17 dic, v4.34–v4.37):** contacto y reserva de atraque en el servidor, puertos etiquetados, `DockRequest` y `StationDockLab` visible. Sin atraque físico ni prueba con dos jugadores |
| 9 — Planeta lejano y órbita | Vista lejana y transición | La geografía coincide del suelo a la órbita | **9a-9d.3 en Studio (18 dic, v4.44):** terreno/mar orbital, relevo y suspensión del quadtree, costa/color, cámara real de Flight, planeta canónico automático en nave y primer plano de hasta ocho naves/estructuras visibles etiquetadas. Falta comprobar en Play oclusión, piezas móviles, coste y continuidad; integración física de 7/8 abierta |
| 10 — Varios cuerpos y galaxia | De 2 a 6 planetas, lunas y cielo de estrellas | Viajar sin cargar todos los destinos ni rehacer el cielo | **10a-10b.4c en Studio (18 dic, v4.55):** catálogo, globos, rutas F6, manifiesto, puerta geométrica de llegada y preflight de grupo sin mutaciones. Solo primary tiene región física efectiva. Faltan preparación de destino y rebase de Flight para transferencia física, lunas y cielo; Play/mediciones aplazados |
| 11 · Atmósfera, cielo y clima | Perfil por planeta, día y noche, clima | — | — |
| 12 · Flora y pasto | Biblioteca, reglas y carga cerca del jugador | — | — |
| 13 · Objetos y estructuras | Modos de adaptación, buscador de sitios y grupos | — | — |
| 14 · Recursos, peligros, fauna y escaneo | Vetas, zonas de peligro, reglas de fauna, mapa y datos | — | — |
| 15 · Ríos, lagos, cuevas y terreno modificable | Lo aplazado el 15 nov, y el experimento con el agua del Terrain | Cambios iguales para todos, guardados y sin grietas | — |
| 16 · Integración | Contrato con vuelo, cámara, HUD e iluminación; paso a «Desarrollo de Starwake» | — | — |

Tras las decisiones del 15 nov, el mar va en la fase 4, el nado en la 5 y la fase 6 pasa a «servidor y jugador» **(propuesta)**.

### Plan de la Fase 4 (aprobado el 21 nov; 4a.1 a 4a.4 y 4b.1 a 4b.3 hechas el 22 nov, 4c.1 y 4c.2 el 23 nov; 4c.3 programada el 23 nov, pruebas pendientes)

Requisitos en §4 B, C y E y en la sección 5. Para cada parte: se construye, Miguel la prueba en Studio, se mide que calcular un trozo no pase de unos 6 ms de Lua (más capas cuestan más) y Miguel la aprueba antes de pasar a la siguiente. **Panel F6**: cada parte le añade sus ajustes en cuanto existen, con todos los parámetros; los valores se cambian y el planeta se regenera una sola vez con **«Aplicar»**.

| Parte | Qué se hace | Qué se comprueba |
|---|---|---|
| **4a.1 · Ficha v2 y continentes** (hecha en Studio, 22 nov) | Versión 2 del generador. La ficha gana la altura del relieve (del 2 al 8 % del radio según el preset, 5 % por defecto), el nivel del mar y el peso de cada capa. Máscara de continentes y fondos de mar de baja frecuencia, con el ruido deformado para que las formas sean naturales | Desde órbita se ven continentes y cuencas; sin costuras; el horizonte con altura real sigue bien; ms por trozo |
| **4a.2 · Montañas con crestas** (hecha en Studio, 22 nov) | Ruido con crestas, solo sobre los continentes, con faldas suaves | Montañas solo en tierra; sin picos sueltos; ms por trozo |
| **4a.3 · Colinas, mesetas y dunas** (hecha en Studio, 22 nov) | Colinas, mesetas en escalones y dunas | Cada forma se ve y se ajusta desde el panel |
| **4a.4 · Cráteres y cañones** (hecha en Studio, 22 nov) | Cráteres y cañones | Bordes limpios entre trozos y entre niveles |
| **4b.1 · Clima** (hecha en Studio, 22 nov) | Temperatura por latitud, altura y ruido; humedad por ruido y cercanía al mar. Vista de depuración que pinta el planeta por temperatura o por humedad | El reparto tiene sentido visto desde órbita |
| **4b.2 · Biomas y color** (hecha en Studio, 22 nov) | Tabla de biomas, con pasos suaves entre ellos, y color por vértice según el bioma, la altura y la pendiente | Sin cortes bruscos de color; ms por trozo |
| **4b.3 · Detalles del color** (hecha en Studio, 22 nov) | Nieve por temperatura (que ya baja con la altura) y pendiente, playas junto al mar y sombra en hondonadas y crestas (propuesta de §4 E) | Se ve de cerca y de lejos |
| **4c.1 · Prueba corta** (hecha en Studio, 23 nov) | Si Roblox pinta la transparencia por vértice de una EditableMesh (lo que hace el degradado de la pieza E) y cuánto cuesta la segunda malla en horneados y en presupuesto. Si no la pinta, se le traen alternativas a Miguel antes de seguir | Se decide cómo hacer 4c.3 |
| **4c.2 · Material principal** (hecha en Studio, 23 nov) | Un MaterialVariant del place por trozo cercano, el del bioma que más ocupa en ese trozo; lejos, solo color. **Hecho así (23 nov, §1 y §6)**: en todos los niveles, el de lo que más ocupa (biomas, roca, nieve, playa o fondo del mar), de una lista por superficie, con manchas de un segundo material | Se ve el relieve fino del material; sin saltos raros al cambiar de nivel |
| **4c.3 · Segunda capa** (programada en Studio, 23 nov; pruebas pendientes, §6 y pendiente 54) | Degradado entre materiales con una segunda malla, **solo en los trozos cercanos donde cambia el material**; donde todo es un mismo material, una sola malla | Coste en horneados y en el ritmo del detalle cercano |
| **4d.1 · Mar** (implementada; aprobación visual pendiente, #56) | Superficie de malla al nivel del mar, solo donde el suelo queda por debajo, con color y transparencia por profundidad como la prueba del 15 nov | Orillas sin huecos; ms y horneados |
| **4d.2 · Líquidos** (hecha en Studio, 8 dic) | Tipos: agua, lava, ácido o tóxico y exótico | Cada tipo se ve bien |
| **4e.1 · Presets** (hecha en Studio, 8 dic) | Los 10 presets de la lista C1 como fichas | Cada preset da un planeta reconocible |
| **4e.2 · Aleatorio** (hecha en Studio, 8–9 dic) | Modo aleatorio desde una sola semilla, con reglas de coherencia (por ejemplo, una luna sin atmósfera no tiene agua ni flora), y el selector de preset y aleatorio en el panel | **Condición de la Fase 4**: varios planetas distintos generados desde la herramienta |

**Fuera de la Fase 4:** nadar (Fase 5), la vista bajo el agua y el daño de los líquidos; exportar e importar fichas y los nombres (propuestas de §4 C). Las olas con huesos ya están implementadas en 4d.1, pendientes de revisión visual (estado actualizado el 6 dic).

**Costes y riesgos que ya se conocen**

- **Capa doble.** Cada trozo cercano con más de un material lleva una segunda malla: más horneados y más sitio en el presupuesto de mallas. En el juego publicado el ritmo ya va a tope (unos 23 horneados por segundo volando bajo y rápido), así que el detalle cercano llegaría más lento. Por eso va solo donde cambia el material. En 4c se mide también si el anillo sellado (25 huecos en Studio) puede servir las segundas capas.
- **Afinar en Studio.** Cada regeneración hornea cientos de trozos, y Studio se cuelga hacia los 4,600 horneados por partida (pendiente 33). Por eso los cambios del panel van con «Aplicar», y hay que reiniciar la partida antes de pruebas largas.
- **Coste de Lua.** Cada capa de relieve, el clima y los biomas suben el tiempo por trozo. Se mide en cada parte para no pasar de unos 6 ms.

**Para arrancar:** Studio abierto con «Planetas», leer `PlanetField` y `PlanetDefinition` (hoy: relieve provisional de 8 octavas de ruido al 5 % del radio y color de prueba por altura; ficha con `generatorVersion` 1, semilla, radio, centro, `cellsPerChunk`, 8 capas de altura sacadas de la semilla y `withCells`) y presentarle a Miguel las preguntas de 4a.1 antes de escribir código.

### Plan para continuar desde la 4c.3 · 24 nov

> **Superado (20 dic):** este plan se cumplió hasta la 4e.2 y la fase 5; el estado vigente está en la tabla de arriba y en [[Terreno traspaso]].

**Decisión de Miguel, 24 nov.** Se avanza a **4d.1 · Mar** y se aplazan las pruebas adicionales de la 4c.3 y la optimización de las normales. Las mediciones realizadas quedan en §8. Los pendientes 53–55 conservan los aspectos todavía abiertos y se retomarán más adelante. Miguel aprobó los tres puntos consultados: cráteres inundados permitidos, mantener la altura de playa en 6 studs para verla con agua y capas de material solo en fondos poco profundos. La 4d.1 está implementada parcialmente y en validación; no está cerrada.

Las fases 0–3 están cerradas. En la fase 4 ya se construyeron 4a (relieve), 4b (clima, biomas y color), 4c.1 (prueba de mezcla) y 4c.2 (material principal). **La fase activa pasa a 4d.1** por decisión de Miguel. La segunda capa está implementada y sus pruebas adicionales quedan aplazadas.

| Orden | Trabajo | Condición de salida |
|---|---|---|
| 4c.3 · Rendimiento (aplazado) | Diagnóstico interno del generador hecho el 24 nov (§8). Propuesta para Miguel: comparar en una copia una mejora del cálculo repetido de altura para las normales. Incluir un control con el código vigente. | Medir tiempo por trozo, cuadros de más de 50 ms, detalle que llega a tiempo y costuras bajo las mismas condiciones. Miguel decide si se integra o se aplaza. |
| 4c.3 · Revisión visual y cierre (pendiente) | Miguel revisa la mezcla nieve–roca y la escala de los triángulos tanto en vuelo como con la cámara quieta. El juego publicado sigue aplazado hasta que Miguel lo indique. | Aprobación de Miguel y anotación de los pendientes que decida conservar. |
| 4d.1 · Mar (fase activa) | Malla al nivel del mar con color y transparencia según profundidad. Decisiones ya aprobadas. Terminar la validación de orillas, olas, cambios de detalle y liberación; Miguel revisa el aspecto. | Orillas continuas y mediciones de coste y horneados. |
| 4d.2 · Líquidos | Agua, lava, ácido o líquido tóxico y líquido exótico. | Cada tipo se reconoce en el planeta. |
| 4e.1 · Presets | Convertir los diez presets aprobados en fichas de planeta. | Cada ficha da un planeta reconocible. |
| 4e.2 · Aleatorio | Selector de presets y generación coherente a partir de una semilla. | Generar varios planetas distintos desde la herramienta y aprobar la fase 4. |
| 5 · Movimiento | Gravedad hacia el centro, caminar, saltar y nadar. | El personaje cruza bordes conservando el contacto con la superficie. |

La hoja de ruta completa, de la fase 0 a la 16, sigue en la tabla de esta sección.

## 8. Lo que Roblox permite

### Normales y sombra del cráter · 8 dic 2026

Con semilla 1521289797, radio 22,000 y cámara fija a unos 96 studs del suelo, se reprodujo la marca. El cálculo anterior elegía un eje auxiliar Y o X según `|dy| > 0.9`; la diferencia unilateral del relieve cambiaba de orientación súbitamente. En 61 parejas de direcciones, cada pareja separada por unos 0.01 studs, el salto máximo fue 24.268°. Una copia temporal probó el gradiente de altura en tres ejes fijos, proyectado al plano tangente. Tras integrarlo en `ChunkGenerator`, el salto máximo fue 0.0507° con radio 22,000 y 0.0615° con radio 4,000. En 128 direcciones por radio, las normales fueron finitas, unitarias (error máximo 2.22e-16) y exteriores (producto radial mínimo 0.420); 421 puntos de borde compartidos por radio entre nueve trozos, incluidas caras del cubo, tuvieron normales idénticas. El relieve conserva sus posiciones, aunque el cambio de pendiente puede alterar ligeramente colores o materiales derivados de ella.

Se cronometraron dos trozos reales por ronda, siete rondas alternando el orden y descartando la primera: mediana de 17.49 ms antes y 20.88 ms después por trozo (+3.39 ms, +19.4 %) en servidor de Studio. No equivale a medir FPS ni coste total del planeta publicado; queda por revisar su impacto en vuelo.

En Play con la corrección, el cráter seguía mostrando una mancha grande de borde curvo. Esta desapareció con `Lighting.GlobalShadows=false` temporal y volvió al restaurarlo. También desapareció con `CastShadow=false` en todas las piezas de suelo generado, conservando las sombras globales; quitar solo el anillo sellado o solo los trozos a más de 500 studs de la cámara no la eliminó. Todos los cambios temporales de sombras se restauraron. Esto atribuye la mancha a la proyección de sombras del terreno; no distingue todavía autorrelieve, faldones, solapamientos o algoritmo de sombras de Roblox. No se cambió `Lighting` permanentemente ni se considera resuelta la mancha.

En una muestra durante la carga hubo 226 trozos de mar, 83,013 triángulos, 0 pendientes visibles, 31 cambios de detalle pendientes, 0 esperando presupuesto y 0 fallos. Studio se reconectó después en Edit con otro identificador: `ChunkGenerator` y el anclaje de costa en `SeaMesh` seguían presentes; no quedó Play temporal activo. Miguel guarda/publica. Próximo diagnóstico: localizar los trozos cercanos que proyectan la marca y comprobar faldones y niveles de detalle.

**Revisión adicional tras reconectar:** se reprodujo el radio 22,000 con la misma semilla y cámara. Los `MeshPart` del terreno tienen `CanQuery=false`; al activarlo temporalmente, los rayos chocaron con una superficie de colisión plana que no representa el relieve visible, así que ese método no identifica con fiabilidad la pieza que dibuja la sombra. La pieza 3/7/85/92 señalada por el rayo se probó con `CastShadow=false` temporal: la mancha permaneció. Se restauraron `CanQuery` y `CastShadow`; `Lighting.GlobalShadows` quedó activo. Al parar el quadtree quedaron 0 piezas de agua; Play quedó detenido. No se atribuye el defecto a esa pieza.


### Anclaje de la orilla · 8 dic 2026

**Decisión:** Miguel pidió «Ajustemos el agua primero» y luego retomar/verificar. Se conserva la paleta mientras se corrige el funcionamiento. Las pruebas visuales del 6 dic no habían quedado registradas por la interrupción: con cámara fija en la costa de radio 22,000, la arista oscura del cráter permaneció al ocultar el agua, las capas y usar SmoothPlastic sin MaterialVariant en el suelo. Un control temporal magenta confirmó que se estaba modificando el terreno visible; fue restaurado. Esto separa la marca del fondo del agua, pero no identifica todavía si procede del relieve, normales, iluminación u otro comportamiento de la malla. Comparar Reflectance 0 y 0.12 no aisló una causa concluyente. No se modificó Lighting ni se conservó ninguna de esas propiedades de diagnóstico.

**Fallo confirmado el 8 dic:** `SeaMesh.ensure` asignaba cuatro influencias bilineales a los vértices creados al recortar la costa. Aunque su profundidad es 0, los huesos vecinos pueden estar en agua profunda y tener movimiento. La atenuación por profundidad aplicada solo al hueso no fijaba necesariamente cada vértice de costa. Los bordes entre trozos sí tenían influencia móvil 0 en las muestras.

**Corrección:** para profundidad ≤ 0 se usa únicamente `boneIds[1]` con peso 1. Es el hueso de esquina cuyo factor de movimiento ya es 0; no se añade ningún hueso. Los vértices sumergidos conservan las cuatro influencias originales. No cambian colores, opacidad, posiciones, caras, normales, recorte, simplificación, colas ni presupuestos.

Se construyeron tres muestras reales con semilla 1521289797. Una copia temporal de SeaMesh registró qué vértices eran recortes de profundidad exactamente 0. Se leyeron sus pesos e IDs de huesos del EditableMesh y se reconstruyó su desplazamiento con la fórmula de Sea.wave para tiempos 0–10 s, cada 0.25 s, sin atenuación por distancia. Es una comprobación de influencias/fórmula, no una medición de píxeles o posiciones renderizadas tras hornear.

| Radio | Trozo | Vértices de costa | Con movimiento antes → después | Máximo muestreado antes → después (studs) | Triángulos antes/después | Vértices totales antes/después | Huesos |
|---:|---|---:|---|---|---:|---:|---:|
| 4,000 | 3/5/12/17 | 80 | 78 → 0 | 0.032704 → 0 | 792 | 522 | 81 |
| 4,000 | 3/7/58/68 | 16 | 0 → 0 | 0 → 0 | 49 | 47 | 81 |
| 22,000 | 3/9/343/378 | 95 | 88 → 0 | 0.046896 → 0 | 544 | 373 | 81 |

Los vértices interiores con influencia móvil se mantienen en 272 / 0 / 175 respectivamente. La muestra pequeña ya era estática. Los bordes entre trozos mantienen influencia móvil 0. Las copias de diagnóstico se destruyeron tras cada prueba.

**Prueba integrada posterior:** Play nuevo, radio 4,000, semilla 1521289797, detalle Media, materiales/capas activos, cámara de comparación a 109 studs del suelo. Muestra con 204 trozos de agua, 143,675 triángulos, 293 horneados acumulados, 0 fallos y 0 pendientes visibles/de detalle/presupuesto del mar. El terreno aún tenía trabajo y detalle frenado; no es una validación de todo el refinamiento ni una comparación de rendimiento. Al parar: 320 horneados de agua acumulados, 0 fallos y 0 piezas, huesos, triángulos o pendientes de agua. Sin Script timeout ni errores del mar en la consola revisada. Play detenido; presencia de la corrección y ausencia del módulo de diagnóstico verificadas en Edit.

**Pendiente:** guardar/publicar por Miguel, revisión visual del agua (paleta sin cambiar), investigar por separado la arista del fondo y la continuidad/carga al cambiar de altura. No se repite aquí el recorrido largo de v4.12 ni se declara cerrada 4d.1.

### Otra semilla y radio 22,000 · 6 dic 2026, continuación

Dos partidas nuevas, detalle Media, materiales y capas activos, ajustes por defecto. Recorridos de 120 s con cámara fija baja durante 40 s, alta durante 40 s y regreso bajo durante 40 s; muestreo del panel cada segundo, cambios en 41 y 81. No son pruebas comparativas de FPS. «Triángulos» incluye agua en preparación para transiciones; las muestras de 40 s aún tenían refinamientos en curso.

| Semilla / radio | Muestra | Altura al suelo | Agua visible | Triángulos de agua | Pendientes visibles | Pendientes de detalle | Esperando presupuesto | Fallos |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 123456789 / 4,000 | 40 s, bajo | 99 | 172 | 148,665 | 0 | 60 | 0 | 0 |
| 123456789 / 4,000 | 80 s, alto | 499 | 152 | 152,992 | 0 | 76 | 76 | 0 |
| 123456789 / 4,000 | 120 s, regreso | 99 | 157 | 152,993 | 0 | 92 | 92 | 0 |
| 1521289797 / 22,000 | 40 s, bajo | 96 | 175 | 67,438 | 0 | 64 | 0 | 0 |
| 1521289797 / 22,000 | 80 s, alto | 503 | 300 | 105,000 | 0 | 0 | 0 | 0 |
| 1521289797 / 22,000 | 120 s, regreso | 96 | 262 | 106,134 | 0 | 0 | 0 | 0 |

- Semilla 123456789: costa objetivo (752.5767, −1237.1166, −1128.8651), altura del campo −0.1902 studs. Pendientes visibles en segundos 1–4 (máximo 26) y 41–48 (máximo 11); resto 0. El terreno inicial marcó 6.5 s, sin incluir completar toda el agua. En el regreso, nivel 7 con 52 trozos frente a 84 a los 40 s: conserva cobertura, no todo el detalle pedido. El trozo de agua 3/6/20/38, a unos 505 studs de la cámara, mostró un desplazamiento máximo observado de hueso de 0.03115 studs entre dos muestras separadas por 0.3 s; confirma movimiento, no mide la amplitud total ni la suavidad.
- Radio 22,000: costa objetivo (7916.6113, −3208.4715, 5442.6705), altura del campo +0.07187 studs. Terreno inicial en 22.0 s; agua pendiente en segundos 1–30 (máximo 160) y 41–48; resto 0. El horizonte excede el tope de 600 trozos: el panel informó 607 lejanos sin dibujar en bajo y 642 en alto. Que el mar marque 0 pendientes solo se refiere a los trozos atendidos por el terreno; no demuestra cobertura del horizonte completo. A los 120 s había 32 trozos de suelo de nivel 9 y el detalle del terreno seguía frenado por presupuesto.
- Inspección visual: cráteres inundados, transparencia y degradado somero/profundo presentes. Se perciben aristas y cambios de tono en algunos cráteres; capturas insuficientes para atribuirlos a agua, suelo, materiales o LOD. No se certifica continuidad visual ni se cierra la revisión de Miguel. La espera al exponer nuevas zonas sigue visible en los contadores.
- Limpieza: después de Parar quadtree, 0 MeshParts con SeaChunk y 0 huesos asociados en ambas partidas. En radio 22,000 el panel confirmó además 0 pendientes de todas las categorías y 0 triángulos, con 369 horneados acumulados y 0 fallidos. Sin Script timeout ni errores del mar en las consolas. Play detenido; cámara y muestreo temporales retirados.
- No se elevaron topes, no hubo cambios permanentes y no se guardó/publicó. La revisión visual se consultó a Miguel; al registrar estas pruebas aún no había respuesta. No equivale a aprobación de 4d.1 ni a autorización de parámetros nuevos de 4d.2.

### Verificación del recorrido y limpieza · 6 dic 2026

Código de v4.10 conservado tras reabrir Studio, incluida la reserva para uniones y cobertura visible. La prueba anterior quedó sin leer por el límite de uso; estas cifras proceden de una nueva partida, no se reconstruyen desde las notas intermedias. Planetas: placeId 71099306038833, universeId 10757792033. Misma costa y parámetros de comparación del 4 dic; cámara temporal a 109→507→109 studs del suelo. Muestreo del panel cada segundo durante 150 s; cambios de altura en los segundos 50 y 100.

| Muestra | Altura | Trozos de agua visibles | Triángulos de agua contabilizados | Pendientes visibles | Pendientes de detalle | Esperando presupuesto | Fallos |
|---|---:|---:|---:|---:|---:|---:|---:|
| 49 s, bajo | 109 | 187 | 136,083 | 0 | 31 | 0 | 0 |
| 99 s, alto | 507 | 174 | 152,999 | 0 | 40 | 40 | 0 |
| 150 s, regreso | 109 | 190 | 152,987 | 0 | 33 | 33 | 0 |

El contador de triángulos incluye las piezas reservadas para transiciones, no solamente las visibles. La primera muestra todavía tenía construcción en curso; no se presenta como estado estable. En la primera carga hubo 26/26/24/9 pendientes visibles en los segundos 1–4. Después de subir hubo 10 en los segundos 51–57, 8 en el 58 y 2 en el 59; el resto de las muestras tuvo 0. Por tanto, **la cobertura se recuperó tras la carga; no está demostrada una transición visual continua sin espera**. En el regreso quedó menos detalle fino: 44 trozos de nivel 7 frente a 80 en la muestra de 49 s. El pendiente 55 permanece abierto; no se ajustaron topes ni distancias.

Al parar el quadtree: panel con 0 trozos, triángulos y pendientes del mar; comprobación de instancias con 0 MeshParts con SeaChunk y 0 huesos asociados. 405 horneados acumulados de agua y 0 fallidos al parar. Sin Script timeout en la consola de esta partida. Se detuvo Play y se retiraron así la cámara y las variables temporales. No hubo edición permanente de scripts, vuelo, cámaras o Lighting, ni guardado/publicación desde este chat.

Prueba funcional de un escenario, no comparación de rendimiento ni validación del planeta completo de radio 22,000. Próximo paso: revisar aspecto y continuidad durante la carga; después comprobar otras semillas/radios y obtener la revisión visual de Miguel para cerrar 4d.1.

### Cobertura y transiciones del mar · 4 dic, continuación

**Reserva para completar transiciones (último ajuste de v4.10).** El recorrido completo bajo→alto reveló un interbloqueo de presupuesto: piezas antiguas y sus reemplazos ocupaban simultáneamente el límite, y no cabía el agua necesaria para retirar las antiguas. Se reserva, dentro de los topes existentes, el 15 % del cupo del mar para cobertura visible nueva y uniones de LOD (27,000 de 180,000) y el 5 % del gestor compartido (50,000 de 1,000,000). Los refinamientos ocultos no usan esa reserva; las uniones tienen prioridad, después el agua que falta en pantalla y al final los refinamientos. Tanto las uniones como la cobertura visible pueden usarla. Reservarla solo para uniones también dejaba agua visible esperando, por lo que se corrigió durante la prueba. Se conserva el agua anterior mientras espera el grupo. Este ajuste afecta al espacio disponible temporalmente para el detalle; no eleva ningún tope. La prueba de esa sesión quedó sin leer; el recorrido nuevo de 150 s del 6 dic se documenta arriba.


**Iteración con bloques de 8 × 8, anterior a la reserva final:** bloques adaptativos de hasta 8 × 8, con los mismos límites de color, profundidad y conservación de los perímetros. A 507 studs: 193 trozos, 162,198 triángulos y 0 pendientes de cualquier categoría. Después de bajar a 109 studs: 227 trozos, 153,887 triángulos y 0 pendientes. Se mantienen los 80 trozos del nivel 7 del suelo.

**Reutilización:** ChunkScheduler llama a SeaRenderer.unregister antes de reutilizar una pieza como overlay; así se destruye el agua del anterior propietario y se devuelve su presupuesto.

**Iteración inicial (bloques de hasta 4 × 4, sustituida durante esta sesión):** corrigió la cámara baja, pero al subir llenó 179,873 triángulos y dejó 15 pendientes visibles. Por eso se amplió el máximo de bloque a 8; las mediciones de 218 trozos y 161,156 triángulos que siguen corresponden a esa iteración inicial.

- Mismo escenario de comparación: semilla 1521289797, radio 4,000, costa próxima a (384.6054, −1095.0361, −776.7456), cámara a unos 109 studs del suelo, distancia de detalle Media y materiales/capas activados.
- Resultado estabilizado: 218 trozos de agua visibles, 161,156 triángulos de agua, 312 horneados acumulados, 0 fallos, 0 pendientes visibles, 0 pendientes de detalle y 0 esperas de presupuesto del mar. El gestor incluye temporalmente piezas de transición, por lo que el total de piezas puede superar las visibles.
- La cobertura actual pasó a 0 pendientes visibles desde las primeras muestras (10 s). La muestra de 40 s ya marcaba 0 pendientes para cambios de detalle; el estado de 218 visibles se confirmó a los 54 s. Son tiempos de esta prueba funcional, no una comparación de FPS.
- Terreno: 319 trozos visibles; niveles 2: 1, 3: 58, 4: 32, 5: 72, 6: 76 y 7: 80. Hay refinamientos lejanos detenidos por el presupuesto global. La cobertura del mar se resuelve conservando el padre durante la espera, no dando por hecho que se alcanzó todo el detalle solicitado.
- Geometría de muestras: costa 3/5/12/17 de 1,368 a 952 triángulos (−30.4 %); orilla pequeña 3/7/58/68 conserva 49; muestra sumergida 3/7/48/70, 128. Ninguna de esas mallas presentó aristas compartidas por más de dos caras.
- Simplificación: bloques completamente sumergidos y con margen para curvatura/olas, variación de opacidad ≤ 0.08 y norma de variación RGB ≤ 0.08. Un abanico central mantiene todos los puntos del perímetro; los bloques que no cumplen se subdividen hasta la celda original. Se conserva el recorte original de la costa.
- Cambio de LOD: SeaRenderer.ready solicita por adelantado agua para trozos ocultos; TerrainLOD solo intercambia padre/hijos cuando están listos suelo y agua. El agua anterior sigue visible mientras se prepara el reemplazo.
- La cola usa prioridad visible antes de distancia, una construcción simultánea y revisión cada 0.05 s. Recuerda el coste real de una solicitud rechazada por presupuesto y omite esa solicitud hasta que quepa.
- No sustituye las pruebas publicadas, las de rendimiento aplazadas ni la aprobación visual de Miguel.

### Reanudación y correcciones de la 4d.1 · 4 dic 2026

**Resultado histórico del 4 dic, antes de las correcciones de cobertura:** con cámara fija cerca de la costa, el mar llegó a 201 trozos y 179,939 triángulos, con 47 trozos pendientes al alcanzar su tope interno de 180,000; 0 fallos del mar y 0 timeouts en esta partida. El terreno también indicó detalle frenado por presupuesto. **Próximo trabajo de 4d.1: resolver la cobertura del agua dentro del presupuesto y la continuidad al cambiar el detalle**, antes de aprobar su aspecto. Al pulsar Parar quadtree, el mar volvió a 0 piezas, 0 huesos, 0 pendientes y 0 triángulos. Se detuvo Play y se retiraron las pruebas temporales; Studio quedó en edición. No se ha guardado ni publicado desde este chat.

- Place comprobado: Planetas, placeId 71099306038833, universeId 10757792033. Los módulos Sea, SeaMesh, SeaRenderer y sus conexiones seguían presentes al retomar.
- La prueba integrada reprodujo `Script timeout` en `ChunkScheduler.prepareLoop`. Causa encontrada por lectura del código: cuando el mar y el terreno ocupaban las dos mallas vivas, prepare devolvía la solicitud a la cola y prepareLoop reintentaba sin ceder el hilo. Serializar los horneados por sí solo no resolvió el problema. La espera de un Heartbeat al reencolar sí permitió completar las siguientes pruebas.
- Muestra de costa 3/7/58/68, semilla 1521289797, radio 4,000: 49 triángulos, alturas −2.5716 a +24.7073. Horneado aislado 14.0 ms y creación de pieza 16.5 ms. La pieza no incluía instancias Bone automáticamente. Después de añadirlas, las piezas declaran HasSkinnedMesh=true.
- Prueba fija tras corregir la espera: 96/96 trozos de terreno en 5.0 s; después completaron los 96 trozos de agua, con 7,776 huesos. No volvió el timeout. El tiempo de 5.0 s corresponde al terreno, no a la carga completa del agua.
- Segunda prueba con quadtree: cargó y cambió niveles con agua y capas; no reprodujo el bloqueo. Esto es validación funcional corta, **no** sustituye las mediciones de rendimiento aplazadas.
- Centrado de la muestra costera: centro de límites local prácticamente cero; desajuste de la pose de hueso 0.000031 studs; desviación radial máxima 0.0503 studs incluyendo el faldón de 0.05.
- Construcción geométrica en 3/5/12/17: radio 4,000, 1,368 triángulos; radio 22,000, 1,470. Solo verifica la muestra, no un planeta completo de radio 22,000.
- Animación en Play: trozo 3/7/48/70 con 81 huesos, HasSkinnedMesh=true; el hueso central cambió su desplazamiento 0.1146 studs en 0.25 s. Falta la aprobación visual de las olas.
- Se ven esperas en la carga del agua mientras el terreno cambia de detalle. Revisar la continuidad en esos cambios antes de cerrar la 4d.1.



**Fase 0: mediciones del 15 nov** (en Play, en el PC de Miguel, con scripts de prueba temporales)

Presupuesto de mallas del jugador (trozos de 96 studs con color por vértice):

| Cómo queda la malla | Tamaño del trozo | Cuánto cupo | Qué pasó al acabarse |
|---|---|---|---|
| Viva | 32 × 32 (2,048 triángulos) | 8 mallas (16,384 triángulos) | Crear la malla devolvió vacío (nil) |
| Sellada | 16 × 16 (512) | 140 trozos (71,680 triángulos) | Sellar devolvió vacío |
| Sellada | 32 × 32 (2,048) | 35 trozos (71,680 triángulos) | Sellar devolvió vacío |
| Sellada | 64 × 64 (8,192) | 8 trozos (65,536 triángulos) | Sellar devolvió vacío |
| Horneada | 32 × 32 (2,048) | 400 trozos (819,200 triángulos), sin tope | — (se paró la prueba) |
| Horneada | 96 × 96 (18,432) | 160 trozos (2.95 millones de triángulos), sin tope | — (se paró la prueba) |

- El tope de lo sellado es de memoria, no de cantidad de mallas: siempre unos 70,000 triángulos (unos 19 MB internos), sea cual sea el tamaño del trozo.
- Al acabarse, Roblox no da error: crear o sellar devuelve vacío. El gestor tiene que comprobarlo.
- Al liberar las mallas, el presupuesto vuelve: en todas las pruebas se pudo crear otra después.
- Tiempos por trozo: construir la malla en Lua bloquea el cuadro unos 2 µs por triángulo (1 ms con 512, 4.4 ms con 2,048, 16 ms con 8,192 y 39 ms con 18,432). Sellar tarda de 0.4 a 4 ms; hornear, de 13 a 54 ms; crear la pieza con colisión de caja, de 0.3 a 17 ms. Sellar, hornear y crear la pieza esperan sin bloquear el cuadro.
- Memoria: en Studio la cifra es la de todo el proceso (Studio, servidor y jugador juntos) y salta mucho; no sirve para fijar topes. Hay que medirla en un cliente real.

Huesos y transparencia por vértice (pasto con viento, capa de roca y agua con olas, en versión viva, sellada y horneada):

- Los huesos siguen funcionando en mallas **selladas y horneadas**: el pasto horneado se mueve con el viento igual que el vivo. La malla sellada conserva sus huesos (2 en el pasto, 50 en el agua).
- La transparencia por vértice también se conserva al sellar y al hornear: la capa de roca y el agua se ven igual en las tres versiones.

Misma altura en servidor y jugador:

- 4,096 alturas calculadas en el servidor y en el jugador: 0 diferencias en Studio y **0 diferencias en un servidor real** (abajo).

**Fase 0 en un servidor real** (15 nov, la hizo Miguel con el juego publicado; el informe salió solo en pantalla)

| Prueba | Resultado |
|---|---|
| Memoria total del jugador | 1,318 MB al empezar · 1,327 MB al terminar |
| Altura servidor / jugador | 4,096 muestras, **0 distintas** (diferencia máxima 0) |
| Vivas (32 × 32) | 8 trozos, 16,384 triángulos; al noveno, crear devolvió vacío · memoria +6.9 MB |
| Selladas (32 × 32) | 35 trozos, 71,680 triángulos; al siguiente, sellar devolvió vacío · memoria +18.9 MB |
| Horneadas (32 × 32) | 150 trozos, 307,200 triángulos: era el límite de la prueba, sin tope de Roblox |

- El servidor real da los mismos topes que Studio: 8 mallas vivas y unos 70,000 triángulos sellados. Las mismas semillas dan la misma altura en el servidor (Linux) y en el PC del jugador.
- La memoria sellada es la del presupuesto: unos 19 MB para unos 70,000 triángulos, igual que se dedujo en Studio.
- Con esto se cierran los pendientes 24 y 25.

Conclusiones:

1. Sellar no alcanza para un planeta: unos 70,000 triángulos son unos 35 trozos de 32 × 32 para todo lo que se ve. Aplicando la regla del 15 nov (sellar primero; hornear si no alcanza), lo que no cambia se hornea (decidido el 15 nov).
2. Hornear no tuvo tope y conserva huesos y transparencia: suelo, capa de materiales, pasto y agua pueden ir horneados.
3. Sellar queda para lo que tiene que cambiar después de creado, por ejemplo el terreno que se excava (decidido el 15 nov).
4. El gestor del presupuesto trata el «vacío» como «no cabe» y se queda con la versión anterior.
5. Construir en Lua es lo único que bloquea: unos 2 µs por triángulo. A 60 fps, un trozo de 32 × 32 por cuadro (4.4 ms) es razonable; los más grandes se reparten entre cuadros o se calculan en paralelo.

Contras de hornear, y cómo se controlan:

- Lo horneado no se edita: para cambiarlo se reconstruye el trozo. Por eso lo que cambia va sellado.
- Roblox no le pone tope, así que el tope lo pone el gestor; si no, un jugador podría llenar su memoria.
- Tarda más que sellar (de 13 a 54 ms por trozo), pero sin congelar: solo retrasa un poco la aparición de cada trozo.
- En Studio, al borrar lo horneado la memoria bajó solo en parte. En el servidor real la memoria del jugador subió 9 MB en toda la prueba (1,318 → 1,327 MB).

**Fase 1: mediciones del 15 nov** (en «Planetas», en Play y en modo edición; semillas 123456789 y 574269131)

**Límite de Roblox: una malla no puede pasar de 2,048 studs por eje.** Al hornear o crear la pieza, Roblox responde «Mesh extents size too large. Maximum is (2048, 2048, 2048)». Cuenta la caja del trozo con su relieve, y en las esquinas del cubo los trozos quedan girados y su caja crece hasta un 25 %. Trozo más grande según el detalle:

| Radio | 4 × 4 por cara (32 celdas) | 8 × 8 (16) | 16 × 16 (8) | 32 × 32 (4) |
|---|---|---|---|---|
| 4,000 | 1,642 ✔ | 889 ✔ | 472 ✔ | 252 ✔ |
| 10,000 | 4,105 ✘ (96 de 96 no caben) | 2,222 ✘ (49 de 384) | 1,180 ✔ | 629 ✔ |
| 22,000 | 9,031 ✘ (96 de 96) | 4,889 ✘ (384 de 384) | 2,596 ✘ (1,118 de 1,536) | 1,384 ✔ |

Las cuatro opciones dan los mismos 196,608 triángulos; cambia cuántas piezas son (96, 384, 1,536 o 6,144). Consecuencia para las fases 3 y 9: los niveles gruesos del quadtree de un planeta grande no caben como mallas a escala real, así que el planeta visto de lejos tiene que ir aparte (vista lejana a escala reducida, la fase 9) y el quadtree solo dibuja a escala real lo que está cerca.

Planeta entero en Play (panel F6, horneado, sin colisión):

| Radio y detalle | Trozos | Tiempo total | Cálculo de datos | Comprobar |
|---|---|---|---|---|
| 4,000 · 4 × 4 | 96 | 3.2 a 3.9 s | 0.12 a 0.14 s | 0.32 s |
| 10,000 · 16 × 16 | 1,536 | 51.3 s | 0.27 s | — |
| 22,000 · 32 × 32 | 6,144 | 234.4 s | 0.56 s | 2.02 s |

- Casi todo el tiempo es hornear y crear la pieza: unos 33 a 38 ms por trozo, sea grande o chico. Calcular los datos de un trozo de 32 × 32 tarda alrededor de 1.5 ms.
- Hornear 4 u 8 trozos a la vez tardó lo mismo que de uno en uno (96 trozos: 3.44 s y 3.46 s): Roblox los procesa en fila. El ritmo lo pone Roblox, no el Lua: unos 26 a 30 trozos por segundo.
- Bordes: en los datos la separación es exactamente 0 y ningún punto de borde queda sin pareja (6,050 puntos compartidos con 4 × 4; 43,010 con 32 × 32). En la malla, al guardar en números de 32 bits, la separación máxima fue de 0.0009 studs con radio 4,000 y de 0.0041 con 22,000: no se ve.
- Misma semilla, misma superficie: la huella sale igual al calcular dos veces y al crear la ficha otra vez. La huella del planeta no depende del detalle (la semilla 574269131 con radio 10,000 dio 052598D5 con 4 × 4 y con 16 × 16).
- El planeta se ve entero desde 43,000 studs (radio 22,000) sin cortes por distancia.
- La Atmosphere del place (densidad 0.3) tapa el planeta visto desde lejos: se ve como una bola grisácea con el cielo encima. Sin ella se ve con sus colores. El panel trae «Atmósfera: Sin» solo para la prueba; lo definitivo va con el chat de iluminación (pendiente 14).
- La memoria en Studio siguió saltando (por ejemplo, −141.8 MB tras crear 1,536 trozos): no sirve para medir.
- El tamaño del trozo es la caja de sus puntos: el origen de cada malla va en el centro de esa caja (se comprobó el 15 nov que la pieza se dibuja con el origen de la malla, sin recentrar).

**Fase 2: mediciones del 16 nov** (en «Planetas», en Play de Studio; la memoria de Studio no sirve, la buena sale del juego publicado)

| Prueba | Resultado |
|---|---|
| Planeta entero, 4,000 · 4 × 4 (96 trozos) | 3.2 a 3.7 s con la cola de dos etapas (5.0 s con una sola etapa) |
| Ciclos, 3 vueltas, 4,000 · 4 × 4 | 4.1 a 4.6 s cada armado; al terminar, 0 piezas en la carpeta, presupuesto en 0 de 500,000, ninguna malla viva y ningún rechazo de Roblox |
| Recorrido, 4,000, 500 studs/s, 28 s | 408 trozos armados, 335 liberados, 34 cancelados antes de armarse; máximo 161,792 triángulos en pantalla; 14.4 trozos/s de media |
| Recorrido, 4,000, 1,000 studs/s, 31 s | 843 armados, 772 liberados, 52 cancelados; máximo 151,552 triángulos; 27 trozos/s; la cola no pasó de 8 una vez en marcha (68 al arrancar) |
| Recorrido, 22,000, 1,000 studs/s, 19 s | Trozos de unos 540 studs (nivel 6); 288 armados, 242 liberados; máximo 94,208 triángulos |

- La liberación funciona: al borrar o al pasar, las piezas se destruyen y sus triángulos vuelven al presupuesto. Después de cada prueba quedó todo en 0.
- Preparar el siguiente trozo mientras se hornea el anterior sube el ritmo de unos 20 a unos 27–30 trozos por segundo. Es el techo que pone Roblox al hornear en fila.
- A 1,000 studs/s la cola alcanza a cargar por delante con trozos de unos 400 studs. Lo que tarda es el arranque: al empezar se piden de golpe unos 70 trozos.
- La caché de datos llegó a su tope (31.9 de 32 MB, 571 trozos) y se quedó ahí: es memoria a propósito y con límite.
- La memoria total de Studio saltó entre −186 y +55 MB entre pruebas iguales, y en los ciclos subió unos 18 MB por vuelta sin que lo marcara ninguna etiqueta. Hace falta la medición en el juego publicado para saber si eso es de Studio o de Roblox (pendiente 30).
- Al recorrer el planeta, el cielo (Realistic Sky) no gira con el «arriba» del planeta: en el otro lado se ve el cielo de costado. Es de la fase 11 y del chat de iluminación.

**Fase 2 en el juego publicado** (16 nov, la corrió Miguel: dos veces «Ciclos» con 10 vueltas, radio 4,000, 4 × 4 trozos por cara, semilla 1278217660)

| Prueba | Memoria al empezar | Tras borrar, vueltas 1 a 10 | Al terminar | Armado por vuelta |
|---|---|---|---|---|
| Primera | 1,308.5 MB | 1,315.3 · 1,317.7 · 1,323.6 · 1,326.4 · 1,327.7 · 1,328.4 · 1,293.7 · 1,135.6 · 1,107.3 · 1,102.7 | 1,102.7 MB (−205.9) | 3.2 s (vuelta 7: 3.4 s; vuelta 8: 4.0 s) |
| Segunda | 1,068.1 MB | 1,070.1 · 1,060.4 · 1,041.1 · 1,047.0 · 1,036.0 · 1,036.9 · 1,039.0 · 1,034.0 · 1,034.7 · 1,012.3 | 1,012.4 MB (−55.8) | 3.2 a 3.3 s (vuelta 7: 8.9 s) |

- **No hay fuga**: tras 20 vueltas la memoria terminó por debajo de donde empezó. Roblox no devuelve la memoria al instante: en la primera prueba subió unos 2 MB por vuelta durante seis vueltas y después soltó de golpe unos 225 MB (vueltas 7 y 8).
- El planeta entero horneado (196,608 triángulos) suma unos 4 a 10 MB a la memoria del jugador mientras se ve.
- En el juego publicado se arma siempre en 3.2 s (30 trozos por segundo), igual que en Studio.
- Al terminar: presupuesto en 0, ninguna malla viva y ningún rechazo de Roblox; la caché reutilizó los datos (96 trozos, 5.4 MB).
- Miguel notó un tirón corto en la segunda prueba. Coincide con la vuelta 7, que tardó 8.9 s en vez de 3.2 s. En la primera, la vuelta más lenta (la 8, 4.0 s) coincidió con la caída grande de memoria, así que puede ser Roblox liberando memoria; también puede ser borrar las 96 piezas en un solo cuadro. Las pruebas todavía no miden el tiempo de cada cuadro.
- Falta el informe de «Recorrido» en el juego publicado.

**Cambio tras el tirón (16 nov, aprobado por Miguel: medir y repartir)**

- Las pruebas miden cada cuadro: el más lento, cuántos pasan de 50 y de 100 ms, y en qué momento (al armar, al calcular la huella, al borrar, esperando, al arrancar o en marcha). Sale en los informes de «Ciclos» y «Recorrido», en la línea de «Generar» y en vivo durante el recorrido.
- Las piezas que sobran ya no se destruyen todas en el mismo cuadro: van a una cola de liberación en `PlanetRuntime` que destruye 8 por cuadro (96 piezas en unos 12 cuadros, 0.2 s) y devuelve sus triángulos al presupuesto al destruirlas. La carpeta se borra después de sus piezas.
- En Play de Studio, sin nada más corriendo, el recorrido a 1,000 studs/s dio 3 cuadros de más de 50 ms, todos al arrancar (el peor, 129 ms); en marcha, el más lento fue de 47 ms, y al borrar, de 34 ms. En «Ciclos» Studio dio cuadros lentos incluso esperando sin hacer nada (77 ms), así que los cuadros de Studio tampoco sirven para medir: hace falta el juego publicado.

**Fase 2 en el juego publicado, cierre** (16 nov, Miguel)

| Prueba | Resultado |
|---|---|
| Recorrido, versión anterior (semilla 1278217660, 1,000 studs/s, 101.5 s) | 2,519 trozos armados, 2,459 liberados, 234 cancelados, ninguno fallido; 24.8 trozos/s; máximo 151,552 triángulos; memoria 1,277.2 → máxima 1,315.6 → 1,210.1 MB (−67.1) |
| Ciclos, versión nueva (semilla 4259897460, 10 vueltas, 55.5 s) | Tras borrar: 1,618.0 · 1,624.6 · 1,623.9 · 1,624.9 · 1,642.2 · 1,642.6 · 1,642.7 · 1,644.9 · 1,643.9 · 1,627.2 MB; de 1,606.3 a 1,627.3 MB (+20.9). 3.2 a 3.3 s por vuelta. 3,329 cuadros a 60 por segundo: uno solo de más de 50 ms (55 ms, al armar); al borrar, el más lento 19 ms |
| Recorrido, versión nueva (misma semilla, 1,000 studs/s, 121.3 s) | 3,221 trozos armados, 3,147 liberados, 68 cancelados, ninguno fallido; 26.5 trozos/s; máximo 151,552 triángulos; memoria 1,636.3 → máxima 1,703.2 → 1,675.3 MB (+39.0, de los que unos 26 MB son la caché que se llenó hasta su tope). 7,402 cuadros a 60 por segundo: uno solo de más de 50 ms (106 ms, en marcha); al arrancar, el más lento 26 ms; al borrar, 19 ms |

- **La Fase 2 cumple su condición**: tras 20 vueltas de Ciclos y más de 5,700 trozos armados y liberados en los recorridos, la memoria no crece sin parar. Sube un poco, se queda en una meseta y Roblox la suelta de a ratos; en tres de las cinco pruebas terminó más o menos donde empezó o por debajo.
- **El tirón desapareció** con el borrado repartido: borrar el planeta entero ya no pasa de 19 ms por cuadro, y Miguel no notó tirones.
- Miguel vio en el MicroProfiler, durante el recorrido, picos de memoria altos pero muy raros (uno de vez en cuando). Coincide con el único cuadro de 106 ms en 2 minutos. Puede ser la recolección de basura de Lua (la caché llena retira datos viejos todo el rato) o el propio Roblox; se vigila en la fase 3 (pendiente 32).
- El ritmo en el juego publicado es de 25 a 27 trozos por segundo en el recorrido y 30 al armar el planeta entero.

**Fase 3: mediciones del 16 nov** (en «Planetas», en Play de Studio; color «Nivel», distancia de cambio ×2)

| Prueba | Resultado |
|---|---|
| Radio 4,000, quieto a unos 1,000 studs | 156 trozos (niveles 2 a 5), 359,424 triángulos, todo cargado en 6.5 s |
| Radio 10,000, quieto a unos 1,000 studs | 500 trozos (lejos, 164 de 8 × 8 y 192 de 16 × 16 celdas; cerca, niveles 4 a 6), 486,144 triángulos, 17.8 s |
| Radio 22,000, quieto a unos 1,000 studs | 1,362 trozos (282 de 4 × 4, 756 de 8 × 8 y 172 de 16 × 16; cerca, niveles 5 a 7), 623,488 triángulos, 46.5 s |
| Radio 4,000, sobrevuelo a 300 studs, 500 studs/s | Cerca de la cámara, niveles 5 y 6 (el 6 es el máximo a esa altura); unos 200 trozos y 460,000 triángulos; 25 a 27 cambios por segundo |
| Radio 4,000, sobrevuelo a 20 studs, 250 studs/s | Llega al nivel 7 (celdas de 1.5 studs) |
| Radio 22,000, sobrevuelo a 300 studs, 250 studs/s | Cerca, niveles 8 y 9; unos 1,200 trozos y de 810,000 a 830,000 triángulos |
| Comprobar en pleno vuelo | 0 solapes; de 0 a 2 zonas sin dibujar, que duran un momento en el horizonte; los faldones tapan todos los saltos (hasta 4.7 studs entre un nivel y el siguiente con radio 4,000, y 58.6 con dos niveles en los trozos lejanos de 22,000) |
| Actualización del árbol | 1 a 1.5 ms con radio 4,000 (unos 850 nodos) y 2 a 4 ms con 22,000 (unos 8,000 nodos) |

- La primera versión esperaba a tener listo todo lo que había debajo de un trozo antes de cambiarlo, y en vuelo se quedaba en el nivel 2. Ahora avanza un paso cada vez y el detalle sigue a la cámara.
- El tope de 500,000 de la Fase 2 se quedaba corto: a 300 studs de altura el quadtree quería unos 480,000 triángulos y el detalle cercano se frenaba. Miguel lo subió a 1,000,000.
- El trozo más grueso no puede pasar de 2,048 studs, así que con 10,000 y 22,000 studs lo lejano iba en muchos trozos de 32 × 32: 958,000 triángulos con 10,000 (el tope lleno y sin detalle cerca) y 2.9 millones con 22,000 (844 zonas sin dibujar). Con menos celdas lejos (decidido por Miguel) cabe.
- El ritmo lo pone Roblox: arma de 27 a 30 trozos por segundo, sea cual sea su tamaño. A 500 studs/s y 300 studs de altura el detalle cercano va a ratos un nivel por detrás. Ordenar el armado según dónde estará la cámara en 1 s lo mejoró: antes llegaba a verse el nivel 4 junto a la cámara; ahora, el 5 y el 6. Con 22,000 studs, llenar todo el horizonte a baja altura tarda unos 45 s (aceptado por ahora; pendiente 34).
- **Studio se congela tras miles de trozos armados en la misma sesión**: cuadros de 1 a 26 s, en el jugador y en el servidor a la vez. Pasa también con el «Recorrido» de la Fase 2 (a los ~6,000 trozos), así que no viene del quadtree: el árbol tarda menos de 5 ms por actualización. Al reiniciar la partida se va, pero a lo largo de la sesión fue llegando antes (la última vez, a los ~2,000 trozos), y Studio ya estaba en 2,300 MB en reposo. En la Fase 2 no se vio porque nunca se pasó de 3,300 trozos (pendiente 33).

**Fase 3 en el juego publicado** (16 nov, Miguel)

| Prueba | Resultado |
|---|---|
| Recorrido (Fase 2), 4,000, 1,000 studs/s, 315.6 s, con Studio y otras apps abiertas | 7,861 trozos armados y 7,792 liberados, ninguno fallido; 24.9 trozos/s; memoria 1,302.1 → máxima 1,377.4 → 1,226.2 MB (−75.9). 18,410 cuadros a 58 por segundo: 17 de más de 50 ms y el peor de 1,120 ms |
| Quadtree, 4,000, sobrevuelo, 304.5 s, igual | Todo cargado a los 8.2 s; 7,560 trozos armados y 19,744 pedidos cancelados; máximo 156 trozos; memoria +11.7 MB; 59 cuadros por segundo; 8 de más de 50 ms y el peor de 1,943 ms |
| Quadtree, 22,000, justo después, igual | Congelado como minuto y medio al cargar (un cuadro de 85 s); nunca terminó de cargar |
| Quadtree, 22,000, quieto, con Studio cerrado y la memoria del PC al 51–53 % | **Bien**: todo cargado a los 50.2 s, 1,364 trozos y 0 zonas sin dibujar, 60 cuadros por segundo, el peor de 72 ms; 32 pedidos cancelados (con la versión que solo pide las divisiones más cercanas); memoria 1,553.1 → 1,647.2 MB |
| Quadtree, 22,000, sobrevuelo a 300 studs y 250 studs/s, con Studio cerrado | **Se colgó casi 3 minutos** al poco de empezar a volar y Roblox terminó cerrándolo. La memoria del PC estaba al 55 %; Roblox usaba un solo núcleo y su memoria bajaba durante el cuelgue (1,743 → 1,343 MB) |

**Registro de Roblox del cuelgue** (copiado por Miguel): un horneado nuestro tardó 16.6 s y la creación de su pieza 166 s; mientras tanto Roblox avisó de que sus propios scripts (la pestaña de memoria de la consola F9 y un paquete interno) llevaban más de 15 y 30 s sin soltar, detectó el cuelgue y lo cerró. **No es nuestro código ni falta de RAM**: Roblox se queda atascado, con toda probabilidad liberando mallas ya destruidas. Las pruebas con Studio abierto también sufrían por la memoria del PC (16 GB, con Studio, el juego y varias apps abiertas). Lo que dispara el atasco se investiga en Studio (pendiente 33).

**En Studio** (16 nov): ninguna llamada nuestra medida (armar, hornear, crear, colocar, mostrar, ocultar, destruir) pasó de 50 ms durante los parados; el MicroProfiler mostró la imagen a 60 cuadros por segundo mientras el juego estaba parado; y tras armar y destruir unos 2,600 trozos desde la consola, sin el quadtree y sin piezas, hubo parados de 1.5 a 19 s mientras Studio soltaba memoria. Cambio hecho: el quadtree solo pide las divisiones más cercanas (64 trozos en cola como mucho) y quedan avisos de llamadas lentas en la consola.

**Fase 3, versión con cámara, horizonte real y tope de 600** (16 nov, Play de Studio en una sesión ya larga; semilla 1521289797, radio 22,000, color «Altura», distancia ×2)

| Prueba | Resultado |
|---|---|
| Carga quieto a unos 300 studs | Todo cargado en **21.4 s** (antes 46.5 s en Studio y 50.2 s publicado); 600 trozos, 513,280 triángulos; el tope dejó sin dibujar 263 trozos más allá de 12,871 studs; suelo de −575 a +592 studs; cuadro más lento 40 ms; actualización del árbol 3.5 ms (la más lenta 12.9 ms). La carpeta quedó en `Workspace.Camera` |
| Sobrevuelo «Baja · 300», 250 studs/s, unos 2 min | 510 a 560 trozos, 760,000 a 800,000 triángulos; cerca, niveles 8 y 9; el tope cortó lo que quedaba a más de 7,400 a 8,900 studs (horizonte calculado 12,400 a 13,500); de 6 a 13 zonas sin dibujar mientras carga; 22 a 24 cambios/s. Cuadros: el peor de 805 ms y 98 de más de 50 ms. Visualmente, sin huecos en el horizonte |
| Sobrevuelo «Suelo · 20», justo después | **Studio se colgó otra vez**: cuadros de 13 s y 30 s y después uno de **5 min 22 s** (Studio dejó de responder a la conexión; siguió abierto). Durante los parados hubo horneados de 9 a 37 s y creaciones de pieza de 13 a 30 s en curso, y Roblox avisó de que sus propios scripts (el Assistant de Studio y el Scheduler de CorePackages) llevaban demasiado tiempo sin soltar |

- Las tres medidas funcionan: la carga es más del doble de rápida, el tope se respeta y lo que corta está casi siempre tapado por el propio planeta (el horizonte se calcula con el suelo más bajo, así que es generoso).
- **No quitan el cuelgue en Studio.** Coincide con lo de antes: aparece tras miles de trozos armados y destruidos en la misma sesión, con 500 a 600 trozos vivos y también sin ninguno (la prueba de consola de arriba). La cuenta que importa parece ser cuántos trozos se han creado y destruido, no cuántos hay en pantalla.
- Lo que vale es la prueba en el juego publicado con Studio cerrado (pendiente 33).

**Fase 3, repetición en Studio** (21 nov, Studio 0.748.0.7481526 recién abierto, el mismo código del 16 nov; misma semilla y ajustes; Studio daba errores de red al descargar assets, `HttpError: Unknown`)

| Prueba | Resultado |
|---|---|
| Carga quieto | 22.0 s, 600 trozos, 513,280 triángulos (igual que el 16 nov) |
| «Baja · 300», unos 2 min | 518 a 662 trozos en pantalla (el tope cuenta los trozos queridos; en los cambios hay algunos más), 710,000 a 830,000 triángulos; de 5 a 19 cambios/s; el peor cuadro 1.3 s |
| «Suelo · 20», unos 4 min | El peor cuadro de 2.6 s hasta que, a los ~2.5 min, Roblox se paró **32 s**. Antes del parado ya había horneados y piezas de 1 a 5 s, y construcciones de malla en Lua de hasta 3.3 s (normalmente 5 ms) |
| Informe al parar | 397.9 s; 4,751 trozos armados, 7,304 pedidos cancelados, 0 fallidos; máximo 673 trozos y 847,424 triángulos; memoria de Studio 1,770 → 1,059 MB; 26 cuadros por segundo de media, 491 de más de 50 ms, el peor de 32.3 s |

- El cuelgue sigue con la versión nueva de Roblox y en una sesión de Studio nueva, aunque fue más corto que el del 16 nov (32 s frente a 5 min).
- Pista nueva: también se frena el **Lua puro** (construir la malla), no solo las llamadas a Roblox. Eso apunta a que el hilo principal queda bloqueado por Roblox (al liberar lo horneado o en la recolección de basura de Lua), no a que una llamada nuestra sea lenta.
- Comparación con lo publicado: con radio 4,000 (unos 150 trozos vivos) se armaron 7,560 trozos en 5 min sin cuelgue; con 22,000 (600 a 1,364 vivos) se cuelga. Parece contar la combinación de **muchas piezas vivas** y **muchas creadas y destruidas**. Está sin confirmar.

**Experimento aislado del cuelgue** (21 nov, aprobado por Miguel; script temporal en Play, sin tocar el sistema ni guardar nada en el place). Cada corrida en un Play nuevo; a unos 28 trozos por segundo; trozos de 32 × 32 celdas con normales y color por vértice (2,048 triángulos), como los del planeta; piezas ancladas, sin colisión y dentro de la cámara.

| Corrida | Qué hace | Resultado |
|---|---|---|
| 1 · Completo, 150 vivas (Studio con una sesión larga) | Cada trozo: malla, horneado, pieza nueva; se destruye la más vieja al pasar de 150 | **Se colgó a los 4,577 trozos**: parados de 24, 40, 12.7, 15.3, 8.5, 2 y 16.8 s, uno tras otro. Las sondas de Lua (cálculo puro, con creación de tablas y lecturas de Roblox) nunca pasaron de 6 ms |
| 2 · Solo hornear | 6,000 horneados que no se usan en ninguna pieza | **Sin cuelgue** (peor cuadro 157 ms) |
| 3 · Piezas sin hornear | La pieza se crea desde la malla viva y después se destruye la malla | La pieza **queda invisible**: hace falta hornear |
| 4 · Piezas reutilizando lo horneado | 20 mallas horneadas al principio; 6,000 piezas creadas y destruidas con ellas, 150 vivas | **Sin cuelgue** y sin tirones (peor cuadro 25 ms) |
| 5 · Completo, 150 vivas, Studio recién abierto | Igual que la 1 | 6,000 trozos **sin cuelgue**, pero los horneados se fueron haciendo más lentos (peor cuadro 188 ms; 67 de más de 50 ms) |
| 6 · Completo con mallas de 8 × 8 (128 triángulos), en el mismo Studio | Igual, con trozos 16 veces más pequeños | **Se colgó a los 4,711 trozos** (30 y 40 s) |

Conclusiones:

- **Ni hornear por sí solo ni crear y destruir piezas por sí solo cuelgan a Roblox.** Lo que lo cuelga es crear muchas mallas horneadas **distintas**, usarlas en una pieza y destruirlas.
- **Cuenta el número de mallas distintas, no su tamaño** (las de 128 triángulos colgaron igual que las de 2,048), **ni cuántas piezas hay vivas** (con 150 se colgó).
- En Studio, el límite aparece hacia los **4,600 a 4,700 trozos por partida**, y parece acumularse también a lo largo de la sesión de Studio (la corrida 5, en un Studio recién abierto, pasó de 6,000). Una vez que empieza, se repite casi en cada horneado.
- Durante el parado, nuestro Lua no está lento: es Roblox el que tiene parado el hilo principal; el horneado o la pieza que estaba en curso termina cuando acaba el parado.
- En el juego publicado el límite parece más alto (con radio 4,000 pasaron unos 15,000 trozos en una sesión sin cuelgue), pero con 22,000 se colgó antes. Falta la prueba publicada con la versión nueva.
- Consecuencia para el diseño: lo que hay que bajar es **cuántas mallas distintas se hornean por minuto** (trozos más grandes, reutilizar lo ya horneado al volver a una zona, menos cambios de detalle), y avisar a Roblox con esta prueba.

**Mallas selladas reescritas en su sitio** (21 nov, aprobado por Miguel; mismo tipo de script temporal)

| Prueba | Resultado |
|---|---|
| Cuántas caben | **39 mallas selladas de 32 × 32** (unos 80,000 triángulos); la 40 devolvió vacío. Cada una lleva su pieza, creada desde la malla sellada |
| 6,000 reescrituras | Un grupo fijo de 36 mallas selladas con su pieza; en cada cuadro se reescribe una (1,089 alturas, colores y normales). **Sin cuelgue**: peor cuadro 65 ms, 4 de más de 50 ms en 100 s; reescribir tarda **0.7 ms de media** (5 ms la que más), frente a unos 35 ms de construir y hornear un trozo nuevo; la memoria no se movió. Esto, en un Studio que ya se había colgado con mallas horneadas en una partida anterior |
| Se ve bien | La pieza dibuja enseguida la malla reescrita, también si los puntos salen de la caja original (se probó el doble de grande y 100 studs más arriba). El tamaño de la pieza (`Size`) no cambia: hay que vigilar que Roblox no la recorte de la vista por esa caja vieja |
| Ojo con el orden de los triángulos | Si los puntos se escriben reflejados (por ejemplo, cambiando dos ejes), los triángulos quedan mirando hacia dentro y la pieza no se ve. Los trozos de las seis caras tienen que escribirse con la misma orientación del grupo |

- **Reescribir mallas selladas no cuelga a Roblox** y es mucho más barato que hornear. El límite es el presupuesto sellado: unos 36 a 39 trozos de 32 × 32 a la vez.
- Sirve para el anillo más cercano del nivel más fino, que es el que más cambia al moverse. Ahí también caerá el terreno que se excava (fase 15), que de todos modos iba sellado.

**Fase 3b: primera medición con el anillo** (21 nov, Studio, en la misma sesión de los experimentos; radio 4,000, semilla 1521289797, sobrevuelo a 20 studs y 250 studs/s, 137.7 s)

| Medida | Resultado |
|---|---|
| Huecos del anillo | 25 (tras guardar sitio para las 2 mallas vivas del horneado); se llenaron todos en cuanto se bajó a ras de suelo |
| Trozos armados | 3,376: **3,026 horneados** (1,319 por minuto) y **350 en el anillo** (10 %) |
| Armados por nivel | 2: 244 · 3: 248 · 4: 390 · 5: 577 · **6: 1,141** · 7: 426 horneados + 350 en el anillo |
| Cuadros | 52 por segundo de media, 164 de más de 50 ms, el peor de 376 ms; sin huecos al parar |

- **El anillo funciona pero ahorra poco**: con 25 huecos solo cubre el 10 % de lo que se arma. Hay unos 56 trozos del nivel más fino en pantalla y cada uno ocupa su hueco toda su vida, así que la mitad del nivel 7 se sigue horneando. Y el que más se hornea no es el nivel más fino sino **el anterior** (nivel 6: 1,141 contra 776).
- Con radio 4,000 y a 250 studs/s la cámara da la vuelta al planeta en unos 100 s, por eso también se rehacen mucho los niveles gruesos (2 a 4: 882 trozos).
- Cuenta propia (sin medir todavía): al unirse cuatro trozos en su padre, el padre se vuelve a hornear porque se destruyó al dividirse. Eso es más o menos 1 de cada 5 horneados en vuelo recto, y más cuando la cámara va y vuelve.
- Al terminar esta medición Studio se volvió a colgar: en esa sesión ya se llevaban más de 13,000 trozos horneados entre experimentos y pruebas.

**Fase 3b: piezas guardadas para reusar** (21 nov, aprobado por Miguel: «guardar piezas para reusar»; Studio recién abierto, mismo vuelo que arriba: radio 4,000, a 20 studs y 250 studs/s, 132.8 s)

| Medida | Solo anillo | Anillo y piezas guardadas |
|---|---|---|
| Horneados | 3,026 (1,319 por minuto) | 2,984 (1,348 por minuto) |
| Escritos en el anillo | 350 | 1,103 |
| Piezas guardadas que se volvieron a usar | — | 676 (hasta 122 guardadas a la vez, 250,000 triángulos) |
| Trozos puestos en pantalla | 2,954 | **4,377 (+48 %)** |
| Horneados por trozo puesto en pantalla | 1.02 | **0.68 (−33 %)** |
| Nivel 7 | 426 horneados + 350 anillo | 297 horneados + 1,103 anillo |
| Cuadros | 52 por segundo; 164 de más de 50 ms; el peor 376 ms | 58 por segundo; 33 de más de 50 ms; el peor 201 ms |

- **Un tercio menos de horneados por cada trozo que sale en pantalla**, y el juego va más suave.
- Los horneados por minuto no bajan: a 250 studs/s y a ras de suelo la cola nunca se vacía (siempre hay 60 a 120 trozos esperando) y Roblox hornea unos 23 por segundo sin parar. Lo que se ahorra se convierte en más detalle a tiempo, no en menos horneados. Caminando o volando despacio la cola sí se vacía, y ahí el ahorro baja directamente los horneados.

**Fase 3b en el juego publicado** (21 nov, Miguel; con Studio cerrado; semilla 1521289797, distancia ×2, velocidad 250)

| Sesión | Resultado |
|---|---|
| 1 · Radio 22,000, «Baja · 300», 369.6 s | Todo cargado a los 23.1 s. **5,408 horneados** (878 por minuto), 1,122 escritos en el anillo y 2,206 piezas guardadas reusadas; 8,032 trozos puestos en pantalla. **Sin cuelgue**: 52 cuadros por segundo, el peor de 232 ms, 339 de más de 50 ms. Máximo 600 trozos y 635,904 triángulos; el tope de triángulos frenó hasta 288 divisiones. Memoria del juego 1,545 → 1,730 MB (Roblox 1,546 → 1,732 MB). Por nivel: 5 con 8×8: 821 · 5 con 16×16: 886 · 5: 242 · 6: 559 · 7: 970 · 8: 1,609 · 9: 321 horneados + 1,122 en el anillo |
| 2 · Radio 4,000, «Suelo · 20», 564.3 s | **13,515 horneados** (1,437 por minuto), 5,195 escritos en el anillo y 3,017 reusadas; 19,867 trozos puestos en pantalla. **Sin cuelgue**: 60 cuadros por segundo, el peor de 615 ms y solo 7 de más de 50 ms. Memoria 1,663 → 1,774 MB (+110 MB). Por nivel: 2: 593 · 3: 889 · 4: 1,664 · 5: 2,656 · 6: 5,794 · 7: 1,919 horneados + 5,195 en el anillo |

- **En el juego publicado ya no se cuelga mientras se juega**, ni siquiera con 13,515 mallas horneadas distintas en una sesión (casi tres veces lo que colgaba Studio). El límite de unos 4,600 es de Studio, o el del juego está mucho más alto.
- **Al salir del juego, Roblox se congeló más de 1 minuto** (Miguel). Lo más probable es que al cerrar libere de golpe todas las mallas horneadas de la sesión (pendiente 37).
- Miguel vio, rara vez y por poco tiempo, **trozos negros**, pequeños y muy grandes, durante el sobrevuelo. Lo más probable es que sean piezas guardadas que se vuelven a mostrar (y quizás del anillo recién reescritas) antes de que Roblox las tenga listas (pendiente 38).
- No se hizo la parte a ras de suelo con radio 22,000 (pendiente 39). Afecta poco: con 22,000 a 300 studs y con 4,000 a ras de suelo, Roblox ya horneaba a tope.

**Mallas: prueba del 15 nov** (en «Planetas», modo edición)

- Una pieza de malla generada admite a la vez color por vértice y un MaterialVariant del paquete, sin coordenadas de textura.
- Una pieza de 1,152 triángulos tarda de 3 a 10 ms en construirse como malla y de 0.5 a 5 ms en crearse como pieza con colisión de caja.
- Dos piezas del mismo trozo con materiales distintos encajan sin hueco.
- La transparencia por vértice (`AddColor` con alfa) se dibuja en una pieza con `Transparency` mayor que 0.
- `EditableMesh` admite huesos: `AddBone` pide `Name`, `CFrame` y `Virtual`, y acepta `ParentId`; los pesos van con `SetVertexBones` y `SetVertexBoneWeights`. La pieza no trae instancias Bone: hay que crearlas con los mismos nombres, y moverlas con `Bone.Transform` deforma la malla.

**Mallas: documentación** (citada en 06)

- Cada malla editable admite como mucho 60,000 vértices y 20,000 triángulos, y el cliente tiene un presupuesto de memoria para ellas.
- Sellar es crear una copia de tamaño fijo (`CreateEditableMeshAsync` con `FixedSize`). Hornear es convertirla en contenido fijo (`CreateDataModelContentAsync`).

**Mallas: mediciones del 12 nov** (prototipo anterior, en Play, en el PC de Miguel; hay que repetirlas en la Fase 0)

- Selladas a tamaño fijo, el cliente se quedó sin presupuesto hacia los 70,000 triángulos en total.
- Horneadas como contenido fijo llegaron a 2.65 millones de triángulos sin encontrar tope.
- La colisión precisa tardó de 0.1 a 13 s por trozo. La colisión por defecto dio un error medio de 1 a 1.7 studs y máximo de 4 a 8.
- Una malla editable viva del servidor no se dibuja en los clientes; el contenido fijo sí.
- Publicar pide activar «Mesh / Image APIs»; la cuenta dueña de Starwake tiene la verificación de identidad.

**Presupuesto de mallas del jugador**

- Roblox reserva en el equipo de cada jugador una cantidad fija de memoria para las mallas creadas o editadas por código. La documentación revisada el 15 nov no dice cuánto es ni si cambia según el equipo; lo que se sabe sale de la medición del 12 nov (arriba).
- Si se acaba, crear o sellar una malla devuelve vacío (nil), sin error (Fase 0, 15 nov). Sin control, eso es un trozo que no aparece: un agujero en el suelo.
- Solución **(propuesta)**, que se mide en la Fase 0:
  1. El quadtree mantiene el total de triángulos casi constante, sea cual sea el tamaño del planeta.
  2. Un gestor del presupuesto cuenta lo que usa y no pide más de lo que queda. Si una malla nueva no cabe o falla, se queda la versión anterior, más simple, y nunca un agujero. Si se aprieta, baja primero el detalle de lo lejano y de lo decorativo (pasto, capa de materiales, olas).
  3. Sellar lo que tiene que cambiar y hornear lo que ya no cambia, si sellar no alcanza (regla del 15 nov). Hornear no tuvo tope en la medición del 12 nov.
- **Hecho en la Fase 2 (16 nov)**: el punto 2 es `MeshBudget` con el `ChunkScheduler` (tope de 500,000 triángulos horneados, 1,000,000 desde la Fase 3, y 2 mallas vivas; el vacío de Roblox vuelve a la cola).
- **Hecho en la Fase 3 (16 nov)**: el punto 1 y quedarse con la versión anterior. El quadtree mantiene el total acotado y, si una división no cabe, el trozo más grueso se queda en pantalla; las divisiones solo llenan hasta el 85 % del tope y el resto queda para tapar huecos y unir.

**Terrain de Roblox** (ya no es el suelo; se guarda por si sirve para el agua o las cuevas de las fases finales)

- Expanded Terrain funciona en Studio en «Planetas». Hay 62 huecos de material (del 2 al 63) que se configuran con `Terrain:SetMaterialSlot`, y los vóxeles se pintan por número de hueco con `WriteVoxelChannels` y `SolidMaterialIndex`.
- El pasto decorativo sale en un hueco con base Grass y toma su color.
- El agua tiene un solo aspecto por place.
- El material base decide la forma: Rock y Basalt salen angulosos; Sand, Ground, Snow y Grass, lisos.

**Fase 4a.1: relieve v2, faldones y cálculo en paralelo** (22 nov, Studio)

- **Coste del relieve v2.** Crear la ficha tarda unos 13 ms (la calibración del mar, una vez por planeta). La altura de un punto, 1.2 µs (antes de 0.55 a 0.8). Un trozo de 32 × 32, de 4.7 ms (radio 4,000) a 5.2 ms (22,000); antes, 2.7 ms. Cada punto calcula su altura 3 veces (la suya y dos vecinas para la normal).
- **Mar.** Pedido 60 %, salió 60.0 %; 30 %, 30.0 %; 45 %, 45.0 %.
- **Costuras y repetición.** Con 96 trozos (radio 4,000) y 6,144 (22,000): 0 puntos de borde sin pareja, separación 0 en los datos y como mucho 0.004 studs en la malla; la misma huella al rehacer la ficha. El planeta entero con «Comprobar»: bordes cerrados y repetible.
- **Faldones.** Con el relieve nuevo, «Comprobar quadtree» marcaba trozos con el faldón más corto que el salto de dos niveles: 2 de 61 (radio 4,000, desde órbita) y 10 de 600 (22,000; saltos de hasta 341 studs frente a faldones de 270). Con el faldón a la medida se alargan el 3 % de los trozos gruesos de 22,000 y el 13 % de los de nivel 3 de 4,000. 6 de 1,536 trozos gruesos de 22,000 se acortan por el límite de 2,048 studs, como antes.
- **Prueba corta en paralelo** (script temporal en Play, borrado). 96 trozos de 32 × 32 con radio 22,000:
  - en el hilo principal: 3.71 s, 5.4 ms por trozo y 20 cuadros de más de 50 ms;
  - con 4 Actors: 0.18 s, 5.8 ms por trozo en otros hilos y unos 0.01 ms en el principal, sin ningún cuadro de más de 50 ms;
  - datos iguales bit a bit en los 96; los búferes pasan bien por el BindableEvent.
- **Vuelo de comparación** (radio 4,000, «Suelo · 20», 250 studs/s, semilla 1521289797, unos 92 s cada uno, en la misma sesión de Studio):

| Medida | Sin hilos | Con 4 hilos |
|---|---|---|
| Trozos puestos en pantalla | 3,220 | **3,469 (+8 %)** |
| Horneados por minuto | 1,438 | 1,578 |
| Cuadros | 58 por segundo; 47 de más de 50 ms; el peor de 121 ms | 59 por segundo; **3 de más de 50 ms**; el peor de 420 ms |
| Datos calculados en los hilos | — | 4,309 (para 3,295 trozos armados) |

- **Notas del vuelo de comparación.**
  - En el primer intento los hilos calculaban por adelantado hasta 12 pedidos cualesquiera, y el quadtree cancela tantos que se tiraba mucho (2,907 calculados para unos 1,000 armados). El juego iba peor. Se limitó a los 8 pedidos más urgentes que se pueden armar ya (`DATA_AHEAD`).
  - En otra vuelta con hilos hubo un cuadro de 5 s al cargar que no se repitió.
  - La memoria de Studio no sirve para comparar: salta de 900 a 2,000 MB entre partidas, con hilos y sin ellos.
- Con la Fase 3b (relieve v1, 21 nov), el mismo vuelo daba 33 trozos por segundo en pantalla; ahora, con el relieve v2 y 4 hilos, 38.

**Fase 4a.2: montañas** (22 nov, Studio)

- **Coste.** Un trozo de 32 × 32 tarda 5.1 ms de media y 6.9 ms el peor, en las cordilleras. Antes de las montañas tardaba de 4.7 a 5.2 ms. Va en los 4 hilos. En un sobrevuelo alto del radio 22,000, solo 1 cuadro pasó de 50 ms.
- **Costuras y repetición.** Con 96 trozos (radio 4,000) y 6,144 (22,000): 0 puntos sin pareja y la misma huella al rehacer la ficha. El mar medido con montañas sale entre 59.5 y 60.0 % (pedido 60 %).
- **Cuánto se ve.** Medido como la parte de la tierra más de 0.17 del relieve por encima de la meseta, es decir, las cumbres grandes:
  - con la distancia a la costa en 2: del 2 al 4 %, solo en el centro de los continentes;
  - en 1: del 7 al 8 %;
  - en 0.5: unos 10 %.

  Miguel vio el 2 y el 1 desde órbita y eligió **1** como valor por defecto.
- **Primer intento.** Con faldas de 3 anchos de plataforma, casi no salían montañas (0.7 % de la tierra). Se dejaron en 1 ancho, y el borde de la cordillera se centró en el corte de la máscara.
- **Unidades de la costa.** El valor continental «e» de la tierra, con 60 % de mar, tiene una mediana de 0.10 y llega a 0.4–0.5 como mucho. Sirve de referencia para cualquier ajuste medido desde la costa.

**Fase 4a.3: colinas, mesetas y dunas** (22 nov, Studio)

- **Coste.** Un trozo de 32 × 32 tarda unos 6.9 ms de media y 10.8 ms el peor; con la 4a.2 eran 5.1 y 6.9. Va en los 4 hilos. Crear la ficha tarda unos 27 ms (antes 14): la costa se busca dos veces y las 4 zonas se miden en la tierra.
- **Mar.** Pedido 60 %, salió entre 60.0 y 60.4 %; pedido 30 %, 30.4 %; pedido 80 %, 80.3 %. Todo con mesetas y colinas en mucha tierra.
- **Costuras y repetición.** Con 96 y 6,144 trozos: 0 puntos sin pareja y la misma huella al rehacer la ficha.
- **Vistas de prueba en Studio** (en modo edición: trozos sueltos armados y borrados después, con la atmósfera a 0 un momento y devuelta a 0.3):
  - **Mesetas.** Al principio los escalones se veían como líneas finas: el escalón ocupaba el 25 % de cada banda, unos 22° con radio 22,000. Se dejó en el 12 % y la meseta llega antes a su cima (`MESA_RISE` 0.25): ahora son escalones de unos 50°.
  - **Mesetas y montañas.** Salían escalones sobre las montañas, así que mesetas y dunas ya no salen dentro de las cordilleras.
  - **Dunas.** Al principio se medían por la distancia a lo largo de un eje: cerca de sus polos las crestas se separaban mucho (570 studs en vez de 120). Ahora se miden por el ángulo desde el eje, y la separación es la misma en todo el planeta; con radio 22,000 se ven crestas cada 120 studs, de 10 studs de alto.
- **Vuelo de comparación** (radio 4,000, a ras de suelo, 250 studs/s, misma semilla): 2,524 trozos en pantalla en 115 s, con **un cuadro de 24 s**. Antes de esta prueba se habían horneado en la misma sesión de Studio unas 1,170 mallas para las vistas en modo edición, más las de dos pruebas en Play: muy probablemente es el cuelgue de Studio tras miles de horneados (pendiente 33), no la 4a.3. Hay que repetirlo con Studio recién abierto (pendiente 42).

**Fase 4a.4: cráteres y cañones** (22 nov, Studio: pruebas en modo edición con copias de los módulos y una prueba corta en Play)

- **Coste.**
  - Altura de un punto, radio 22,000: 1.8 µs sin cráteres. Con cráteres, de 1.6 a 2.4 µs cuando los puntos vecinos caen en la misma celda (lo normal dentro de un trozo) y unos 4.6 µs en puntos sueltos al azar. Los cañones casi no cuestan (0.05 µs).
  - Un trozo de 32 × 32, radio 22,000, niveles 2 a 11: **de 8 a 10 ms con cráteres**, frente a 6.3 a 6.9 sin ellos (+1.5 a 3 ms, más en los trozos gruesos). Sin la memoria de la última celda, eran +2.5 a 3.7 ms. **Pasa de los 6 ms del plan** (la 4a.3 ya estaba en 6.9); va en los 4 hilos (pendiente 43).
  - Crear la ficha: unos 40 ms (antes 27); 60 ms con cráteres de 20 a 6,000 studs, densidad 1 y radio 40,000.
- **Mar.** Pedido 60 %: salió entre 60.0 y 60.2 % con los valores por defecto (radios 500, 4,000, 22,000 y 40,000) y 60.2 % con los cráteres al máximo. Con todos los ajustes al máximo salía 62.0 %; al meter los cañones en la segunda pasada de la costa, 60.3 %. Pedido 0 %: 0.1 %; pedido 90 %: 90.1 %.
- **Cuántos y cómo de hondos** (radio 22,000, valores por defecto, 20,000 puntos al azar):
  - Con densidad 0.15, el 13 % de la superficie cae dentro de algún cráter; con densidad 1, el 68 %.
  - Las redes tienen 13, 40 y 118 celdas por lado de cara, para cráteres de 513 a 1,500, de 175 a 513 y de 60 a 175 studs.
  - Lo más hondo medido: 125 studs bajo el suelo de alrededor; bordes de hasta 40 studs.
  - Los cañones cortan el 3.7 % de la tierra (sus zonas, el 20 %), hasta 165 studs de hondo. El fondo nunca quedó a menos de 0.02 del relieve (22 studs) sobre el mar: 0 fallos.
- **Costuras y repetición.**
  - El resultado no depende del orden en que se piden los puntos: 3,000 puntos pedidos al derecho y al revés, 0 diferencias.
  - Caminos a pasos de 2 studs con densidad 1: 60,000 puntos al azar y 120,000 cruzando bordes y esquinas de las caras del cubo. El salto mayor fue de 2.7 studs por paso, la pendiente del borde de los cráteres pequeños. Sin cortes.
  - En Play, los hilos de cálculo dan los mismos datos bit a bit que el hilo principal (3 trozos, densidad 1).
- **Prueba corta en Play.** La ficha muestra «CRÁTERES» y «CAÑONES» con sus 9 ajustes y la nota en studs. Sin errores. El aviso de Roblox «Failed to create EditableMesh … memory budget limits» al empezar es el anillo sellado, que hace mallas hasta que no caben más (25 en Studio): es esperado y ya salía antes.
- **Vistas en Studio** (modo edición, 36 horneados; atmósfera a 0 un momento y devuelta a 0.3; todo borrado después):
  - **Cráteres.** Se ven bien. Los grandes tienen cuenco, borde, fondo plano y pico; los pequeños son cuencos simples, también sobre las mesetas. Un cráter grande en tierra baja tiene el fondo bajo el nivel del mar (azul con el color de prueba): cuando llegue el mar (4d.1) será un lago dentro del cráter.
  - **Cañones.** Con trozos de nivel 5 y 6 (celdas de 34 y 17 studs), las paredes en escalones se ven dentadas. El escalón ocupa el 12 % de cada banda, como en las mesetas, y con las paredes estrechas de los cañones eso da unos 8 studs de ancho para 82 de alto, menos que una celda. Una prueba con el escalón al 40 % de la banda lo suaviza un poco. **Miguel eligió el 40 % para los cañones** (pendiente 44). Con ese cambio: mar igual (60.06 %), los cañones cortan el 4.1 % de la tierra y el fondo sigue sin bajar de 0.02 del relieve sobre el mar; un trozo de nivel 8, 7.9 ms.
- **Vuelo de comparación con Studio recién abierto** (pendiente 42; 22 nov, 16:56; radio 4,000, «Suelo · 20», 250 studs/s, semilla 1521289797, distancia ×2, color «Altura»; unos 90 s de vuelo y 20 s quieto, con la 4a.4 puesta):

| Medida | 4a.1 con 4 hilos (92 s) | 4a.3 (115 s, Studio con muchos horneados) | **4a.4, Studio recién abierto (113 s)** |
|---|---|---|---|
| Trozos puestos en pantalla | 3,469 (38 por segundo) | 2,524 | **3,987 (35 por segundo)** |
| Horneados por minuto | 1,578 | — | 1,508 (2,837 horneados, 945 escritos en el anillo, 580 piezas reusadas) |
| Cuadros | 59 por segundo; 3 de más de 50 ms; el peor 420 ms | un cuadro de 24 s | **60 por segundo; 3 de más de 50 ms, todos al cargar; el peor 129 ms; en marcha, el peor 19 ms** |
| Datos calculados en los hilos | 4,309 | — | 4,748 (para 3,782 trozos armados) |

  - **El cuadro de 24 s de la 4a.3 era el cuelgue de Studio**, no el código: con Studio recién abierto no aparece.
  - Los cráteres no se notan en el vuelo: como los trozos se calculan en los 4 hilos, los 8 a 10 ms por trozo no frenan el cuadro, y el ritmo lo sigue poniendo Roblox al hornear.
  - Otros datos del informe: mar medido 60.1 %; suelo de −200 a +158 studs; máximo 254 trozos y 585,216 triángulos; el tope de triángulos frenó hasta 9 divisiones; árbol de 540 nodos, actualización más lenta 2.7 ms; 0 zonas sin dibujar al parar; 0 fallidos.

**Fase 4b.1: clima** (22 nov, Studio: pruebas con copias de los módulos en modo edición y una prueba corta en Play)

- **Coste.**
  - El clima de un punto tarda 0.5 µs y se calcula una vez por punto. Un trozo de 32 × 32 con radio 22,000 tarda de 8.4 a 11 ms, contra 7.9 a 10 antes. Va en los 4 hilos.
  - Crear la ficha: unos 60 ms (antes 40). La calibración de la humedad evalúa el relieve en las 4,096 direcciones (unos 20 ms).
  - Cada trozo guarda 8.7 KB más (67 KB en total con 32 × 32).
- **Humedad media exacta.** Pedida 0, 10, 50, 80 y 100 %: medida 0.00, 0.10, 0.50, 0.80 y 1.00. También con 90 % de mar y sin mar. En 6,000 puntos al azar sale a menos de 1 punto de lo pedido.
- **Temperatura** (valores por defecto): ecuador unos 32 °C y polos unos −18 °C a nivel del mar. En tierra va de unos −33 a 35 °C, con la altura y el ruido.
  - Con la semilla 777 y radio 22,000, el 31 % de la tierra queda bajo 0 °C, el 15 % por debajo de 0.25 de humedad y el 15 % por encima de 0.75.
- **Reparto por latitud** (semilla 1521289797, radio 22,000, 40,000 puntos, solo tierra):

| Latitud | Temperatura media | Humedad media | En la costa | Tierra adentro |
|---|---|---|---|---|
| 0–10° | 27.7 °C | 0.72 | 0.83 | 0.62 |
| 10–20° | 24.5 °C | 0.48 | 0.62 | 0.39 |
| 20–30° | 19.2 °C | 0.30 | 0.40 | 0.20 |
| 30–40° | 11.6 °C | 0.31 | 0.39 | 0.19 |
| 40–50° | 2.7 °C | 0.47 | 0.61 | 0.37 |
| 50–60° | −5.1 °C | 0.66 | 0.80 | 0.60 |
| 60–70° | −14.0 °C | 0.63 | 0.81 | 0.58 |
| 70–80° | −21.0 °C | 0.43 | 0.64 | 0.39 |
| 80–90° | −20.7 °C | 0.28 | 0.38 | 0.22 |

  Ecuador húmedo, franjas secas hacia los 20–40°, húmedo hacia los 50–70° y polos secos, con la costa siempre más húmeda que el interior. Con esa semilla el eje de los polos sale casi vertical (0.06, 0.99, −0.11), así que lo alto del planeta queda cerca de un polo.
- **Identidad y repetición.** Cambiar un ajuste del clima da otra identidad (no se reusan datos viejos). Rehacer la ficha con `paramsOf` da el mismo planeta. En Play, los hilos dan los mismos datos bit a bit que el hilo principal, temperatura y humedad incluidas (3 trozos).
- **Prueba corta en Play.** La ficha muestra «CLIMA» con sus 10 ajustes y la nota («A nivel del mar, el ecuador ronda los 32 °C y los polos los −18 °C…»), y el panel tiene la segunda fila de COLOR. Sin errores. El quadtree con color «Temperatura» cargó bien (66 trozos en 6.7 s).
- **Sin vista todavía.** Durante esta prueba el visor 3D de Studio dejó de dibujar: el cielo y el planeta salían negros en Play y en modo edición, también la vista normal del personaje, mientras el panel sí se veía. Una vista de prueba en modo edición (96 horneados) se borró sin poder verla. No viene del código: no hay errores, los trozos están en su sitio y el cielo también sale negro. Probablemente la ventana de Studio estaba minimizada o tapada.
- **Vistas del clima** (22 nov, 17:45, con Studio dibujando otra vez; modo edición, radio 4,000, nivel 2, 192 horneados borrados después):
  - **Temperatura**: el polo arriba en azul claro, blanco hacia 0 °C, amarillo y naranja hacia el ecuador, y el mar más oscuro. Hay manchas frías en las montañas.
  - **Humedad**: húmedo (verde y verde azulado) hacia los 50–70° y en el ecuador, y una franja seca color arena en medio.
  - En modo edición, Studio **no dibuja las piezas lejanas**: desde 8,500 studs del centro el planeta no salía. Las vistas del planeta entero hay que hacerlas a unos 2,000 studs de la superficie, o en Play con «Ver planeta».

**Fase 4b.2: biomas y color** (22 nov, Studio: pruebas con copias de los módulos en modo edición y una prueba corta en Play)

- **Coste.** Un trozo de 32 × 32 con radio 22,000 tarda de 10 a 11.7 ms en los hilos (antes, de 8.4 a 11). Crear la ficha, unos 62 ms. Cada trozo guarda 4.4 KB más.
- **Pesos.** En 30,000 puntos, los 9 pesos suman 1 (error máximo 2 × 10⁻¹⁶).
- **Dunas.** De 1,570 puntos dentro de zonas de dunas, salen en 406, los de los biomas secos. Solo 21 caen donde Taiga, Bosque templado y Selva pesan más de la mitad: es el paso suave en los bordes.
- **Costuras y repetición.** Con radio 4,000 y 8 × 8 trozos por cara, 24,958 puntos de borde compartidos tienen el mismo color y el mismo bioma (0 diferencias). Rehacer la ficha con `paramsOf` da la misma identidad. En Play, los hilos dan los mismos datos bit a bit que el hilo principal: alturas, colores y biomas (4 trozos).
- **Roca.** Con radio 22,000 y trozos de nivel 7, el 6.1 % de los puntos de tierra pasa de 38° (la mitad o más de roca).
- **Parte de la tierra de cada bioma** (radio 22,000, valores por defecto):

| Semilla | Hielo | Tundra | Taiga | Estepa fría | Pradera | Bosque templado | Desierto | Sabana | Selva |
|---|---|---|---|---|---|---|---|---|---|
| 777 | 13.4 | 12.9 | 11.3 | 14.8 | 9.5 | 1.5 | 3.8 | 13.6 | 19.1 |
| 12345 | 9.4 | 8.5 | 12.2 | 15.0 | 13.0 | 2.3 | 2.2 | 15.1 | 22.2 |
| 1521289797 | 15.7 | 8.8 | 8.2 | 12.1 | 12.1 | 1.5 | 3.2 | 14.7 | 23.6 |
| 42 | 13.8 | 13.9 | 10.9 | 17.3 | 9.6 | 1.2 | 4.1 | 12.2 | 17.1 |

  **El Bosque templado y el Desierto salen escasos** y la Selva abundante. Con el clima por defecto, la franja seca de los 30° queda a unos 19 °C, justo por debajo de «Cálido desde» (20 °C), y sale Estepa fría en vez de Desierto. Las latitudes templadas (unos 29–45°) caen además entre la banda seca y la húmeda.

  Mover solo los límites de los biomas cambia poco (media de las 4 semillas):
  - «Cálido desde» 17 y «Frío hasta» 5: Desierto 6 %, Bosque templado 2 %.
  - Con «Húmedo desde» 50: Bosque templado 3 %.
  - «Cálido desde» 16, «Frío hasta» 3 y «Húmedo desde» 45: Desierto 7 %, Bosque templado 6 %, Selva 29 %.

  La palanca está en el clima (las bandas de humedad y la curva de temperatura). Queda como pregunta (pendiente 47).
- **Prueba corta en Play.** La ficha muestra «BIOMAS» con sus 24 ajustes y las 12 muestras de color, y el panel tiene «Biomas» de inicio en COLOR. Sin errores.
- **Sin vista.** Durante esta prueba el visor de Studio volvió a no dibujar: en Play, negro (también la vista normal del personaje, con la iluminación normal); en modo edición, gris, salvo un rato a las 17:45 en que se pudieron ver el clima y una vista de cerca. Parece que Studio solo dibuja con su ventana a la vista, y en Play además puede pesar la sesión larga (unos 3.5 GB).
- **Vista de los biomas** (22 nov, 18:07, modo edición, radio 4,000, nivel 2, 96 horneados borrados después): Selva verde hacia el ecuador, Tundra y Hielo arriba, la roca gris siguiendo las cordilleras. Sin agua todavía, el mar ocupa el 60 % y domina la vista: las plataformas salen color arena y lo hondo, lodo gris oscuro. Con celdas de unos 200 studs, las costas salen en escalera.

**Fase 4b.3: nieve, playas y sombras** (22 nov, Studio: pruebas con copias de los módulos en modo edición y en Play, que volvió a dibujar)

- **Coste** (radio 4,000, trozos de 32 × 32, semilla 12345). Sin nieve, playas ni sombras, 10.6 ms por trozo; con nieve y playas, 10.9 ms (+0.3 ms); las sombras suman 0.9 ms más (un 7 %: la fila de alturas de fuera del trozo y la segunda pasada). Con los 96 trozos del nivel 2, 13.9 ms con todo contra 12.9 sin sombras. Va en los 4 hilos. Con 8 × 8 trozos de 16 celdas, 7.0 ms por trozo.
- **Costuras.** Radio 4,000: con 4 × 4 trozos por cara (32 celdas), 6,238 puntos de borde compartidos, y con 8 × 8 (16 celdas), 12,670: el mismo color ya sombreado y el mismo bioma en todos (0 diferencias), también en las 8 esquinas del cubo (3 trozos cada una).
- **Hilos.** En Play, los hilos dan los mismos datos bit a bit que el hilo principal: colores, alturas y biomas (6 trozos de los niveles 2 a 4, tres de ellos en una esquina o un borde de cara).
- **Nieve** (radio 4,000, 4,096 direcciones, solo tierra; semillas 12345, 777 y 2024): cubre el 14.7, 20.1 y 12.0 % de la tierra. Hace frío para ella en el 15.8, 23.1 y 12.7 %; la pendiente le quita el resto. El bioma Hielo ocupa el 9.6, 13.7 y 6.7 %.
- **Playas** (mismas direcciones): con 6 studs cubren el **11.4, 16.0 y 13.5 % de la tierra**, más de lo que parece una franja. Con un relieve de ±200 studs, la tierra junto a la costa es muy llana: entre el 15 y el 21 % de la tierra queda por debajo de 6 studs. Con otras alturas: 2 studs, 3.8 / 5.3 / 4.4 %; 3 studs, 6.0 / 7.8 / 6.5 %; 4 studs, 8.2 / 10.3 / 8.6 %. Queda como pregunta (pendiente 50).
- **Sombras según el detalle** (radio 4,000, cara 1, el mismo sitio en cada nivel, 4 trozos por nivel; brillo con sombras contra sin ellas):

| Nivel | Celda | Cambio medio del brillo | Puntos más de un 10 % más oscuros | Más de un 5 % más claros |
|---|---|---|---|---|
| 2 | 49.1 studs | 5.8 % | 13.3 % | 13.5 % |
| 3 | 24.5 studs | 4.4 % | 9.3 % | 8.7 % |
| 4 | 12.3 studs | 3.4 % | 4.9 % | 5.4 % |
| 5 | 6.1 studs | 1.4 % | 0 % | 0 % |
| 6 | 3.1 studs | 0.5 % | 0 % | 0 % |
| 7 | 1.5 studs | 0.2 % | 0 % | 0 % |

  Como la curvatura se mide en espacios entre puntos, **de cerca las sombras casi desaparecen**: en una ladera suave, lo hondo que queda un punto frente a sus vecinos baja con el cuadrado del espacio, y el espacio solo una vez. Entre un trozo y sus 4 hijos, en los mismos puntos, el color cambia de media 2.3 de 255 (máximo 48): las normales se hicieron iguales en todos los niveles (Fase 3) para evitar esos saltos. Probado aparte, sin cambiar el código: dividir por el espacio al cuadrado y multiplicar por un largo fijo (49 studs, la celda del nivel 2) da un cambio medio del 4.5 al 7.8 % en todos los niveles, sin coste, con saltos entre niveles parecidos (de media 1 a 2 %; como mucho 23–30 % entre los niveles lejanos y 5–7 % entre los cercanos). Queda como pregunta (pendiente 49).
- **Vistas en Play** (19:20, con Studio a la vista: Play volvió a dibujar). Planeta entero, radio 4,000, 8 × 8 trozos, semilla 12345, sin atmósfera: la nieve blanca cubre el Hielo y las tierras frías, con el borde en escalera por las celdas de 49 studs; sin agua todavía, la arena de la playa se confunde con la de la plataforma. Comparando sin sombras, con las aprobadas (30 y 15 %, sensibilidad 4) y con un extremo de prueba (80 y 50 %, sensibilidad 20): con las aprobadas, de lejos casi no se nota (los bordes de los cráteres algo más claros); con el extremo, cráteres y crestas muy marcados. Sobrevuelo «Baja · 300» de 57 s: 1,007 trozos horneados, 44 cuadros por segundo en Studio, 0 fallidos; se ven cráteres con el fondo más oscuro. La imagen con las tres vistas quedó en el chat.
- **Informes.** Al probar se vio que las líneas «Clima: …» y «Biomas: …» no salían en los informes desde la 4b.1 y la 4b.2: las funciones estaban, pero nadie las llamaba. Ahora van en los tres informes, y la de los biomas suma la nieve, las playas y las sombras.

**Fase 4b.3, sombras con largo fijo** (23 nov, Studio recién abierto: modo edición y Play)

- **Cambio** (aprobado por Miguel, pendiente 49): curvatura = hondura frente a los 4 vecinos × 49 studs / espacio². Con celdas de 49 studs da lo mismo que antes; con celdas más finas, la sombra ya no se apaga.
- **Sombras según el detalle** (radio 4,000, cara 1, el mismo sitio en cada nivel, 4 trozos por nivel; brillo con sombras contra sin ellas):

| Nivel | Celda | Cambio medio del brillo | Puntos más de un 10 % más oscuros | Más de un 5 % más claros |
|---|---|---|---|---|
| 2 | 49.1 studs | 5.8 % | 13.2 % | 13.5 % |
| 3 | 24.5 studs | 7.8 % | 20.8 % | 19.2 % |
| 4 | 12.3 studs | 10.3 % | 30.2 % | 23.2 % |
| 5 | 6.1 studs | 10.7 % | 34.3 % | 24.0 % |
| 6 | 3.1 studs | 8.1 % | 26.5 % | 18.4 % |
| 7 | 1.5 studs | 5.5 % | 13.4 % | 14.8 % |

  Antes iba de 5.8 % a 0.2 %. Es algo más fuerte de lo que se midió el 22 nov para esta opción (4.5 a 7.8 %, con un solo trozo por nivel y sin sus bordes).
- **Saltos entre un trozo y sus 4 hijos**, en los mismos puntos: de media 2.7, 1.5, 1.0, 0.7 y 1.1 de 255 (niveles 2→3 a 6→7); como mucho 39, 22, 6, 4 y 8. Antes, 2.3 de media y 48 como mucho entre los niveles 2 y 3.
- **Costuras**: 0 diferencias de color y de bioma en 6,238 puntos de borde (4 × 4 trozos por cara, 32 celdas) y en 12,670 (8 × 8, 16 celdas), con las 8 esquinas del cubo. **Hilos**: en Play, iguales bit a bit al hilo principal (6 trozos de los niveles 2 a 6). **Coste**: igual que antes, +0.8 ms por trozo (8 %) con sombras.
- **Vista de cerca** (modo edición, radio 4,000, semilla 12345, 3 × 3 trozos del nivel 5 en la cara +Y, celdas de 6 studs, 18 horneados borrados después): una cordillera con roca y la falda verde. Con sombras, las cárcavas salen oscuras y las crestas claras; la falda verde toma un moteado suave de las colinas pequeñas. Sin sombras, el color es casi liso. La imagen de la comparación quedó en el chat.
- **Informes**: un quadtree corto en Play imprimió ya las líneas «Clima: …» y «Biomas: …» (con nieve, playas, sombras y los 14 colores). 192 trozos en 10.7 s, 58 cuadros por segundo, 0 fallidos.

**Fase 4c.1: prueba corta de la segunda capa** (23 nov, Studio: modo edición y Play; código temporal, borrado al terminar)

- **Montaje.** Radio 4,000, semilla 12345, 3 × 3 trozos del nivel 5 en la cara +Y (celdas de 6 studs) sobre una cordillera con falda de pasto: de 9,801 puntos, 5,751 sin roca, 1,590 a medias y 2,460 de roca. Abajo, el trozo con `Grass` y el MaterialVariant 03_048_Grass001; encima, una malla con los mismos puntos y colores, `Rock` con 03_131_Rock002, `Transparency` 0.02, sin sombra propia y con la transparencia de cada punto igual a la parte de roca que le da la pendiente (30° a 45°). Los dos materiales tienen 10 studs por baldosa, dibujo «Organic», mapa de relieve y de rugosidad, y no tienen mapa de color (el color lo ponen los puntos).
- **Se ve bien.** La roca aparece solo en las laderas, con su grano y sus grietas, y pasa al pasto en degradado, sin corte en los triángulos. Sin la capa, las laderas grises llevan el grano del pasto. En la imagen del sitio iluminado, la capa cambia el brillo 2.6 de 255 de media (94 como mucho).
- **Coordenadas de textura: no hacen falta.** Sin ellas, el relieve del material ya se ve y a su tamaño: Roblox lo pone en el espacio, no con la malla. Con coordenadas (la red de la cara × espacio / StudsPerTile) la imagen cambió 0.6 de 255 de media, nada a simple vista; en el trozo de abajo, 0 exacto.
- **En su sitio o levantada.** Con la capa en los mismos puntos que el trozo de abajo no se vio parpadeo, de cerca, a media distancia ni a unos 1,600 studs, tampoco con el trozo de abajo hecho como en el juego (con faldones, así su caja es distinta): misma imagen exacta. Levantada 0.05 studs cambia 1 de 255 de media; solo asoma algún borde.
- **Anillo sellado.** Una capa viva (sin hornear, como las del anillo) se ve igual que la horneada (0.06 de 255 de diferencia), y reescribir su transparencia funciona: poner a 0 los 19,602 colores de las 9 capas tardó 3.6 ms y la capa desapareció del todo. El anillo podría servir capas: la plantilla ya tiene un color por punto.
- **Coste por capa** (nivel 5, 32 × 32, 2,048 triángulos sin faldones): armar la malla en Lua, de 6.9 a 8.3 ms (como el trozo de abajo, 6.8 ms, y en el hilo principal); hornearla, de 9.9 a 12.5 ms de espera.
- **Cuántos trozos llevarían capa** (solo pasto y roca; con los demás materiales serán más):
  - Al azar, trozos enteros en tierra (radio 4,000, semilla 12345, 60 por nivel): nivel 4, 92 %; nivel 5, 67 %; nivel 6, 45 %; nivel 7, 20 %.
  - Sobrevuelo en Play (radio 4,000, «Suelo · 20», 250 studs/s, semilla 1521289797, unos 100 s; 6 vistas de lo que había en pantalla): nivel 4, 52 %; nivel 5, 31 %; nivel 6, 27 %; nivel 7, 0 % (casi todo sobre el mar). Con lo que se armó en ese vuelo (1,924 horneados; 421 trozos del nivel 5, 867 del 6 y 569 escrituras del nivel 7 en el anillo), poner capa desde el nivel 5 serían unos **360 horneados más (+19 %)** y desde el nivel 4, unos **500 (+26 %)**. Triángulos: unas 20 capas a la vez, unos 41,000 más (el tope es 1,000,000).
  - Durante ese vuelo, la clasificación de la prueba corría en el hilo principal del jugador, así que sus cuadros (48 por segundo, 132 de más de 50 ms) no sirven para comparar.
- **Pendiente de Studio.** A media prueba Studio dejó de dibujar (capturas en gris oscuro); volvió en cuanto Miguel dejó la ventana a la vista. Se hicieron 63 horneados de vista en modo edición para la 4c.1 (y 18 para la vista de las sombras de cerca).

**Fase 4c.2: material principal por trozo** (23 nov, Studio: pruebas con copias de los módulos en modo edición y en Play)

- **Copias de baldosa.** 64 MaterialVariant nuevos en `MaterialService.Starwake` (los 32 de las listas × 5 y 20 studs). Las listas se eligieron mirando un tablero temporal de 69 losetas en modo edición, ya borrado.
- **Determinismo.** La identidad va y vuelve con `paramsOf` (la misma ficha). Los 4 hilos dan los mismos datos que el hilo principal, también el material de cada trozo (por ejemplo, 1/2/0/0 → Selva, principal; 3/5/27/17 → roca, mancha).
- **Manchas.** Pedido 30 %, medido 30.4 %. El respaldo funciona (un nombre que no está en el place pasa al siguiente y, al final, al plástico liso) y la ficha encuentra los nombres cortos.
- **Coste.** Las manchas y las 28 sumas suben el cálculo de un trozo 1.3 ms (8 %), en los hilos.
- **En Play** (radio 4,000, semilla 12345): con el quadtree en marcha, los 192 trozos a la vista llevaban material y ninguno plástico (Ground054_T5 en 115, Ground003_T20 en 28…); en las capturas del vuelo se ve el grano del material sobre el suelo. Lo que eligió la semilla 12345: Hielo Ice003 (manchas Snow006) · Tundra Moss004_T20 (Gravel020) · Taiga Moss004_T20 (Grass003_T20) · Estepa fría Ground047 (Gravel024) · Pradera Grass001 (Grass005) · Bosque templado Moss003_T5 (Grass008) · Desierto Ground080_T20 (Ground110) · Sabana Grass003_T5 (Ground048_T20) · Selva Moss003_T5 (Grass008) · Roca Rock002_T5 (Rock020_T20) · Nieve Snow009A_T5 (Snow010A) · Playa Ground096B (Ground080) · Arena del fondo Ground003_T20 (Gravel009) · Lodo del fondo Ground054_T5 (Ground112_T20).
- **Sobrevuelo largo** (292.7 s, misma partida): 4,139 trozos armados y puestos 4,118, 0 fallidos; 4,116 horneados (844 por minuto); anillo sellado con hasta 16 de 25 en uso y 23 reescrituras; armados por nivel 2: 371 · 3: 475 · 4: 817 · 5: 1,311 · 6: 1,142 · 7: 23 en el anillo; en pantalla, como mucho 154 trozos y 354,816 triángulos; al parar, 1 zona sin dibujar. Cuadros: 33 por segundo, 83 de más de 50 ms en marcha (el peor, 25.2 s), y horneados o piezas que esperaron de 4.8 a 40.9 s. **No sirve para comparar** (pendiente 53): durante el vuelo se hicieron comprobaciones desde aquí en el hilo principal, con 4 hilos de cálculo de más, y la partida llegó cerca de donde Studio se cuelga.
- **Avisos.** Al empezar, 9 veces «ContentId: rbxassetid://105368679981227 failed due to: Asset content representation is being generated». Ese asset no está en ningún objeto (MaterialVariant, Sound, MeshPart, Decal, Texture ni Sky) ni en ningún script del place, así que no es del terreno; probablemente algo que se carga al jugar. El de «Failed to create EditableMesh … memory budget limits» es el anillo sellado (normal).
- **Sin ver todavía**: que las piezas del anillo sellado lleven su material. Es el mismo código que las horneadas (`placePart`), pero en este vuelo el anillo casi no se usó.

**Fase 4c.3: segunda capa de material** (23 nov, Studio: modo edición con copias de los módulos y una prueba en Play con la primera versión; radio 4,000, semilla 12345)

- **Antes de programar** (modo edición, sin hornear, 60 trozos enteros en tierra al azar por nivel). Con un 2.º material en al menos el 10 % del trozo: nivel 4, 95 %; nivel 5, 82 %; nivel 6, 70 %; nivel 7, 47 %. Con otro material que pesa 50 % o más en algún punto: 100, 95, 83 y 57 %. Con 2 o más materiales extra (≥ 5 %): 72, 45, 43 y 22 %. En la costa, casi el 100 % en todos los niveles. De un cuarto a un tercio de los segundos materiales son manchas; el resto, roca, nieve, playa y bordes entre biomas.
- **Datos de capas** (modo edición). La semilla 12345 da 25 grupos de material. Nivel 5: sin capas (celdas de 6.1 studs). Nivel 6: 36 de 40 trozos de tierra con capas (53 capas). Nivel 7: 24 de 40 (37). Calcularlas cuesta **0.65 ms más por trozo** (16.5 frente a 15.8 ms en modo edición), y el material y los colores salen iguales que sin capas en 30 de 30 trozos. Ejemplo, 3/6/54/32: Rock002_T5 con las capas Ground047 y Grass005.
- **Recorte.** Una capa solo necesita el **33 % de los triángulos** del trozo en el nivel 6 (mediana 32 %) y el **43 %** en el 7 (mediana 37 %). Los trozos con capas tienen 1.63 capas de media en el nivel 6 y 1.32 en el 7. Comprobado: la malla recortada tiene justo los triángulos que cuenta `overlayTriangleCount` (1,208 y 1,571 de 2,304 en 3/6/54/32) y transparencias de 0 a 1. La plantilla del anillo sigue igual: 2,304 triángulos, y `mapSealed` la reconoce.
- **Origen de las mallas** (modo edición). Una pieza hecha con un triángulo lejos del centro de la malla se dibuja donde dicen sus puntos, no centrada en su caja. Tampoco desaparece aunque su caja quede fuera de la vista. Así, la capa recortada lleva las mismas coordenadas que su trozo y queda exactamente encima.
- **Play, primera versión** (sin recorte y sin ceder sitio). Studio ya había pasado los 4,600 horneados de la sesión, así que el ritmo y los cuadros no valen.
  - Las capas salen, se ven y se quitan con su trozo, y los dos interruptores funcionan al momento.
  - Sobrevuelo «Suelo · 20», 20 s: 10 de 19 trozos cercanos con capas.
  - Cámara quieta a 67 studs del suelo: 244 trozos y 119 capas a la vista (274,176 triángulos de capas, 836,352 en total). 87 de 182 trozos cercanos tienen capas, y el detalle queda frenado por el tope (43 divisiones esperando).
  - Cámara quieta a 12 studs: 379 trozos, que solos ya suman 873,000 triángulos. 101 de 202 trozos cercanos con capas, 157 capas esperando sitio y el detalle frenado (22).
  - Imagen con y sin capas a 67 studs (playa, pasto y fondo de arena): 0.49 de 255 de diferencia media, con solo el 0.2 % de los puntos por encima de 10. De lejos la capa apenas se nota: los materiales no tienen mapa de color y solo cambian el relieve fino.
  - Por eso Miguel decidió recortar las capas y que cedan sitio (§1).
- **Versión final** (con recorte y cediendo sitio). Comprobado solo que compila y arranca: Play sin errores en la consola, y el panel muestra «MATERIALES» y «CAPAS DE MATERIAL». **No se probó con el quadtree** (pendiente 54).

### 4c.3 · Comparación en Play del 23 nov, 22:35–22:39 (Bogotá)

Tres partidas distintas del mismo proceso de Studio. En cada una, unos 90 s de sobrevuelo tras cargar el quadtree. Semilla 1521289797, radio 4,000, distancia ×2, Suelo · 20, velocidad 250 studs/s, color Biomas y cuatro hilos. Se leyó el informe de F6 al parar. La duración total incluye el tiempo quieto, que varió entre partidas.

| Configuración | Duración total (s) | FPS del informe | Cuadros >50 ms en marcha | Peor cuadro en marcha (ms) | Trozos puestos | Horneados totales (capas) | Pico de triángulos |
|---|---:|---:|---:|---:|---:|---:|---:|
| Materiales y capas | 112.9 | 39 | 318 | 302 | 1,651 | 1,529 (32) | 365,344 |
| Materiales, capas apagadas | 103.0 | 39 | 367 | 145 | 1,840 | 1,618 (0) | 389,376 |
| Materiales y capas apagados | 105.8 | 41 | 356 | 115 | 2,078 | 1,678 (0) | 373,248 |

Los tres informes dieron cero trozos fallidos, dos zonas sin dibujar justo al parar y ningún bloqueo por el tope de triángulos en vuelo. Hubo una pasada por configuración. El antecedente de la 4a.4 usaba color Altura y registró 60 FPS. Las tres configuraciones actuales quedan por debajo. El origen de los cuadros lentos sigue abierto.

**Cámara quieta en el mismo punto.** Costa nevada a unos 5 studs sobre el radio base, junto a (209, −1010, −278). Se esperó a que la cola de trozos llegara a cero.

| Altura | Trozos con / sin capas | Triángulos con / sin capas | Capas visibles | Capas soltadas para hacer sitio |
|---|---:|---:|---:|---:|
| 67 studs | 349 / 349 | 900,908 / 804,096 | 107 | 36 |
| 12 studs | 364 / 364 | 901,888 / 838,656 | 69 | 76 |

A ambas alturas hubo divisiones frenadas durante la carga. Al asentarse, las dos configuraciones alcanzaron el mismo detalle por nivel, sin zonas vacías ni divisiones frenadas en este sitio. Quedaron 66 y 125 solicitudes de capa respectivamente en el contador «cargando». El resultado del pendiente 55 puede variar con el lugar del planeta.

**Anillo y vista cercana.** En cada arranque estático se escribieron nueve capas en el anillo. Dos ranuras reutilizadas para terreno tenían sus 1,217 colores con alfa 1 y material Snow003_T20. En el trozo 3/7/58/68, la base Snow009A_T20 llevaba Rock027 y Gravel009_T5. Se eligió un punto con peso de roca 130/255 y se comparó la misma cámara a unos ocho studs. La capa añade textura a la ladera y se distinguen facetas triangulares con ambos ajustes. Se revisaron fotogramas del giro hacia el borde de pantalla. El muestreo no descarta parpadeos de un solo cuadro. Los interruptores de capas y materiales funcionaron durante Play y el informe se generó al parar. Falta la revisión de Miguel.

### 4c.3 · Tirones en el MicroProfiler del cliente de Studio (23 nov)

Dos sobrevuelos con materiales y capas, semilla 1521289797, radio 4,000, Suelo · 20, velocidad 250 y distancia ×2. Capturas en Play del place Planetas. Con el planeta cargado y la cámara quieta a unos 925 studs, 126 cuadros completos interiores de la captura de referencia dieron mediana 16.63 ms, percentil 95 de 17.79 ms y máximo 18.01 ms.

| Captura · ID de cuadro / ID absoluto | Duración CPU del cuadro | Qué ocurrió dentro del cuadro |
|---|---:|---|
| B · 1197 / 112917 | 48.77 ms | Heartbeat dedicó 38.91 ms a runParallel. Un hilo ejecutó dos tramos de Script_ChunkWorker prácticamente seguidos, de 15.32 y 23.51 ms. |
| P3 · 1488 / 118290 | 44.23 ms | runParallel ocupó 32.14 ms. En un mismo hilo se sucedieron dos tramos de ChunkWorker de 13.94 y 18.02 ms. |
| C · 1612 / 113459 | 61.68 ms | Coincidieron 25.09 ms de un ChunkWorker, 14.86 ms de un tramo de PlanetRuntime y 24.07 ms de Present en el hilo principal. Se solapan parcialmente. No se suman. |
| P1 · 962 / 117624 | 28.80 ms | Un tramo de PlanetRuntime duró 21.28 ms. Falta distinguir sus operaciones internas. |

La fase paralela del generador es un contribuyente reproducido en dos capturas independientes. El código de ChunkWorker llama a ChunkGenerator.generate para producir los datos del trozo. Los marcadores existentes no separan relieve, biomas, materiales y preparación de búferes dentro de esa llamada. Present mide tiempo del hilo de CPU al presentar el cuadro y por sí solo no demuestra saturación de GPU.

F6 mide el intervalo entre Heartbeats y el MicroProfiler delimita cuadros de motor. En el segundo vuelo se dispararon cinco capturas por intervalos de 52.1 a 70.3 ms. Varias ventanas conservaron pocos cuadros completos, así que no se asigna cada disparo a un cuadro concreto. F6 registró 42 intervalos de más de 50 ms en marcha, peor 98 ms, y una pausa separada de 12.826 s durante la carga inicial. Esa pausa no quedó diagnosticada. Son mediciones de Studio con el perfilador activo. Queda por decidir con Miguel si poner marcadores temporales dentro del generador para aislar el cálculo caro.

### 4c.3 · Coste por etapa y tamaño real de los triángulos · 24 nov

En Play de Studio, cuatro Actors, semilla 1521289797, radio 4,000, Suelo · 20, velocidad 250 studs/s, materiales y capas activos. Una de cada ocho llamadas de cada worker usó una copia temporal de ChunkGenerator con marcadores de MicroProfiler y cronómetros internos. El resto ejecutó el generador original. Se recogieron durante el sobrevuelo 327 trozos distintos de 32 × 32 celdas, de niveles 2–7. Media 15.71 ms de tiempo transcurrido por trozo medido, mediana 14.40 ms y percentil 95 de 26.46 ms. Estos tiempos incluyen el coste de medición y posibles esperas del hilo. Miden el generador dentro de cada worker y no son tiempos de cuadro ni incluyen el horneado.

| Etapa | Media por trozo | Parte del total |
|---|---:|---:|
| Normales y escritura en su búfer | 7.01 ms | 44.6 % |
| Muestra de altura y clima, posiciones y búferes asociados | 4.47 ms | 28.5 % |
| Bioma y color | 1.46 ms | 9.3 % |
| Pesos de materiales y manchas | 1.08 ms | 6.9 % |
| Sombras del terreno | 0.73 ms | 4.6 % |
| Elección de material y preparación de capas | 0.03 ms | 0.2 % |
| Empaquetado final de posiciones, bordes y datos | 0.12 ms | 0.8 % |
| Resto (cuadrícula, límites, asignaciones y medición) | 0.80 ms | 5.1 % |

La normal utiliza dos muestras adicionales de superficie por vértice con paso angular fijo. Las normales más la muestra inicial de altura y clima sumaron aproximadamente el 73.1 % del tiempo. El perfilador registró los nombres de las etapas. Las cifras de la tabla salen de los cronómetros internos, ya que las ventanas capturadas conservaron pocos cuadros utilizables. Queda por probar cualquier mejora y su efecto en las costuras y el rendimiento del vuelo. Al terminar se retiró la copia temporal y se comprobó que las fuentes de ChunkGenerator y ChunkWorker coincidían con las anteriores.

**Triángulos.** El objetivo de 2 studs se aplica al paso nominal de la cuadrícula del nivel más fino. Para la esfera de radio 4,000, el paso nominal es π × radio / (2 × 2^nivel × celdas por lado). Con 32 celdas por lado, los niveles 7, 6, 5, 4 y 3 dan 1.53, 3.07, 6.14, 12.27 y 24.54 studs. La proyección y la pendiente alteran las longitudes 3D. Cada celda usa dos triángulos con la diagonal a–c. Para comprobarlo se registraron las piezas de terreno visibles en Play y se reconstruyeron sus vértices con el generador original y la misma semilla, excluyendo faldones y capas.

| Observación | Trozo | Tres lados en studs |
|---|---|---|
| Cámara quieta a 12 studs y terreno cargado, triángulo justo debajo | 3/7/58/68 · nivel 7 | 1.57, 1.63, 2.19 |
| Mismo encuadre, primer triángulo en el centro de la imagen, a 13.98 studs de la cámara | 3/7/58/68 · nivel 7 | 1.58, 1.71, 2.21 |
| Sobrevuelo, triángulo debajo de la cámara a 25.12 studs | 4/4/8/7 · nivel 4 | 12.73, 13.75, 19.78 |
| Mismo instante, triángulo central de un trozo en el campo de visión a unos 1,202 studs | 4/3/4/2 · nivel 3 | 23.75, 24.68, 34.76 |

Durante el vuelo un trozo más grueso puede seguir visible bajo la cámara hasta que llega el siguiente nivel. La muestra documenta el nivel que realmente estaba dibujado en ese instante. No determina por sí sola qué parte de la cola retrasó la sustitución.

## 9. Place «Planetas» (estado al 20 dic 2026)

**Inventario verificado en Studio el 20 dic 2026 (solo lectura):**
- `ReplicatedStorage.Starwake.Planets`: 28 módulos compartidos (+ `WorldSnapshot`, `DockRequest` y `BodyRouteRequest`).
- `StarterPlayerScripts.Starwake.Planets`: 24 del jugador (23 módulos y el LocalScript `PlanetsClient`) + `Workers.ChunkWorkerTemplate`.
- `ServerScriptService.Starwake.Planets`: 12 (8 módulos y 4 scripts).
- `MaterialService.Starwake`: 64 copias (32 `_T5` + 32 `_T20`). `ServerStorage` vacío. Atmosphere 0.3, gravedad 196.2, StreamingEnabled activo. `WorldSnapshot` vacío en Edit; al jugar, el servidor publica esquema 2, revisión 1 y 4 cuerpos con la semilla de Studio.
- Workspace: `Eagle-2` y `StationDockLab` (Y=−700). **Residuos conocidos, dejados como están por decisión de Miguel (20 dic):** 2 carpetas `RunningWorkers` con 8 Actors habilitados (al jugar se suma una tercera, 12 en total) y 5 carpetas `GeneratedTerrain` vacías más un `Splatters`. `SW_TerrainGenerator` y `XYZTeleportServer` son de otros sistemas.
- Play breve (20 dic): sin errores ni avisos `[Planets]`; cargan el panel F6 y los marcadores. No se probó quadtree, vuelo ni rendimiento.

**Antecedente: estado al 16 nov 2026** (se conserva como referencia; el inventario de arriba lo reemplaza donde difiera):

- En Studio se llama **Planetas** · placeId 71099306038833 · universo 10757792033.
- Código del generador (fases 1 a 3, 15 y 16 nov): `ReplicatedStorage.Starwake.Planets` (9 módulos compartidos, con `ChunkCache`) y `StarterPlayerScripts.Starwake.Planets` (`MeshBudget`, `ChunkScheduler`, `ChunkStreamer`, `PlanetRuntime`, `PlanetBuilder`, `RouteTest`, `TerrainLOD`, `PlanetLab` y `PlanetsClient`); detalle en la sección 6. El planeta de prueba se crea al dar Play, solo en la pantalla del jugador, en una carpeta `PlanetLab` dentro de la cámara (`Workspace.Camera`; hasta el 16 nov, en `Workspace.PlanetLab`). Los scripts temporales de la Fase 0 se borraron el 15 nov, después de la prueba en servidor real.
- Los cambios del 15 y 16 nov **están guardados** (comprobado al reabrir Studio el 16 nov por la noche: `TerrainLOD.MAX_ALIVE` y la carpeta en la cámara están). Falta que Miguel confirme que los publicó (pendiente 28).
- El 16 nov los scripts tienen: compartidos `ChunkAddress` (62 líneas), `ChunkCache` (213), `ChunkGenerator` (175), `CubeSphere` (158), `MeshBuilder` (256), `PlanetChecks` (147), `PlanetDefinition` (145), `PlanetField` (70) y `Seeds` (92); del jugador `ChunkScheduler` (529), `ChunkStreamer` (228), `MeshBudget` (89), `PlanetBuilder` (420), `PlanetLab` (2,062), `PlanetRuntime` (284), `PlanetsClient` (10), `RouteTest` (329) y `TerrainLOD` (1,279).
- Otros sistemas que ya estaban el 15 nov y este chat no toca: el sistema de vuelo (`Starwake.Flight` en ReplicatedStorage, ServerScriptService y StarterPlayerScripts), el panel XYZ Teleport y un generador de losas `SW_TerrainGenerator` con su panel «Starwake / Terrain Lab» (crea piezas planas alrededor de los jugadores; no usa mallas generadas).
- Workspace (15 nov, noche): Terrain vacío (0 celdas) y la nave `Eagle-2` que puso Miguel (175 piezas ancladas, cerca del origen). Sin Baseplate ni SpawnLocation: se quitaron el 15 nov a pedido de Miguel. Al dar Play, el `SW_TerrainGenerator` crea suelo de losas alrededor del jugador. La prueba de agua se borró al empezar la Fase 0.
- Las piezas de prueba de malla A a G del 15 nov desaparecieron al reabrir el place: eran mallas en memoria. La prueba de agua tampoco sobrevive a cerrarlo.
- La prueba de materiales del Terrain del 14 nov (18 muestras y 10 huecos) se borró el 15 nov.
- StarterPlayerScripts: `Freecam` y `SonidoAmbiental`. StarterCharacterScripts: `ShoulderCameraController` y `Temporal_Sonido de pasos`.
- Lighting: Atmosphere, Realistic Sky, Bloom, Blur, ColorCorrection, DepthOfField y SunRays. Blur y DepthOfField están apagados desde el 15 nov para las pruebas.
- MaterialService: una carpeta con 205 MaterialVariant subidos el 14 nov con la cuenta dueña del place (nombres `NN_NNN_Nombre`). 184 no tienen ColorMap y 2 no tienen ningún mapa (`03_159_seaside_rock` y `05_105_metal_plate`). Sus texturas cargan bien.
- **23 nov (4c.2)**: carpeta nueva `MaterialService.Starwake` con 64 copias de los 32 MaterialVariant de las listas de materiales, con baldosa de 5 y de 20 studs (`<nombre>_T5` y `<nombre>_T20`; la de 10 es el original). La usa el generador: no borrarla.
- Huecos de material del Terrain: del 2 al 22, los 21 de serie. Los 8 tonos de los huecos 23–30, que no eran de Miguel, se vaciaron el 15 nov.
- Gravedad 196.2 · StreamingEnabled activado (radio 1,024; mínimo 64).

## 10. Aviso a los otros chats

- **Vuelve a valer el aviso del 12 nov y queda sin efecto el del 14 nov**: los planetas son esferas reales.
- **Sistema de vuelo**: en un planeta «abajo» es hacia su centro. El aterrizaje, el asistente, subir y bajar y el piloto automático tendrán que usar el «arriba» que dé el planeta. Para posarse convendrá usar la altura que da el generador.
- **Cámara de hombro**: tendrá que inclinarse con el «arriba» del planeta.
- **HUD**: el minimapa y el mapa suponen suelo plano. Los tags `MapaZona`, `MapaVeta`, `MapaCrater`, `MapaEdificio` y `MapaCamino` se mantienen. **(propuesta)** El generador puede dar latitud y longitud, bioma, temperatura y hora local.
- **Iluminación**: la atmósfera y el cielo de cada planeta los aplica el generador. Falta acordar el paso desde el perfil de espacio.
- **Robots y fauna**: el pathfinding de Roblox no sirve sobre una esfera; usarán la altura que da el generador.
- Todavía no hay que cambiar nada: el contrato se escribe en la fase de integración.

## 11. Pendientes

**24 nov · 53–55.** Ya se midieron las etapas internas del generador y los lados efectivos de los triángulos en vuelo y en reposo. Siguen pendientes la decisión sobre optimización y la revisión visual de Miguel. Véanse el plan de §7 y las pruebas de §8.

**Actualización sobre 53–55 (23 nov por la noche).** Vuelos completados y material del anillo comprobado (53). Pruebas de cámara, interruptores, opacidad e informe realizadas y transición nieve–roca revisada en un sitio (54). La aprobación visual sigue pendiente. A las dos alturas, las capas cedieron sitio hasta recuperar el detalle de la prueba sin capas (55). El rendimiento en marcha sigue por investigar. Véase la comparación al final de §8.

| # | Tema | Opciones o propuesta | Lo resuelve |
|---|---|---|---|
| 1 | Radio definitivo de los planetas y de las lunas | Se prueban 4,000, 10,000 y 22,000 studs (decidido el 15 nov) | Miguel, viendo las pruebas |
| 2 | ~~Orden de las fases~~ | **Resuelto: aprobado el de la sección 7** (15 nov) | — |
| 3 | ~~Sellar u hornear las mallas~~ | **Resuelto: primero sellar, y bien; hornear solo si no alcanza** (15 nov). La medición del 12 nov favorecía hornear; se repite en la Fase 0 | — |
| 4 | ~~Varios materiales en un trozo~~ | **Resuelto: segunda capa con transparencia por vértice** (15 nov, sección 5) | — |
| 5 | ~~Caras planas o lisas~~ | **Resuelto: liso y con material, como la pieza D** (15 nov) | — |
| 6 | ~~Forma de la herramienta~~ | **Resuelto: panel dentro del juego; el plugin, opción para después** (15 nov) | — |
| 7 | ~~Lista final de presets~~ | **Resuelto: los 10 de C1** (15 nov) | — |
| 8 | ~~De dónde salen los modelos de flora, props y estructuras~~ | **Resuelto: origen mixto** (15 nov) | — |
| 9 — Planeta lejano y órbita | Vista lejana y transición | La geografía coincide del suelo a la órbita | **9a-9d.3 en Studio (18 dic, v4.44):** terreno/mar orbital, relevo y suspensión del quadtree, costa/color, cámara real de Flight, planeta canónico automático en nave y primer plano de hasta ocho naves/estructuras visibles etiquetadas. Falta comprobar en Play oclusión, piezas móviles, coste y continuidad; integración física de 7/8 abierta |
| 10 — Varios cuerpos y galaxia | De 2 a 6 planetas, lunas y cielo de estrellas | Viajar sin cargar todos los destinos ni rehacer el cielo | **10a-10b.4c en Studio (18 dic, v4.55):** catálogo, globos, rutas F6, manifiesto, puerta geométrica de llegada y preflight de grupo sin mutaciones. Solo primary tiene región física efectiva. Faltan preparación de destino y rebase de Flight para transferencia física, lunas y cielo; Play/mediciones aplazados |
| 11 | ~~Piezas de prueba de malla en «Planetas»~~ | **Resuelto: desaparecieron al reabrir el place** (15 nov) | — |
| 12 | ~~Los 8 huecos 23–30 del Terrain~~ | **Resuelto: vaciados** (15 nov) | — |
| 13 | ~~MaterialVariant sin ColorMap (184 de 205)~~ | **Resuelto: se usan tal cual** (15 nov) | — |
| 14 | Iluminación | Cómo se pasa del perfil de espacio al cielo del planeta | Miguel · chat de iluminación |
| 15 | ~~Fauna~~ | **Resuelto: el generador solo decide dónde y qué; las criaturas son otro sistema** (15 nov) | — |
| 16 | Estación de prueba de la fase 8 | La nave de prueba es `Eagle-2` (15 nov); la estación se decide al llegar a la fase 8 | Miguel |
| 17 | ~~Cómo llega al jugador el terreno en multijugador~~ | **Resuelto: todo lo construye el jugador con la misma semilla** (15 nov) | — |
| 18 | Viento del pasto | Un hueso por parche con una onda según la posición (sección 5). Comprobado en Play el 15 nov: funciona en mallas vivas, selladas y horneadas | Miguel |
| 19 | Malla de la brizna | Miguel la cambiará por una más bonita | Miguel |
| 20 | ~~Agua y líquidos~~ | **Resuelto: mar de malla propia; agua, lava, ácido o tóxico y exóticos** (15 nov) | — |
| 21 | ~~Qué se sella y qué se hornea~~ | **Resuelto: se hornea lo que no cambia y se sella lo que tiene que cambiar** (15 nov) | — |
| 22 | ~~Prueba de agua en «Planetas»~~ | **Resuelto: borrada al empezar la Fase 0** (15 nov) | — |
| 23 | Efecto de los líquidos exóticos | Por decidir; se conecta con las zonas de peligro | Miguel |
| 24 | ~~Prueba en un servidor real~~ | **Resuelto: hecha por Miguel el 15 nov; 0 diferencias de altura y los mismos topes que en Studio** (sección 8) | — |
| 25 | ~~Memoria real del jugador~~ | **Resuelto: 1,318 → 1,327 MB en toda la prueba; lo sellado, unos 19 MB** (sección 8) | — |
| 26 | ~~Scripts temporales de la Fase 0~~ | **Resuelto: borrados el 15 nov** | — |
| 27 | ~~Detalle del planeta entero con 10,000 y 22,000 studs~~ | **Resuelto: al elegir el radio, el panel pone el detalle mínimo que Roblox acepta (16 × 16 con 10,000 y 32 × 32 con 22,000); la vista lejana buena llega en la fase 9** (15 nov) | — |
| 28 | Guardar «Planetas» | El código de la Fase 1 está en Studio sin guardar; lo guarda Miguel (15 nov). El 16 nov por la noche, al reabrir Studio, el place ya tenía el último cambio de la Fase 3 (cámara, horizonte real, tope de 600): **está guardado**. Falta que Miguel confirme que lo publicó. **22 nov**: el código de la 4a.1 (con el cálculo en paralelo) está en Studio sin guardar; lo guarda y publica Miguel. Al reabrir Studio (22 nov, por la tarde) el place ya tenía la 4a.4 entera: **está guardado**; falta que Miguel confirme si lo publicó. Después quedaron sin guardar el escalón de los cañones (4a.4), toda la 4b.1 (módulo nuevo `Climate`), toda la 4b.2 (módulo nuevo `Biomes`) y toda la 4b.3 (cambios en `Biomes`, `ChunkGenerator`, `PlanetSheet` y `PlanetLab`). **23 nov**: al reabrir Studio todo eso estaba: **está guardado**; falta que Miguel confirme si lo publicó. **Las sombras con largo fijo también están guardadas**: Studio se cerró solo a las 17:28 del 23 nov y, al reabrirlo, los tres cambios seguían (pendiente 52). Falta que Miguel confirme si lo publicó. **23 nov, 4c.2**: el módulo nuevo `Materials`, los cambios en `Biomes`, `ChunkGenerator`, `PlanetDefinition`, `MeshBuilder`, `PlanetSheet`, `PlanetLab` y `RouteTest`, y la carpeta nueva `MaterialService.Starwake` (64 copias) están en Studio **sin guardar**; lo guarda y publica Miguel. **23 nov, 21:40**: al reabrir Studio, **la 4c.2 y la 4c.3 enteras estaban en el place** (los 8 scripts de la 4c.3, el módulo `Materials` y las 64 copias): **está guardado**; falta que Miguel confirme si lo publicó | Miguel |
| 29 | ~~«Ver planeta» y la cámara~~ | **Resuelto: se queda con `FreecamActive`, sin tocar los scripts de cámara ni de vuelo** (15 nov). Si la Freecam se cierra durante la vista, la vista termina | — |
| 30 | ~~Memoria y cuadros de la Fase 2 en el juego publicado~~ | **Resuelto: sin fuga y sin tirones (Miguel, 16 nov; sección 8)** | — |
| 31 | Cielo al rodear el planeta | El cielo no gira con el «arriba» del planeta; se ve de costado en el otro lado (16 nov). Va en la fase 11 | Miguel · chat de iluminación |
| 32 | Picos raros de memoria en el recorrido | Uno muy de vez en cuando en el MicroProfiler y un cuadro de 106 ms en 2 minutos (16 nov). En la Fase 3, Studio dio congelones mucho mayores (pendiente 33); se miran juntos con la prueba publicada | Este chat |
| 33 | Cuelgues de Roblox tras miles de trozos armados y destruidos | En el juego publicado (16 nov), el sobrevuelo del radio 22,000 colgó Roblox casi 3 minutos (§8): Roblox se atasca liberando mallas. Decidido por Miguel: investigar primero en Studio qué lo dispara (piezas grandes, muchas vivas, dónde van o cuándo se liberan) y después cambiar el diseño. Hecho (16 nov, aprobado por Miguel): horizonte con la altura real, piezas en la cámara y tope de 600 trozos vivos; la carga es más del doble de rápida, pero **en Studio el cuelgue siguió** (hasta 5 min 22 s al volar a ras de suelo, §8). Falta la prueba en el juego publicado con Studio cerrado y, si sigue, reducir cuántos trozos se crean y destruyen. **21 nov, experimento aislado (§8)**: lo que cuelga es crear muchas mallas horneadas distintas, usarlas en piezas y destruirlas; cuenta el número de mallas, no su tamaño ni las piezas vivas (en Studio, hacia los 4,600–4,700 por partida). Hornear sin usar y crear piezas reutilizando lo horneado no cuelgan; reescribir mallas selladas tampoco. **Fase 3b** (anillo de 25 mallas selladas para el nivel más fino y piezas guardadas para reusar): un tercio menos de horneados por trozo mostrado. **Resuelto durante el juego (21 nov, juego publicado: sin cuelgue con 13,515 horneados en una sesión)**; en Studio sigue colgándose hacia los 4,600. Lo que queda va en los pendientes 37 y 38. Miguel pidió un borrador del aviso para el DevForum de Roblox | Este chat · Miguel (prueba publicada) |
| 34 | Carga del horizonte en planetas grandes | Roblox arma unos 28 trozos por segundo: con 22,000 studs, todo el horizonte a baja altura tarda unos 45 s (lo cercano sale primero). Aceptado por ahora (16 nov); la llegada desde el espacio se resuelve en la fase 9. Con el horizonte real y el tope de 600, en Studio bajó a 21.4 s (16 nov) | Fase 9 |
| 35 | Avisos de diagnóstico en la consola | `[Planets] slow call` (pasos de Lua de más de 50 ms, horneados o piezas que esperan más de 1 s) y actualizaciones lentas del árbol. Son temporales, para el pendiente 33: quitarlos o dejarlos cuando se cierre | Miguel, al cerrar la Fase 3 |
| 36 | Aviso del cuelgue al DevForum de Roblox | Borrador en [[Terreno aviso DevForum]] (16 nov; actualizado el 21 nov con el experimento aislado y la prueba publicada). Falta probar el script de reproducción tal cual y que Miguel lo publique | Miguel |
| 37 | Congelón al salir del juego | En el juego publicado (21 nov), al salir tras una prueba larga Roblox se congeló **más de 1 minuto**. Lo más probable: libera de golpe todas las mallas horneadas de la sesión. Hay que medir si crece con los horneados (sesión corta frente a larga) y probar soluciones: menos horneados por segundo, o soltar el planeta poco a poco antes de salir o de un teleport. Lo notará cualquier jugador | Este chat · Miguel (pruebas) |
| 38 | Trozos negros por un momento | Rara vez, en el sobrevuelo publicado, trozos pequeños y muy grandes se vieron negros un instante (21 nov). Probablemente piezas guardadas que se vuelven a mostrar, o del anillo recién reescritas, antes de que Roblox las tenga listas. Arreglo propuesto: mostrarlas una actualización más tarde (el trozo anterior sigue visible mientras tanto). Miguel lo dejó para después | Este chat |
| 39 | Radio 22,000 a ras de suelo en el juego publicado | No se hizo en la prueba del 21 nov. Afecta poco: con 22,000 a 300 studs y con 4,000 a ras de suelo, Roblox ya horneaba a tope sin colgarse | Miguel |
| 40 | Prueba de la 4a.1 a la 4a.4 por Miguel | En Studio: continentes, mares, cordilleras, colinas, mesetas, dunas, cráteres y cañones con varias semillas, radios y ajustes de la ficha, y «Aplicar» con el quadtree en marcha. En el juego publicado: cuadros y memoria con los 4 hilos de cálculo (en Studio la memoria no sirve para comparar) | Miguel |
| 41 | Zona sin dibujar vista una vez desde órbita | Con radio 4,000 desde órbita, «Comprobar quadtree» marcó 1 zona sin dibujar (22 nov) mientras el panel decía «sin zonas vacías»; no se volvió a ver. La comprobación dice ahora qué trozo es y en qué estado está: si vuelve a salir, mirarlo con esos datos | Este chat |
| 42 | ~~Vuelo de comparación de la 4a.3 con Studio recién abierto~~ | **Resuelto (22 nov, con la 4a.4 puesta): 3,987 trozos en 113 s, 60 cuadros por segundo, 3 de más de 50 ms al cargar y ninguno en marcha (§8). El cuadro de 24 s era el cuelgue de Studio.** Antes: el del 22 nov tuvo un cuadro de 24 s, casi seguro por el cuelgue de Studio tras muchos horneados en la misma sesión (vistas de prueba en modo edición). Repetirlo con Studio recién abierto: radio 4,000, «Suelo · 20», 250 studs/s, semilla 1521289797, unos 90 s. Antes de la 4a.3 daba 3,469 trozos, 59 cuadros por segundo y 3 cuadros de más de 50 ms. Ahora va también con la 4a.4: sirve para medir el coste de los cráteres en vuelo (pendiente 43) | Este chat (Miguel reabre Studio) |
| 43 | ~~Coste por trozo por encima de los 6 ms~~ | **Resuelto (22 nov): Miguel lo acepta y se vigila en cada parte de la 4b; si el vuelo de comparación empeora, se recorta entonces (por ejemplo, una sola red por tamaño de cráter).** Antes: con la 4a.4 un trozo tarda de 8 a 10 ms (6.3 a 6.9 sin cráteres; §8). Va en los 4 hilos, así que no frena el cuadro (en el vuelo de comparación, 60 cuadros por segundo y ninguno lento en marcha), pero el plan pedía unos 6 ms y la 4b sumará clima y biomas. Opciones para Miguel: aceptarlo mientras el vuelo de comparación (42) vaya bien, una sola red por tamaño de cráter (la mitad de su coste), o más hilos | Miguel |
| 44 | ~~Paredes dentadas en los cañones~~ | **Resuelto (22 nov): escalón más ancho solo en los cañones (40 % de cada banda).** Antes: con celdas de 17 a 34 studs, los escalones de las paredes (12 % de cada banda, como las mesetas) son más estrechos que una celda y se ven dientes (§8). Opciones: dejarlo (de cerca, con celdas de 2 studs, se ven bien), escalón más ancho solo en los cañones (40 % de la banda lo suaviza un poco), o subir la anchura por defecto | Miguel |
| 45 | ~~Cráteres en tierra con el fondo bajo el mar~~ | **Decidido por Miguel al continuar el 24 nov, registrado el 4 dic:** se permiten lagos en cráteres cuyo fondo quede bajo el nivel del mar. | Resuelto |
| 46 | Ver el clima desde órbita (4b.1) | **Visto en modo edición (22 nov, §8)**: temperatura y humedad salen como dicen los números. Play volvió a dibujar el 22 nov a las 19:20 (pendiente 48). Falta que Miguel lo mire en Play y repetir el vuelo de comparación con la 4b.1. Antes: el visor 3D de Studio dejó de dibujar durante la prueba. Con Studio a la vista: Quadtree con COLOR «Temperatura» y después «Humedad» (cambiar el color y pulsar Aplicar en la ficha), «Ver planeta» y girar con clic derecho hasta el lado del sol. Repetir también el vuelo de comparación con la 4b.1 | Miguel · este chat |
| 47 | Reparto de biomas por defecto | Con los valores por defecto, el Bosque templado (1–2 % de la tierra) y el Desierto (2–4 %) salen escasos y la Selva abundante (17–24 %) (§8). Mover solo los límites de los biomas ayuda poco; la palanca es el clima (bandas de humedad y curva de temperatura). Opciones: dejarlo para los presets (4e.1), ajustar ya el clima por defecto o ajustar los límites. Sin decidir (22 nov): mientras tanto se sigue con los valores de ahora, y se revisa como muy tarde en la 4e.1 | Miguel |
| 48 | Ver los biomas y el visor negro de Studio | **Vistos en modo edición (22 nov, §8)**. **El 22 nov a las 19:20 Play dibujó bien** con Studio a la vista, en la misma sesión: planeta entero con «Biomas» y un sobrevuelo bajo, ya con la 4b.3 (§8). Falta que Miguel los mire en Play. Antes: los biomas no se pudieron ver: el visor de Studio no dibujaba (en Play, negro incluso en la vista normal del personaje). Con Studio recién abierto y a la vista: Quadtree con COLOR «Biomas», «Ver planeta» y un vuelo bajo. Si Play sigue negro con Studio recién abierto, mirarlo con el chat de iluminación | Miguel · este chat |
| 49 | ~~Fuerza de las sombras según el detalle (4b.3)~~ | **Resuelto (23 nov): largo fijo**: hondura frente a los vecinos × 49 studs / espacio², la misma fuerza a cualquier distancia (§8). Antes: la curvatura se medía en espacios entre puntos, así que las sombras se veían de lejos (niveles 2 a 4) y de cerca casi desaparecían (1.4 % de cambio medio con celdas de 6 studs, 0.2 % con 1.5), con saltos entre niveles de 2.3 de 255 de media y 48 como mucho. Las otras opciones eran dejarlo así o muestras a una distancia fija en studs (el trozo costaría más o menos el doble) | — |
| 50 | Ancho de las playas (4b.3) | **Decidido (23 nov): se decide con el agua de la 4d.1**, cuando el mar tape la plataforma y la playa no se confunda con ella; mientras tanto, 6 studs. Con 6 studs la arena cubre del 11 al 16 % de la tierra, porque junto a la costa la tierra es muy llana; con 3, del 6 al 8 %; con 2, del 4 al 5 % (§8) | Miguel, en la 4d.1 |
| 51 | Coste de la segunda capa (4c.3) | Con solo pasto y roca, del 27 al 52 % de los trozos cercanos (niveles 4 a 6) llevarían capa: +19 % de horneados desde el nivel 5, +26 % desde el 4, y de 7 a 8 ms de Lua más por capa en el hilo principal (§8, 4c.1). Con más materiales serán más. A decidir en la 4c.3: desde qué nivel, cuántas capas por trozo y si las capas cercanas van en el anillo sellado (se puede: la transparencia se reescribe) | Miguel, en la 4c.3 |
| 52 | Studio se cerró solo (23 nov, 17:28) | Según su log (Miguel lo copió), **no fue el código ni el cuelgue de los horneados**: a las 17:28:30 la tarjeta gráfica (AMD Radeon integrada, unos 4 GB) dejó de responder, Windows la reinició a las 17:28:51 («Device removed», DXGI_ERROR_DEVICE_RESET) y Studio se cerró por eso («DeviceError encountered, shutting down Studio»). Studio estaba en segundo plano y quieto desde las 17:14; en esa sesión hubo unos 2,200 horneados. No se perdió nada. Si se repite: actualizar el controlador de AMD, apuntar qué más usaba la gráfica en ese momento y, en pruebas largas, cerrar lo que la use mucho | Miguel |
| 53 | Vuelo largo con materiales (4c.2) | En Studio (23 nov), un sobrevuelo de 293 s con radio 4,000 y semilla 12345 dio 33 cuadros por segundo, 83 cuadros de más de 50 ms en marcha (el peor, 25.2 s) y horneados o piezas que esperaron de 4.8 a 40.9 s, con 4,116 horneados en la partida (§8). **No sirve para comparar**: durante el vuelo se hicieron comprobaciones desde aquí en el hilo principal del jugador, con 4 hilos de cálculo de más para comparar, y la partida llegó cerca de donde Studio se cuelga (hacia los 4,600 horneados; pendiente 33). También puede influir dibujar los materiales (mapas de relieve y rugosidad en cada trozo) en la gráfica integrada. Para saberlo: repetir el vuelo de comparación (radio 4,000, «Suelo · 20», 250 studs/s, semilla 1521289797) con Studio recién abierto y sin nada más; si baja de los 60 cuadros por segundo de la 4a.4, el mismo vuelo sin materiales. En ese vuelo, ver también que las piezas del anillo sellado llevan su material (es el mismo código que las horneadas, pero no se vio) | Este chat (Miguel reabre Studio) |
| 54 | Pruebas de la 4c.3 (segunda capa) | La versión final (capas recortadas y cediendo sitio) solo se comprobó en modo edición y arrancando Play sin errores (§8). Falta, con Studio recién abierto: (1) el vuelo de comparación del pendiente 53 con «Materiales» y «Capas» encendidos, y repetirlo con «Capas: Sin» y con «Materiales: Sin», para medir horneados, cuadros y triángulos; (2) la cámara quieta cerca del suelo (12 y 67 studs): que el detalle ya no quede frenado por las capas («detalle frenado» debe volver a 0 o a lo de sin capas) y que salgan «soltadas para hacer sitio» cuando falte; (3) mirar de cerca, a pocos studs, un borde entre dos materiales muy distintos (roca y pasto, playa y pasto, nieve y roca) con y sin capas: degradado sin cortes, sin parpadeo entre la capa y el trozo, sin cuadros en los bordes de los trozos y sin capas que desaparezcan en el borde de la pantalla (la capa recortada tiene otra caja que su trozo); (4) que las capas del anillo salen (línea «en el anillo») y que una ranura que tuvo una capa vuelve opaca al usarse para un trozo; (5) los interruptores en marcha y el informe al parar; (6) que Miguel lo vea y lo apruebe. Si algo falla, las decisiones están en §1 y el código en §6 | Este chat · Miguel |
| 55 | Tope de triángulos cerca del suelo, aun sin capas | Con la cámara quieta a 12 studs del suelo (radio 4,000), solo los trozos ya suman 379 y 873,000 triángulos, y el detalle se frena desde 850,000 (§8, 4c.3). En vuelo no se había visto (como mucho 154 trozos). Mirarlo en las pruebas del pendiente 54; si molesta, opciones para Miguel: subir el tope, menos detalle lejos (distancia de cambio, trozos lejanos con menos celdas) o recortar más | Este chat · Miguel |

| 56 | Cierre de 4d.1 · Mar | **8 dic, v4.13:** anclaje de costa corregido; 191 vértices comprobados, sin movimiento tras el cambio. Integración y limpieza sin fallos; pendiente guardar/publicar por Miguel. Miguel pidió ajustar antes de pasar a líquidos: revisión estética aún abierta, sin cambio de paleta. La arista del cráter persiste sin agua y requiere diagnóstico separado. Se conservan pendientes de carga al subir (8–9 s en v4.12) y detalle limitado (55). 4d.2 no iniciada. | Este chat · Miguel |

## 12. Fuentes

- [[06 Arquitectura planetaria (PLANEX)]] y sus enlaces.
- AssetService · Roblox Creator Docs: https://create.roblox.com/docs/reference/engine/classes/AssetService
- EditableMesh · Roblox Creator Docs: https://create.roblox.com/docs/reference/engine/classes/EditableMesh
- Terrain · Roblox Creator Docs: https://create.roblox.com/docs/reference/engine/classes/Terrain
- Custom terrain materials · Roblox Creator Docs: https://create.roblox.com/docs/parts/custom-terrain-materials
