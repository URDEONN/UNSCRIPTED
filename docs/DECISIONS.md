# Registro de decisiones

## Sprint 03B · Geometría facetada de Humanos V1

Los torsos y las extremidades comparten perfiles rectangulares ahusados en los tres LOD. La malla toma las longitudes de las articulaciones de reposo y el calzado sitúa la suela en el plano del suelo. El vestuario conserva sus rasgos principales en los LOD simplificados. Las imágenes de referencia se consultan desde la carpeta externa.

## Sprint 02E.4 · Base para la integración

Se fija `4643c43` como referencia para repetir las pruebas de arquitectura tras incorporar vialidad y cierres. El contrato de herramientas de 02E.1-A establece un único módulo activo por mundo. La integración deberá comprobar ese contrato junto con la persistencia de viviendas y la protección de la calzada ante la terraformación.

La rama de integración mantiene VIAL como herramienta base y registra CIERRES y ARQUITECTURA en el mismo gestor por mundo. El menú suspende temporalmente la herramienta activa; al cerrarlo, arquitectura recupera su modo. Las partidas guardan los estados de los tres módulos. La conducción convierte las cajas de cierres al plano XZ antes de indexarlas, aceptando centros y ejes en Vector2 o Vector3.

## Sprint 02E.3 · Constructor arquitectónico

El documento V2 incorpora cercos y admite lectura de V1. La conducción usa cajas por tramo y apoyos a cota de terreno, con subpasos adaptativos. El barrio emplea el controlador normal y guarda en `user://02e3/`.

## Sprint 02E.1-A · Estabilización vial

La superficie de veredas se obtiene por diferencia contra las calzadas y los pavimentos de encuentro. El recorte queda en la geometría visual y conserva los identificadores, carriles y reglas de circulación de la red. La escena jugable mantiene el gestor de construcción como nodo local y le entrega los eventos libres de la GUI. [Contrato](CONTRATO_HERRAMIENTAS_02E_1.md).

## Sprint 02E-A · Vialidad

[Informe de implementación y pruebas](SPRINT_02E_A_VIAL.md).

## Sprint 02D · integración general

Se preservan los tres historiales. La colisión de cercos sigue el avance de obra y los cristales usan el mismo campo de nubes que las carrocerías. [Informe de integración](INTEGRACION_02D.md).

## Sprint 02D-C · atmósfera y contacto

La proyección de nubes y la atenuación de luz direccional comparten campo, escala y desfase. Los receptores que ya incluyen `rendering/shaders/nube_solar.gdshaderinc` conservan el contrato y los reciben desde `AmbienteRural.conectar_receptores`. El sistema de contacto usa oclusión de alcance corto además de las sombras solares existentes. Las ramas de vehículos y viviendas se pueden integrar sin cambios de malla ni formato de partida.

## Sprint 02C · mundo y presentación

Se mantiene el formato v4 y se acepta v3. La pose estacionada se guarda sin asignar una ruta inválida. Los permisos de IA se liberan al tomar el control, mientras que la carrocería sigue ocupando espacio en cruces y plazas. Los perfiles de sombra usan ortogonal en Baja, dos cascadas en Media y cuatro en Alta, con alcance según la cámara. La construcción conserva cinco etapas lógicas y anima componentes según el tiempo de la obra. Los semáforos conservan su funcionamiento independiente del suministro eléctrico.

## Travesía (generador 3)

