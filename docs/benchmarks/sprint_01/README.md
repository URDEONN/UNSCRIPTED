# Sprint 01 · banco de pruebas rural

19-12-2026. ASUS TUF Gaming A15, Ryzen 5 7535HS, 16 GB, RTX 3050 Laptop 4 GB, Windows 11. Godot 4.8 estable, escritorio independiente, Forward+ Vulkan, salida 1920 × 1080 sin bordes y VSync 0. Escena scenes/main/rural.tscn, 37127, origen, giro 0°, inclinación 50°, alto 54 m, mediodía. 28 vehículos por sentido salvo estrés con 56 por sentido, bosque ×1,5, pasto y flores ×1,6. Reloj de simulación a 1/60 por cuadro solo en medición, sin límite de FPS de render. La flota vuelve al estado inicial antes del calentamiento.

```powershell
.\tools\Perfil-Rural.ps1 matriz -Repeticiones 3
python tools/reference_analysis/rendimiento.py
.\tools\Resistencia.ps1
```

Cada pasada arranca un proceso. Tres pasadas de 120 cuadros de calentamiento y 600 intervalos medidos por escenario. El orden invierte la lista en la segunda vuelta y la conserva invertida en la tercera. Cada columna resume la **mediana entre las tres mediciones**, salvo el peor mínimo, que es el mínimo absoluto en los 1.800 intervalos. Unidades de los tres últimos tiempos en ms.

|Calidad|Interna|FPS medios|Mínimo típico|Peor mínimo|1 % bajo|Media|p95|p99|
|---|---|---:|---:|---:|---:|---:|---:|---:|
|Baja|960×540|367,86|200,00|169,64|214,26|2,72|4,00|4,52|
|Media|960×540|389,13|245,40|199,20|263,34|2,57|3,05|3,50|
|Alta|960×540|295,53|198,33|77,47|220,93|3,38|3,49|4,20|
|Media|640×360|414,70|196,35|177,81|234,25|2,41|3,36|3,84|
|Media|1920×1080|246,51|150,47|149,95|187,33|4,06|4,19|4,46|
|Estrés alta|960×540|229,67|115,23|75,43|144,71|4,35|4,66|5,29|

|Calidad e interna|FPS medios por pasada|Estática MiB|Vídeo MiB|Llamadas|Instancias vegetales y detalles|
|---|---|---:|---:|---:|---:|
|Baja 540|358,6 / 396,2 / 367,9|145,30|95,29|462|70.163|
|Media 540|395,2 / 389,1 / 379,0|153,88|97,95|534|113.815|
|Alta 540|299,6 / 293,7 / 295,5|168,02|110,22|661|162.424|
|Media 360|425,6 / 258,8 / 414,7|154,23|87,96|534|113.815|
|Media nativa|252,6 / 237,0 / 246,5|154,23|145,23|534|113.815|
|Estrés alta|233,0 / 134,2 / 229,7|192,85|121,75|725|257.089|

Tiempo real entre señales frame_post_draw en microsegundos. FPS medios = 1.000 / media de ms. Mínimo = 1.000 / máximo. 1 % bajo = 1.000 / media de los seis intervalos más largos por serie. Percentiles por rango superior. Se recalcularon sobre las series locales indicadas en captures/sprint_01/benchmarks/matriz.txt. Los valores de memoria son los contadores del motor al final, sin incluir toda la memoria residente ni la VRAM del sistema. Llamadas por cuadro final, instancias totales generadas.

Ninguno de los 10.800 intervalos superó 16,67 ms. La baja redujo instancias y llamadas sin acelerar la mediana. La variabilidad de 360p y estrés desaconseja extrapolar. Son pruebas cortas, con cámara fija y sin regeneración, realizadas en escritorio compartido sin control térmico. Los FPS expresan producción, por encima del refresco del monitor. El perfil de movimiento y los costes de generación bloqueante siguen abiertos.

## Continuidad

Una primera prueba permitió la pausa desde el teclado. El recorrido mínimo se estancó entre muestras y se descartó la corrida. En la repetición se aisló la entrada, se limitó a 60 FPS y se verificaron avances cada 30 s en 300,01 s. En continua.csv hay 11 observaciones tras 3 s iniciales. Se mantuvieron 5.029 nodos, 102.973.072 bytes de vídeo y 160.978.124 a 161.014.352 bytes estáticos (+36.228). El mínimo de separación fue 15,191 m. El menor recorrido acumulado desde el arranque fue 3.573,656 m. La lectura inicial fue 56 FPS y las otras diez 60. Hubo otras pruebas gráficas durante esta corrida, que sirve para continuidad y no sustituye los percentiles. Sin bloqueo ni error registrado.
