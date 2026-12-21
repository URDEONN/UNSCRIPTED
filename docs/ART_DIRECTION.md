# Dirección artística

El objetivo del Sprint 01 es una vista aérea ortográfica e inclinada de un entorno rural tridimensional de pixel art semirrealista. El diagnóstico actual usa geometría de calibración. No fija la estética del mundo.

## Arquitectura en el bosque

El Sprint 02A conserva la escala, iluminación de mediodía y resolución interna de 01. La pequeña vivienda de zinc combina tablas gastadas y cierres metálicos. El chalet usa ladrillo, estuco y faldones de teja escalonados. La casa del alero emplea pórtico de madera, apoyos de piedra y garaje. La vivienda de dos niveles retranquea su segundo volumen y abre una terraza hacia la calle. Los equipamientos utilizan rótulos propios. El tratamiento de cubiertas debe conservarse al girar y alejar la cámara.

Se revisaron A1, A3, B1, B3 y C2 localmente. De C2 se tomó la alternancia entre solares y frentes ocupados. Para D2 se dispuso de la descripción de calles curvas y corredores de arbolado. La fotografía no se pudo recuperar. La vista del bosque y los vídeos de 01 se usaron para evaluar escala y paleta. Los originales y sus derivados se mantienen fuera de Git.

## Referencias y autoría

La [referencia local](REFERENCE_ANALYSIS.md) orientó la escala del encuadre, el contraste del sotobosque, el moteado de la hoja y la economía de luz en los vehículos. La geometría, curva, materiales y flota son originales. Mantener las referencias y sus derivados fuera de la importación y del historial.

## Decisiones comprobadas en 01

El claro se abre hacia el interior de una curva que sale por el sector superior derecho. La pradera deja descansar la vista entre masas de follaje. Reservar los tonos cálidos intensos para carrocerías, flor y hojas iluminadas. Mantener una cuña de sombra entre troncos y un margen de tierra sin línea lateral blanca.

La primera pasada formaba anillos de grietas, un suelo demasiado liso y una línea demasiado blanca. Se discretizó el campo de materiales, se fragmentó la máscara de grietas y se bajó la tinta. El primer vivero presentaba brillos amarillos finos. Se ajustaron verdes, huecos, corteza, tamaño de hoja y normales del pasto. Se adelantó el compacto para evitar una oclusión inicial y se redujo la energía de mediodía.

Cuadrado final a 50° con tráfico, Y 76,59, desviación 29,57, saturación 37,85 %, bordes 21,49 %. La mediana del video privado da Y 74,54 y desviación 25,04. La mediana elimina coches y suaviza hojas, por lo que la diferencia incluye el método de muestreo. Los vehículos aún se ven más limpios, el claro es más amplio y la vegetación se mueve menos que en el video. La decisión artística queda en manos del usuario.

## Criterios de trabajo

- Una unidad equivale a un metro. Comparar ruedas, carriles y vegetación con siluetas humanas de escala conocida. Cuidar la lectura de vehículos pequeños a vista de pájaro.
- Partir de las mediciones del fondo. Verdes oliva #373c23 y #565e38, pastizal #788252, neutro #54534e y luces #8d9567. Evaluar el resultado con sol y ambiente.
- Distribuir árboles en grupos según suelo, humedad, exposición y pendiente. Alternar edad, densidad, claros, matorral y bordes. Variar troncos y copas reconocibles, evitar conos definitivos y repetición uniforme.
- Buscar relieve orgánico, cunetas, huellas del uso del terreno, hierba, flores y rocas a escala. Coordinar la carretera con el relieve.
- Sol legible, sombras coherentes y ambiente más frío. Profundidad atmosférica suave con bloom limitado, sin contornos negros dominantes. Interfaz mínima, independiente y ocultable.

## Aceptación posterior

Capturar dos giros y tres distancias, con y sin interfaz. Inspeccionar a escala 1:1 las siluetas, el sombreado y la relación entre píxel y objeto. Comparar fotogramas consecutivos al desplazar la cámara en diagonal, girarla y seguir un vehículo. Rechazar vibración de bordes estáticos, cambios bruscos de LOD, desenfoque, sombras desconectadas o repetición obvia. Archivar semilla, hora, configuración, captura y explicación de cualquier defecto.