- El generador 3 convive con los circuitos 1 y 2 como escenario alternativo: misma superficie, aplanado y vegetación, sólo cambia el trazado. La curva abierta de ~1440 m une esquinas opuestas y sus extensiones de 320 m por los tangentes quedan fuera del mapa; la malla de distancias se limita al terreno para no indexar fuera de rango.
- El tráfico lineal reutiliza el mismo `Transito` con bandera `lineal`: abscisa sin envolver, líderes abiertos y reciclaje en los extremos. El orden de la flota se recalcula sólo al reciclar y cada 30 pasos porque el orden por abscisa es estable entre teletransportes.
- El reciclaje exige hueco libre por delante y por detrás en la plaza de destino (`HUECO_MINIMO`, `DESTINO`, `RETIRO`); sin hueco el vehículo se detiene en su línea de retención y reintenta cada paso, evitando solapes y teletransportaciones visibles. Las conexiones exteriores (`entrada`/`salida` de `Comarca`) quedan registradas como puntos de enganche para la Fase B sin implementar comercio, transporte ni NPC todavía.
- El desvío urbano se limita al generador 3 porque sus itinerarios, reservas y retornos asumen un circuito cerrado; en los generadores 1 y 2 sigue funcionando completo. Es una limitación temporal de la Fase A.
- Con ~1440 m de vía la capacidad práctica ronda los 200 vehículos con el seguimiento actual (hueco deseado ~5–10 m por sentido). A 256 la demanda satura el trazado y se produce atascamiento con solapes transitorios menores a ~0,5 m, límite del modelo que no corrige posiciones. La densidad del tráfico se configura en vehículos por sentido en lugar de una cantidad fija.

## Catálogo vehicular de 59 modelos

- Un único catálogo de datos (`simulation/vehicles/catalogo_vehiculos.gd`) describe los 59 modelos; el generador (`rendering/taller.gd`) y las variantes (`rendering/vehiculos/variantes.gd`) no conocen el estado de tráfico. La selección ponderada del pool civil vive en `PESOS_CATEGORIA` y excluye transporte público y emergencias hasta que existan servicios y rutas.
- Las variantes usan flujos hash independientes por atributo (patrón de `vg_variation.gd`/`VGDamagePlan` de SimpleGodot3DVehicleGen, MIT, como referencia sin código copiado), de modo que cambiar la condición no altera la pintura ni la identidad del modelo.
- La compatibilidad vial urbana sólo distingue vehículo pesado de ligero; la caché de itinerarios en `desvio.gd` se indexa por `Cat.es_pesado(tipo)` y no por un tipo concreto, porque el catálogo ya no tiene un único camión.
- Los modelos pesados y de servicio marcados sin `trafico` se inspeccionan en el taller vehicular hasta que la navegación admita sus dimensiones.

## Sprint 02B.2

- La simulación sigue a 30 Hz. El reloj avanza un minuto virtual por segundo simulado para recorrer un día en una sesión de 24 minutos a ×1. El límite de seis pasos por cuadro reduce el ritmo solicitado y se indica en pantalla. El autoguardado y las fechas usan tiempo real.
- Los mundos de generador 1 conservan la carretera histórica incluso después de guardarse en esquema 3. El generador 2 modifica el circuito mediante una secuencia determinista de la semilla. La tala registra puntos estables del bosque base y se combina con la exclusión temporal de las obras.
- Los pasos acelerados usan la misma lógica de tráfico. La presentación conserva sólo las dos últimas poses para interpolar y reutiliza los proyectores de los vehículos que pueden iluminar la vista. La lista se calcula en el espacio de la cámara para que siga al zoom incluso con el reloj en pausa.

## Sprint 02B.1

- La ocupación física tiene precedencia sobre una petición. Se reconstruyen las reservas desde la trayectoria y la huella al cargar. Una fila debe poder salir antes de cerrar una aproximación.
- La red mantiene carriles dirigidos independientes. Se elige pista antes de entrar y se conservan ejes y anchos para las partidas anteriores. Una ampliación exige una operación de edición validada.
- El instante Unix en milisegundos determina el orden de las versiones. Windows aplica las reglas de zona horaria en un proceso local en segundo plano. El nombre de una copia y su miniatura se almacenan aparte para conservar su contenido.

## Sprint 01

|Decisión|Motivo|Revisión|
|---|---|---|
|08 · Entrada rural y diagnóstico separado|Evitar que las pruebas de Orbita dependan de la escena elegida.|Se ejecutan las dos y el laboratorio en Validar-Proyecto.|
|09 · Una superficie y una Curve3D|Compartir altura y tangentes evita solapamiento de carretera y terreno.|El método de estación más próxima solo contempla un circuito sin cruces.|
|10 · Generación propia con FastNoiseLite, ArrayMesh y MultiMesh|Mantener una sola dependencia de ejecución. El área cabe en memoria.|Perfilar la espera de regeneración antes de repartir trabajo en hilos o introducir Terrain3D.|
|11 · Forward+, 50°, mediodía, 960×540|Siluetas legibles y margen según matriz. Mobile fue más rápido en un sondeo aislado.|Comparar paridad de sombra y oclusión antes de cambiar.|
|12 · Reloj fijo y datos lógicos sin nodos|Misma respuesta a 30 y 144 Hz, mediciones controladas.|Reservar persistencia y navegación de red vial para futuros alcances.|
|13 · Rama de sprint y PR en borrador|Autorización expresa solo para sprint/01-rural-environment en URDEONN/UNSCRIPTED.|Sin merge ni publicación del juego.|

