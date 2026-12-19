# Carretera y carriles

La fuente de navegación es Comarca.via, una Curve3D cerrada por repetición de posición y tangente. Longitud horizontal medida de 1.062,254 m. Los pares de _punto(x,z,dx,dz) definen posición y tangente Bézier. Si se cambia la ruta, mantener sus muestras a más de 14 m del límite para el barrido actual, sin cruces ni retornos dentro del ancho de la vía. Ajustar simultáneamente el inicio y final.

El horneado usa intervalos de 0,4 m. Para el suelo se proyectan las celdas próximas sobre segmentos de un metro. UV.x es la distancia firmada y UV.y el coseno de la fase de pintura. Elegir un número entero de períodos en el circuito evita un salto de marcas al cerrar. El material usa huellas de rodadura, contraste de reparaciones, grietas moduladas por manchas, desgaste de línea y transición de tierra.

La calzada mide 6,8 m. El pavimento forma parte del ArrayMesh del suelo. Esto evita una segunda lámina coplanar y permite que el asfalto siga las pendientes. Cambiar CARRIL requiere revisar también las distancias en el shader, la cuneta y las exclusiones del bosque. Los límites son aproximados a causa de la interpolación y el desgaste.

carril(s,sentido) usa la normal horizontal derecha de la tangente y 1,7 m de desplazamiento. La altura procede de la misma triangulación. F7 dibuja eje y centros de carril. La vista de exclusión del laboratorio señala una franja de 7 m desde el eje como ayuda visual. Los umbrales efectivos de generación son 8,2 m para árboles, 5,25 m para arbustos y 4,19 m para detalles.
