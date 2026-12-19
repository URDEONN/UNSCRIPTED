# Referencia ambiental · 01-B

Fuente privada aportada, FireOwlGames, *Where are they all going?*. Solo se procesa el MP4 local. SHA-256 0aaaf67e373087553fb164412aeaa96917b6930d9fde72f1fe871dc820d8a989. Lectura completa de 330 imágenes de 720 × 720 a 30 fps, 11 s visuales. Sin pista de audio en el análisis.

```powershell
python -m venv .local/analisis
.local/analisis/Scripts/python.exe -m pip install -r tools/reference_analysis/requirements.txt
.local/analisis/Scripts/python.exe tools/reference_analysis/analizar.py
```

Salidas privadas en references/analysis con .gdignore en el padre. PNG de 0 a 10 s y 329, contacto 4 × 3, mediana de 55 imágenes espaciadas seis cuadros, medidas y trayectorias. Verificar con `git check-ignore -v references/environment/reference_01.mp4 references/analysis/mediana.png` y `git ls-files references`.

## Observación y medidas

Se inspeccionaron inicio, hoja y mediana. Encuadre fijo. Un claro hacia el interior de la curva separa el sotobosque de los troncos. Las ramas oscuras siguen visibles entre hojas verde oliva con luces pajizas en grupos, especialmente abajo. Puntos aislados también en la pradera. No se puede separar con certeza flores y hojas. Bordes escalonados en bloques aparentes de unos 2–3 px. Tierra en manchas diagonales, asfalto gris cálido, parches, costuras y discontinuas apagadas.

|Medida en mediana temporal|Resultado|
|---|---|
|Luma OpenCV de 0 a 255, media y desviación|74,54 y 25,04. Percentiles 10, 50 y 90 de 46, 71 y 109|
|Saturación HSV media y sombra aproximada Y < 55|38,65 % y 21,13 %|
|Bordes Canny 55/110 y desviación del laplaciano|19,79 % y 22,25|
|Calzada estimada por polígono manual|9,41 %. Aproximadamente 40–46 px por carril cerca de arriba y 20–23 en la salida horizontal|
|Textura densa fuera de calzada y claros de poca textura con Y > 95|54,69 % y 5,93 % del cuadro. Umbral 7 sobre media local del residuo absoluto. No equivale a cobertura botánica|
|Puntos muy claros poco saturados fuera de calzada|0,046 % bajo umbral estricto. La mediana borra detalle móvil|
|Cambio medio absoluto BGR entre vecinos, mediana de intervalos|2,19 niveles. Incluye compresión, movimiento de copas y tráfico|

K-means de doce grupos. Dominan #373c23, #414728, #4b512f y #565e38 (56,1 % en conjunto). Profundos #1f2411 y #2c311d. Pradera #647141, #788252 y #8d9567. Neutros y tierra #42413c, #54534e y #67664c. Las etiquetas de materiales son interpretaciones.

## Tráfico e hipótesis

La diferencia contra fondo con umbral 36, cierre 7 × 7 y asociación por centroide produce segmentos, también falsos positivos en las oclusiones. Se examinaron cajas y desplazamientos de ocho intervalos. Entre cuadros 11–38 un vehículo va a la derecha a unos 232 px/s (caja mediana 62 × 32,5), otro hacia arriba entre 11–54 a 189 px/s (43 × 50). En 98–131 aparece una caja larga de 124,5 × 30 hacia la izquierda a 153 px/s. Hay segmentos de 137 a 266 px/s y residuos casi fijos que se descartan como tráfico. No se infiere un conteo único.

Con 6,8 m de asfalto y escala horizontal de 12–14 px/m se probarán 52–58 m de alto ortográfico y velocidades de 12–18 m/s. El acortamiento entre ejes sugiere una proyección inclinada, quizá más baja de lo que indican los techos. Curvatura, oclusión, pendiente y proporciones desconocidas impiden deducir un ángulo exacto. Comparar 45–70°. Ni el motor, ni la resolución interna, ni los métodos de animación se pueden identificar con estas medidas. El escenario usará otra trayectoria y geometría propia.