## Fase 0

|Decisión|Motivo y alternativa evaluada|Consecuencia y revisión|
|---|---|---|
|01 · Godot 4.8 estable, Windows y GDScript tipado|El ejecutable instalado funciona. El objetivo es local y offline. La plataforma web de Patch no admite este binario de PC.|Sin exportación, publicación, servicios de pago ni nueva instalación del motor.|
|02 · Escena técnica como entrada provisional|Comprueba la infraestructura sin adelantar el mundo ni mantener un menú vacío.|Conservar el diagnóstico como escena independiente al cambiar la entrada. Ningún controlador global.|
|03 · Forward+ inicial|El [motor](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) permite más opciones de iluminación y efectos avanzados en Forward+. Mobile redujo el coste base en la RTX 3050. Compatibility ofrece OpenGL para equipos con menos capacidades, con menos funciones y dos picos en esta pasada.|El proyecto usa el valor predeterminado de escritorio. Reconsiderar Mobile tras medir follaje, luces, transparencias y sombras con la misma calidad. Probar fallback real antes de prometer compatibilidad.|
|04 · Imagen nativa en Fase 0|Permite observar texto, sombras y costes sin composición adicional. Se sustituyeron cajas delgadas por un shader analítico al ver discontinuidades en la retícula.|La estabilización pixel art y el escalado por SubViewport quedan en el Sprint 01.|
|05 · CLI y puente MCP opcional|El servidor nativo probado aporta herramientas de edición y pruebas en vivo. El juego debe vivir sin él.|Plugin de editor versionado con licencia. Binario verificable local. Mantener CLI para regresiones y para sesiones sin herramientas MCP.|
|06 · Sistemas y presentación separados|Controlar población mediante nodos vincularía la persistencia a su visibilidad. Los registros y los índices se pueden medir por separado.|Diseño pendiente de implementación. FastNoiseLite, MultiMesh y recursos compartidos son la primera prueba antes de nuevos binarios, ECS o extensiones.|
|07 · Evidencia local verificable|Las ventanas con decoración perdieron 25 px de área útil y una prueba llegó a medir una escena sin montar.|Forzar área cliente sin bordes en la herramienta, validar tamaño, revisar errores y PNG, conservar solo mediciones válidas en captures/benchmarks y resumirlas en Git.|
|08 · Urbanismo 02A|La nueva secuencia autorizada de construcción, habitantes, control y consecuencias sustituye el calendario provisional de VFX.|Preservar los laboratorios y el historial de 01.|
|09 · Una superficie por tesela|Los cruces superpuestos causan parpadeo y rompen la continuidad.|Combinar perfiles sobre vértices comunes y mantener la topología en intervalos lógicos.|
|10 · Cambios reversibles|Las restauraciones por copia de la comarca alteran parcelas vecinas y consumen memoria.|Registrar operaciones por ID, recomponer contribuciones desde la base y restaurar sólo los lotes afectados.|
|11 · Capacidad y ocupación|Construir una casa no demuestra que exista un residente.|Mantener población a cero. El catálogo declara plazas futuras.|
|12 · Cruces compartidos|La interpolación de códigos de material creaba manchas entre tierra y asfalto.|Usar campos de distancia por perfil sobre la misma triangulación. El asfalto tiene prioridad y la acera se estrecha junto a perfiles sin vereda.|
|13 · Navegación 02B|La excursión única perdía vigencia al prolongar la calle.|Planificar por carril y tiempo de viaje. Reservar movimientos conflictivos y conservar al vehículo aislado en espera de una conexión.|
|14 · Partidas locales|Perder un archivo durante una sustitución dañaría el mundo.|Crear generaciones independientes por ID, verificar los bytes y preparar la simulación antes de cambiar la escena. Separar los ensayos de F8.|

