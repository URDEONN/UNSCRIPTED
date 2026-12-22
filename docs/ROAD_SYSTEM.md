# Carretera y carriles

La fuente de navegación es Comarca.via, una Curve3D cerrada por repetición de posición y tangente. Longitud horizontal medida de 1.062,254 m. Los pares de _punto(x,z,dx,dz) definen posición y tangente Bézier. Si se cambia la ruta, mantener sus muestras a más de 14 m del límite para el barrido actual, sin cruces ni retornos dentro del ancho de la vía. Ajustar simultáneamente el inicio y final.

El horneado usa intervalos de 0,4 m. Para el suelo se proyectan las celdas próximas sobre segmentos de un metro. UV.x es la distancia firmada y UV.y el coseno de la fase de pintura. Elegir un número entero de períodos en el circuito evita un salto de marcas al cerrar. El material usa huellas de rodadura, contraste de reparaciones, grietas moduladas por manchas, desgaste de línea y transición de tierra.

La calzada del circuito rural original mide 6,8 m. El pavimento forma parte del ArrayMesh del suelo. Esto evita una segunda lámina coplanar y permite que el asfalto siga las pendientes. Cambiar CARRIL requiere revisar también las distancias en el shader, la cuneta y las exclusiones del bosque. Los límites son aproximados a causa de la interpolación y el desgaste.

carril(s,sentido) usa la normal horizontal derecha de la tangente y 1,7 m de desplazamiento. La altura procede de la misma triangulación. F7 dibuja eje y centros de carril. La vista de exclusión del laboratorio señala una franja de 7 m desde el eje como ayuda visual. Los umbrales efectivos de generación son 8,2 m para árboles, 5,25 m para arbustos y 4,19 m para detalles.

## Vías del jugador en 02B.1

`Ciudad.perfil_vial` fija las dimensiones y sentidos respecto al orden de trazado. Las medidas y velocidades son parámetros de juego.

|Superficie|Perfil|Calzada m|Total m|Margen por lado|Referencia km/h|
|---|---|---:|---:|---|---:|
|Calle|Doble o dos pistas de sentido único|6,8|9,8|1,5 m vereda|30|
|Calle|Una pista de sentido único|3,4|4,9|0,75 m vereda|30|
|Carretera|Doble o dos pistas de sentido único|7,4|11,4|2 m berma|64|
|Tierra|Doble o dos pistas de sentido único|6,8|6,8|Natural|22|
|Tierra|Una pista de sentido único|3,4|3,4|Natural|22|

La carretera del esquema 1 se lee con el perfil clásico de 6,8 m. La conversión conserva el identificador y la curva. Se comprueban ocupación, parcelas, edificios y retorno de viajes antes de aplicar la operación.

Red crea una clave, curva y conectores por carril. Calcula alcance de ida y vuelta según sentido rural y tipo de vehículo. Dijkstra minimiza tiempo y conserva alternativas por pista. Una vía sin retorno puede construirse y aparece en el diagnóstico hasta que tenga conexiones útiles. Los vehículos eligen pista al entrar. Las bermas quedan fuera del grafo. Las marcas se interrumpen en los cruces y la tierra se recorta en el encuentro con el asfalto.
