# Presentación, laboratorio y capturas

El mundo se dibuja en un SubViewport 3D. Un TextureRect con nearest centra el resultado, conserva su proporción y mezcla una cuantización parcial de 36 niveles por canal. La interfaz vive en CanvasLayer a resolución de salida. Una futura capa de efectos puede intercalarse antes de la interfaz. No hay dithering temporal.

|Preset|Interna|Uso|
|---|---|---|
|0|480×270|Escala 4× en 1080p, pierde flor y detalle de ventanas|
|1|640×360|Escala 3×, silueta clara y menor detalle de rama|
|2|960×540|Principal, escala 2×, conserva marcas y grupos de hojas|
|3|1920×1080|Inspección nativa, más detalle fino y menor escalonado visible|
|4|720×720|Comparación sin estirar, bandas en pantalla panorámica|

F4 y F9 alternan esos modos con la última vista pixelada. F5 guarda el viewport de ventana, salvo en vista cuadrada, donde lee directamente los 720² internos sin HUD ni la cuantización de la pasada final. Para comparar el compuesto final usar Galeria.ps1. F2 oculta la interfaz y las guías técnicas.

La calidad 0 reduce vegetación secundaria, sombra de arbustos y estelas. La 1 corresponde al objetivo. La 2 añade densidad, sombras de detalle y oclusión ambiental en Forward+. El límite de sombra direccional es 212/240/300 m desde la cámara elevada. Se usa el mismo atlas del proyecto. F6 recorre mañana, mediodía, tarde, nublado y noche. Cambian orientación, color del sol, energía, luz ambiental y opacidad de sombras. El reloj del mundo controla el ciclo solar. Haz clic en él y selecciona «22:00 Noche» para cambiar la hora directamente. F6 y el selector de F8 sólo sirven para comparar iluminaciones. Los faros automáticos responden a la iluminación elegida y los proyectores siguen el encuadre al alejar la cámara.

## Comparaciones

```powershell
.\tools\Iniciar-Unscripted.ps1 -Escena scenes/laboratories/EnvironmentLab.tscn
.\tools\Ensayo.ps1 ensayoLocal -Preset 4 -Angulo 55 -Hora 2
.\tools\Capturar-Escena.ps1 -Escena scenes/main/rural.tscn -Grupo sprint_01/iterations -Nombre cruce -Ancho 1920 -Alto 1080 -Instante 3 -SinUI
.\tools\Galeria.ps1 comparisons
.\tools\Galeria.ps1 final
.\tools\Demostracion.ps1
```

EnvironmentLab también se abre con F8. Seleccionar una vista técnica para inspeccionarla en vivo. Ajustar campos y pulsar **Aplicar** para reiniciar desde el mismo instante. **Guardar** añade un ensayo a user://comparaciones.cfg. **Cargar** recupera el seleccionado. Se guarda el foco al abrir el panel, además de los campos de presentación, densidad y circulación. **Restaurar** recupera la semilla y cámara iniciales. En una ventana pequeña desplazar el panel hacia abajo.

Las galerías regeneran sus archivos numerados en captures/sprint_01. Las hojas de contacto y la codificación necesitan el entorno Python de [análisis](REFERENCE_ANALYSIS.md). La demostración reserva temporalmente hasta 1,87 GB para RGBA. Cada paso de 1/30 s produce una lectura real de pantalla. El codificador amplía 960×540 por nearest a 1080p o mantiene el cuadro 720². No se captura audio. Se decodifican los archivos completos y se comprueba que no falten cuadros.