## 02B.3 · Interfaz y estado

Los controles del CanvasLayer comparten un Theme nativo. La cabecera reutiliza la textura limpia del mundo detenido. Las vistas de construcción se generan fuera del juego y se identifican por perfil, geometría, sentido o variante. La comparación de F8 conserva el estado vivo y separa la flota y el terreno cuando se aplican parámetros de simulación. Las preferencias del cliente son independientes del esquema 3.

## 02D-B · Arquitectura residencial V3

|Decisión|Motivo y alternativa evaluada|Consecuencia y revisión|
|---|---|---|
|01 · Receta determinista por (tipo, variante, id) en módulo aparte|Sub-generadores por dominio evitan que el jardín regenere la techumbre y permiten caché por clave de contenido. Se descartó seguir con `variante % 6` y colores sueltos.|La identidad sobrevive a guardado, cámara y reconstrucción. El id es la semilla; las partidas antiguas obtienen receta estable por id existente.|
|02 · Etapa 4 = estructura, etapa 5 = terminaciones en residenciales|Antes toda la geometría se marcaba en etapa 4 y la etapa 5 solo añadía jardín/cierres. Ahora el marcado por vértice separa muros (visibles en etapa 4) de techumbre/vanos/accesorios (animados en etapa 5).|Sin sustituir las cinco etapas ni el reloj. No residencial conserva el comportamiento previo.|
|03 · Colores por índice de paleta en la receta|La clave de caché usa índices discretos; las viviendas con la misma receta comparten la misma ArrayMesh.|Reduce el número de mallas únicas frente a una semilla por color continuo.|
|04 · Accesorios de patio como geometría fusionada en la misma malla|Un solo ArrayMesh por edificio mantiene el coste de nodos igual que antes; los objetos se eligen por máscara de bits y ranuras que evitan la puerta.|Detalle cercano sin nodos extra ni procesos por vivienda. Representación lejana sigue siendo volumen+color.|
|05 · Anexo de ampliación solo en familias D/H y pocos E/F/G, nunca R07|La casa pareada comparte medianero y no admite anexos laterales; el fondo del solar admite un volumen de una planta sin tocar el trazado vial.|Cumple «casas ampliadas» sin riesgo de colisión con la vivienda vecina trasera en la mayoría de parcelas.|

|06 · Cierres modulares como polilínea 3D con longitud útil nominal|La colocación por arrastre exige conexión exacta entre segmentos; un módulo de longitud fija por estilo con último tramo paramétrico evita deformar pilares ni barrotes. La polilínea con puntos 3D ya admite pendientes y futuras curvas sin cambiar la API.|`planificar()` devuelve el layout sin geometría para ghost y editor; `trazar()` deduplica pilares por posición. Los cierres residenciales delegan en el mismo sistema, manteniendo los estilos de `perfil.gd`.|
|07 · Pilares compartidos por deduplicación posicional|Juntas de módulo, vértices y bordes de abertura convergen en el mismo punto; emitir un solo pilar por coordenada evita duplicados y doble geometría.|Coste por vértice constante; la apertura vehicular refuerza sus dos postes.||08 · R07 excluido de cubierta a cuatro aguas|El muro cortafuegos interior sobresale del alero; solo los hastiales de dos aguas lo cubren. Se parametrizó `techo(forzar_dos_aguas)` en vez de bifurcar por tipo dentro del helper.|La casa pareada conserva la techumbre histórica; el resto de viviendas mantiene la variedad de techos.|
|09 · Portón peatonal con variantes de receta en el módulo|La API de cierres recibe `porton` por abertura y reproduce hoja ajar/metálica/doble madera del sistema anterior.|Los portones residenciales recuperan variedad sin duplicar lógica en arquitectura.gd.|
|10 · Colisión del cerco vía huella_solida, no física|El juego resuelve obstáculo-vs-vehículo con cajas OBB del descriptor del edificio; añadir una caja fina en la línea del cerco reutiliza el sistema sin tocar vehículos ni renderer.|Los autos no cruzan la reja; los peatones no usan esta colisión. Los vanos peatonales se mantienen sólidos para vehículos (medida ~1.1–1.5 m).|
