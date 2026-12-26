# Circulación autónoma

simulation/vehicles/transito.gd contiene los registros lógicos y el reloj fijo de 30 Hz. La flota empieza con 28 vehículos por sentido. Cada ID es estable en su flota. Cambiar de mundo o modificar la cantidad de vehículos en el laboratorio reinicia los registros. Ajustar la luz o los km/h conserva los viajes. El líder de cada vehículo es el siguiente en orden circular del mismo carril. No hay adelantamientos. Desvío separa a los coches que toman una calle y recompone los líderes al volver.

## Modo lineal (travesía, generador 3)

En el generador 3 la vía es una carretera abierta de ~1440 m entre dos esquinas opuestas, con extensiones fuera del mapa en ambos extremos. `Transito` recibe `lineal=true`: la abscisa `s` no se envuelve, la cadena de líderes termina en el último vehículo de cada sentido (`lider=-1`) y el orden de la flota se recalcula al reciclar y cada 30 pasos.

El reciclaje ocurre fuera de la vista: al cruzar `salida`, el vehículo busca un hueco libre de al menos `HUECO_MINIMO=6.5 m` por delante y por detrás en la plaza de `entrada` (abscisa `mapa.entrada`, a `DESTINO=45 m` del origen). Si el hueco existe reaparece manteniendo ID, variante y posición relativa; si no, se detiene en su línea de retención (`longitud-medio-RETIRO` en el extremo de salida, `medio+RETIRO` en el de entrada, `RETIRO=10 m`) y reintenta cada paso hasta que la cola ceda. `circulacion.gd` corrige la pose interpolada tras el salto y oculta los vehículos cuyas ruedas quedan fuera del terreno. El tráfico urbano (`desvio.gd`) no opera en este escenario; su activación por las conexiones exteriores es la Fase B. La densidad se configura en vehículos por sentido y la colocación inicial es secuencial con separación física real, de modo que la flota se recorta si excede la capacidad del trazado.

## Prioridad y recuperación en 02B.2

En 02B una petición de retorno podía tratarse como un giro de entrada todavía en ejecución al recorrer una sola calle. La línea de detención a 13 m podía detener a un conductor dentro de los 12,95 m que el solicitante necesitaba libres. Dos accesos cercanos podían trabarse incluso en lados opuestos del origen del circuito. La geometría y la posición guardadas permitían repetir ambas dependencias al volver a cargar.

En cada paso, Desvío distingue la huella de entrada, la petición y el giro comprometido. Compara trayectorias, mide la distancia circular a los parachoques y deja salir a quien ya rebasó la línea o no puede frenar. Edad y luego ID ordenan las peticiones. La coordinación entre solicitudes de retorno conserva un margen de 120 m. Para una entrada se calcula la distancia de dos líneas de detención, dos vehículos largos y el solicitante. Se comprueba el espacio de salida y la distancia de la parte trasera a la tangente rural. Las prioridades internas comparan las esperas al comienzo del paso para que el orden de visita no altere los empates. En el interior, las bocas unidas por menos de 10 m útiles comparten permiso hasta que sale la parte trasera. Es una política conservadora que puede limitar la capacidad de cruces muy juntos.

Cada segundo se recorre la cadena del impedimento más próximo de cada vehículo con al menos 3 s de espera. Un ciclo permite suspender solicitudes pendientes y verificar la recuperación por distancia recorrida. El permiso de un giro comprometido se conserva. F7 distingue ciclos y esperas ordinarias. Las recuperaciones cuentan el progreso comprobado tras una intervención, incluidas las esperas prolongadas sin bloqueador explícito. Ctrl + F7 permite revisar la cadena y los eventos locales.

Se reconstruyen las cesiones en cada carga. Tras un cambio se revisan las rutas, se conservan los viajes vigentes y se proyectan los afectados en un tramo compatible. Si se ha perdido el acceso de origen se busca desde el carril actual. Un coche sin salida espera en su posición y reintenta el cálculo de forma periódica. Los cierres cortan las nuevas entradas y permiten circular a quien ya ocupa la vía. Los camiones necesitan perfiles de carretera, longitud útil y giro compatible, sin retorno en fondo de saco.

## Seguimiento

La separación objetivo en reposo es de 4,45 m detrás del parachoques del líder, o 5,8 m si el seguidor es camión. Se suman una componente de reacción, una reserva cuadrática con la velocidad y una corrección al acercarse a un líder más lento. Se mantiene el integrador y la guarda física de 02B para conservar las posiciones heredadas sin desplazar la fila. El objetivo puede superar el espacio real mientras se disuelve una cola.

