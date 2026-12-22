# Circulación autónoma

simulation/vehicles/transito.gd contiene los registros lógicos y el reloj fijo de 30 Hz. La flota empieza con 28 vehículos por sentido. Cada ID es estable en su flota. Restablecer la semilla o aplicar una configuración reinicia los registros. El líder de cada vehículo es el siguiente en orden circular del mismo carril. No hay adelantamientos. Desvío separa a los coches que toman una calle y recompone los líderes al volver.

Los accesos rurales tienen prioridad. Las solicitudes de salida usan el centro del cruce y dejan salir a quien no puede frenar. En los cruces interiores se comparan trayectorias, espacio de salida, prioridad, espera e ID. La envolvente se amplía para maniobras de giro. Los camiones necesitan perfiles de ruta, longitud útil y giro compatible, sin retorno en fondo de saco. Son criterios de jugabilidad. Un cierre temporal filtra los nuevos viajes. F7 muestra los carriles y Tab destaca un itinerario. El registro del vehículo utiliza tipo e ID para recuperar la misma malla y pintura.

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

Los faros son emisivos configurables y las luces traseras cambian por instancia. Presupuesto actual de cero luces puntuales por vehículo. El sol genera las sombras. Hay hasta ocho estelas próximas, desactivadas en baja. El escape exige camión acelerando. El polvo exige que la posición trasera esté a más de 3,48 m del eje. La circulación normal permanece sobre asfalto, de modo que el polvo no se demostró en una pista de tierra. No existe conducción fuera de carretera.
