# Circulación autónoma

simulation/vehicles/transito.gd contiene los registros lógicos y el reloj fijo de 30 Hz. La flota empieza con 28 vehículos por sentido. Cada ID es estable en su flota. Cambiar de mundo o modificar la cantidad de vehículos en el laboratorio reinicia los registros. Ajustar la luz o los km/h conserva los viajes. El líder de cada vehículo es el siguiente en orden circular del mismo carril. No hay adelantamientos. Desvío separa a los coches que toman una calle y recompone los líderes al volver.

## Prioridad y recuperación en 02B.2

En 02B una petición de retorno podía tratarse como un giro de entrada todavía en ejecución al recorrer una sola calle. La línea de detención a 13 m podía detener a un conductor dentro de los 12,95 m que el solicitante necesitaba libres. Dos accesos cercanos podían trabarse incluso en lados opuestos del origen del circuito. La geometría y la posición guardadas permitían repetir ambas dependencias al volver a cargar.

En cada paso, Desvío distingue la huella de entrada, la petición y el giro comprometido. Compara trayectorias, mide la distancia circular a los parachoques y deja salir a quien ya rebasó la línea o no puede frenar. Edad y luego ID ordenan las peticiones. La coordinación entre solicitudes de retorno conserva un margen de 120 m. Para una entrada se calcula la distancia de dos líneas de detención, dos vehículos largos y el solicitante. Se comprueba el espacio de salida y la distancia de la parte trasera a la tangente rural. Las prioridades internas comparan las esperas al comienzo del paso para que el orden de visita no altere los empates. En el interior, las bocas unidas por menos de 10 m útiles comparten permiso hasta que sale la parte trasera. Es una política conservadora que puede limitar la capacidad de cruces muy juntos.

Cada segundo se recorre la cadena del impedimento más próximo de cada vehículo con al menos 3 s de espera. Un ciclo permite suspender solicitudes pendientes y verificar la recuperación por distancia recorrida. El permiso de un giro comprometido se conserva. F7 distingue ciclos y esperas ordinarias. Las recuperaciones cuentan el progreso comprobado tras una intervención, incluidas las esperas prolongadas sin bloqueador explícito. Ctrl + F7 permite revisar la cadena y los eventos locales.

Se reconstruyen las cesiones en cada carga. Tras un cambio se revisan las rutas, se conservan los viajes vigentes y se proyectan los afectados en un tramo compatible. Si se ha perdido el acceso de origen se busca desde el carril actual. Un coche sin salida espera en su posición y reintenta el cálculo de forma periódica. Los cierres cortan las nuevas entradas y permiten circular a quien ya ocupa la vía. Los camiones necesitan perfiles de carretera, longitud útil y giro compatible, sin retorno en fondo de saco.

## Seguimiento

La separación objetivo en reposo es de 4,45 m detrás del parachoques del líder, o 5,8 m si el seguidor es camión. Se suman una componente de reacción, una reserva cuadrática con la velocidad y una corrección al acercarse a un líder más lento. Se mantiene el integrador y la guarda física de 02B para conservar las posiciones heredadas sin desplazar la fila. El objetivo puede superar el espacio real mientras se disuelve una cola.

La velocidad deseada depende de la referencia configurable de 64 km/h, de la variación individual y de la reducción para camiones. El ajuste no constituye un límite legal estricto. Se anticipa la curva con la dirección de los siguientes 10–21 m. El conductor compara objetivo, velocidad del líder y separación neta tras descontar las semilongitudes. Se calculan todas las aceleraciones antes de avanzar. Una guarda limita el paso al hueco libre. El frenado visible se activa por debajo de −0,55 m/s². La posición se mide sobre el eje horizontal, con pequeñas diferencias respecto a la distancia real de cada carril.

|Tipo|Largo m|Batalla m|
|---|---:|---:|
|Compacto rojo|3,96|2,48|
|Sedán marfil|4,68|2,76|
|SUV grafito|4,75|2,81|
|Pickup teja|5,36|3,21|
|Furgoneta|5,88|3,45|
|Camión|8,64|5,15|

La orientación une dos muestras de carril separadas por la batalla. La pose visual extrapola solo la fracción del paso actual. rendering/taller.gd construye cada carrocería por perfiles y superficies. rendering/circulacion.gd comparte las seis mallas y un material. Al incorporar una variante, extender longitudes, batallas, perfiles, colores, selección de tipo, montaje de mallas y pruebas. Verificar ruedas y gálibo con giro e inclinación opuestos.

La carrocería conserva emisión configurable y freno por instancia. Cada vehículo visible tiene un proyector sin sombras. La cámara ortográfica y el alcance del haz delimitan la selección, incluso con la simulación en pausa. Los proyectores se reutilizan hasta el límite de 128 vehículos de la flota jugable. La presentación interpola las dos últimas poses confirmadas, incluso al consumir varios pasos en un cuadro. El sol genera las sombras. Hay hasta ocho estelas próximas, desactivadas en baja. El escape exige camión acelerando. El polvo exige que la posición trasera esté a más de 3,48 m del eje. La circulación normal permanece sobre asfalto, de modo que el polvo no se demostró en una pista de tierra. No existe conducción fuera de carretera.