La velocidad deseada depende de la referencia configurable de 64 km/h, de la variación individual y de la reducción para camiones. El ajuste no constituye un límite legal estricto. Se anticipa la curva con la dirección de los siguientes 10–21 m. El conductor compara objetivo, velocidad del líder y separación neta tras descontar las semilongitudes. Se calculan todas las aceleraciones antes de avanzar. Una guarda limita el paso al hueco libre. El frenado visible se activa por debajo de −0,55 m/s². La posición se mide sobre el eje horizontal, con pequeñas diferencias respecto a la distancia real de cada carril.

El catálogo completo de 59 modelos (IDs 0–58, familias, dimensiones, batalla, clase pesada, uso y compatibilidad vial) vive en `simulation/vehicles/catalogo_vehiculos.gd`. Los IDs 0–13 conservan sus dimensiones históricas:

|ID|Tipo|Largo m|Batalla m|Clase|
|---:|---|---:|---:|---|
|0|Compacto|3,96|2,48|Ligero|
|1|Sedán|4,68|2,76|Ligero|
|2|SUV|4,75|2,81|Ligero|
|3|Pickup|5,36|3,21|Ligero|
|4|Furgoneta|5,88|3,45|Ligero|
|5|Camión|8,64|5,15|Pesado|
|6|Hatchback|4,22|2,58|Ligero|
|7|Familiar|4,86|2,82|Ligero|
|8|Coupé|4,48|2,68|Ligero|
|9|Minivan|5,08|3,05|Ligero|
|10|Pickup doble cabina|5,64|3,42|Ligero|
|11|Taxi|4,68|2,76|Ligero (librea fija negro/amarillo)|
|12|Camión plataforma|8,40|4,95|Pesado|
|13|Microbús urbano|8,60|4,85|Pesado (franja variable)|

La orientación une dos muestras de carril separadas por la batalla. La pose visual extrapola solo la fracción del paso actual. `rendering/taller.gd` construye las 59 carrocerías con una sola superficie por vehículo, combinando `_civil`, `_camion_modular`, `_bus`, `_escarabajo`, `_kombi`, `_ambulancia` y `_escolar` sobre los componentes de `rendering/vehiculos/` (ruedas y llantas, ópticas, parrillas, parachoques, alerones, balizas y molduras). `rendering/circulacion.gd` comparte un único material (`chapa.gdshader`) con variación determinista por instancia mediante `usar_tinte`, `tinte_chapa` y `desgaste` sobre la banda alfa `0,70–0,89` (sin teñir cristales, luces, neumáticos ni libreas fijas). `rendering/vehiculos/variantes.gd` resuelve pintura, condición, llantas y accesorios por semilla con flujos hash independientes, y `taller.modelo(tipo, semilla, overrides)` cachea las mallas resultantes. `core/persistence/mundo.gd` conserva el campo opcional `catalogo` y la `variante` de cada vehículo: las partidas anteriores sin esos campos siguen cargando con la secuencia original de 6 u 14 tipos. `Transito.es_pesado(tipo)` delega en el catálogo y agrupa todos los pesados (camiones, buses, servicios pesados) para restricciones viales, distancias de seguimiento y estelas de escape; la caché de itinerarios urbanos en `desvio.gd` se indexa por esa clase y no por un tipo concreto. La selección del tráfico civil es ponderada por familia (`Cat.elegir_ponderado`, `PESOS_CATEGORIA`) y excluye transporte público y emergencias. Al incorporar una variante, editar la entrada correspondiente en `catalogo_vehiculos.gd` y `tests/catalogo_vehiculos.gd`. Verificar ruedas y gálibo con giro e inclinación opuestos.

La carrocería conserva emisión configurable y freno por instancia. Cada vehículo visible tiene un proyector sin sombras. La cámara ortográfica y el alcance del haz delimitan la selección, incluso con la simulación en pausa. Los proyectores se reutilizan hasta el límite de 128 vehículos de la flota jugable. La presentación interpola las dos últimas poses confirmadas, incluso al consumir varios pasos en un cuadro. El sol genera las sombras. Hay hasta ocho estelas próximas, desactivadas en baja. El escape exige camión acelerando. El polvo exige que la posición trasera esté a más de 3,48 m del eje. La circulación normal permanece sobre asfalto, de modo que el polvo no se demostró en una pista de tierra. No existe conducción fuera de carretera.
