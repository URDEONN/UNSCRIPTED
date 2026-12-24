# UNSCRIPTED

Simulador de sociedades autónomas para Windows. **Sprint 02B.3** permite trazar vías de uno o dos sentidos, observar el tráfico y guardar barrios en una comarca de 512 × 512 m. Pulsa **B** para editar y **Esc** para gestionar partidas. [Informe urbano](docs/SPRINT_02A_REPORT.md) y [registro rural](docs/SPRINT_01_REPORT.md).

## Interfaz 02B.3

Usa **Construir** y **Menú** en la esquina inferior derecha o pulsa **B** y **Esc**. En Vías, elige un material y pulsa la muestra de curva o recta para cambiar la geometría. Debajo puedes elegir el sentido y los carriles. Información despliega las estadísticas. El selector de hora del reloj modifica la hora solar aunque el juego esté pausado.

**F8** abre el Laboratorio de entorno. Desde el menú mantiene la pausa y regresa al menú. La vista temporal permite probar luz y cámara sin adelantar el reloj. Aplicar una semilla, cantidad o velocidad distintas usa una copia temporal. Cerrar descarta la comparación. Para conservar ajustes, elige Ensayos → Guardar ensayo nuevo. Los ensayos se guardan aparte de los mundos. El autoguardado queda suspendido mientras el laboratorio está abierto.

En **Esc → Opciones** se ajustan pantalla, escala, vidrio, contraste, movimiento y teclas de cámara e inversión. Las preferencias del equipo se guardan en `user://interfaz.cfg`.

## Inicio

Usar Windows PowerShell 5.1 y Godot 4.8 estable x64. Se recomienda definir GODOT_PATH con la ruta al ejecutable. También se consulta la variable de usuario, Get-Command, GodotBin y WinGet. No se necesitan npm, Python, Codex ni conexión de red para jugar la escena. Python 3.11 se utiliza para las pruebas MCP. La primera importación puede crear cachés del editor en el perfil de Windows.

```powershell
Set-Location "$HOME\Documents\UNSCRIPTED"
.\tools\Validar-Proyecto.ps1
.\tools\Iniciar-Unscripted.ps1
```

También se puede importar project.godot desde el gestor de Godot. La entrada es `res://scenes/main/rural.tscn`. El lanzador abre en pantalla completa y respeta las preferencias de pantalla guardadas. En Esc → Opciones puedes probar un modo de ventana durante 12 segundos. El diagnóstico conserva su ventana de 1280 × 720.

|Control de la ventana del juego|Acción|
|---|---|
|WASD, Mayús, botón central|Desplazar, acelerar, arrastrar|
|Q/E, rueda, R|Girar, cambiar de nivel de zoom, restaurar cámara|
|Tab, Espacio|Recorrer vehículos para seguirlos, pausar o reanudar tráfico y viento|
|F1, F2|Mostrar el monitor de rendimiento o alternar toda la interfaz. El encabezado pliega el monitor|
|F3, F4|Siguiente semilla, alternar resolución nativa|
|F5, F6|Capturar en captures/sprint_01/final, cambiar luz|
|F7, F8, F9|Ver carriles y tráfico (Tab para el detalle), abrir o cerrar EnvironmentLab, alternar vista cuadrada|
|Escape|Cancelar herramienta, cerrar laboratorio o abrir y cerrar la pausa|
|Ctrl + S, Ctrl + Mayús + S, Ctrl + O|Guardar rápido, guardar como mundo independiente, abrir partidas|

## Partidas

En pausa, usa las flechas para moverte e Intro para activar el botón resaltado. El menú muestra el mundo, el día y los atajos de guardado. Al confirmar la eliminación o el descarte de cambios, el foco inicial está en **Cancelar**. En ventanas estrechas la barra de construcción conserva el nombre de la herramienta activa y muestra los demás nombres al pasar el cursor.

El reloj superior muestra el día y la hora virtual. **Espacio** o **Pausa** detiene el mundo. Selecciona **×1**, **×2**, **×3** o **×5** para reanudar a esa velocidad. Un día dura 24 minutos de simulación. «Límite» indica que el equipo ha reducido el ritmo para procesar como máximo seis pasos por cuadro. El botón de faros alterna automático, apagado y encendido. Pulsa la hora y elige **22:00 Noche** para ir directamente a la noche, incluso en pausa. El menú también ofrece amanecer, mañana, mediodía, tarde y atardecer. Sólo cambia la hora solar dentro del día actual. Los viajes y las obras conservan su progreso. El mundo guarda la fase elegida. Para una prueba visual temporal usa **F6** o **F8 → Iluminación → Noche**. La opción **Volver al ciclo solar** o cerrar F8 recupera la iluminación del reloj.

Al iniciar se abre la comarca rural histórica 37127. **Nuevo mundo** y **F3** usan el generador 2 con curvas determinadas por la semilla. La vista previa de Nuevo mundo utiliza el mismo trazado que se va a crear. **Esc → Continuar última partida** busca la copia válida más reciente por fecha de escritura. **Nuevo mundo** admite un nombre, una semilla de 1 a 99999999 o aleatoria y una vista previa. Cada mundo recibe un identificador propio. Si hay cambios pendientes puedes guardar, descartarlos o cancelar. El guardado rápido asigna un nombre inicial si hace falta. Para poner un nombre personalizado usa **Guardar como**. Cada mundo tiene dos copias manuales (actual y respaldo) y hasta tres automáticas. **Opciones** permite desactivar el autoguardado o fijar 5, 10, 15 o 30 minutos. El valor inicial es 10.

El selector agrupa por identificador de mundo y ordena por instante descendente. Abre las versiones para ver manuales, respaldos y automáticas, renombrar o retirar una copia. Comprueba el alcance de la confirmación si retiras el mundo completo. Windows convierte la fecha a hora local histórica. El signo ≈ indica una aproximación con el desfase actual. Puedes abrir partidas 02B, 02B.1 y 02B.2 y usar **Guardar como** para conservar por separado el original. El esquema 3 guarda la versión de la carretera rural, los árboles talados, la hora del mundo, el ritmo de simulación y el modo de los faros. Los mapas antiguos mantienen su trazado original. Ante un archivo dañado, elige **Respaldo** o **Auto** y guarda como otra partida. Los archivos están en `user://saves/`. Consulta la ruta de Windows con `.\tools\Sprint-02B2.ps1 Ruta`. Una carga reinicia el historial de edición. Los ensayos de F8 siguen separados.

En la ventana del editor F5, F6 y F8 pueden controlar la ejecución de escenas. Probar las teclas en la ventana independiente con foco. En diagnóstico se conservan WASD, Q/E, rueda, espacio para la esfera, F1, F2, F5 en captures/diagnostics y Escape para cerrar.

## Construcción durante la partida

|Tecla o acción|Resultado|
|---|---|
|B, 1–6|Abrir o cerrar. Selección, vías, parcelas, viviendas, comercio, servicios|
|Clic izquierdo, derecho o Esc|Confirmar o inspeccionar, cancelar el paso actual o salir de herramienta|
|R, Mayús + R|Rotar 45° o 5° al colocar solar o edificio. R restaura la cámara fuera de esos modos|
|G, M, Mayús durante trazado|Alternar ajuste magnético, cuadrícula métrica y orientación por múltiplos de 15°|
|Supr, Ctrl + Z, Ctrl + Y|Demoler selección, deshacer y rehacer las últimas 30 operaciones|
|Espacio|Pausar simulación y obras manteniendo la edición. «Terminar obra» permite completarla en pausa|
|F10, F11, F12, V en UrbanLab|Alternar escala cercana y aérea, forzar etapa y pausar, reiniciar laboratorio, mostrar tramos, frentes y huellas|

Con **B → 2** elige Calle, Carretera o Tierra y alterna recta y curva. Pulsa **Doble sentido** para pasar a sentido único. El botón de carriles permite elegir uno o dos en Calle y Tierra. Las carreteras usan dos. **I** invierte las flechas antes de confirmar. Puedes reasignar la acción `invertir_via` en el mapa de entradas del proyecto.

En **B → Tala**, elige **Individual** o un radio de 6, 14 o 24 m. Haz clic para fijar la selección resaltada y pulsa **Confirmar tala** o **Esc** para cancelar. Puedes deshacer y rehacer el corte. Los árboles talados siguen ausentes después de demoler una obra.

Con **B → 1** selecciona una vía, pulsa **Convertir** o **Invertir sentido**, comprueba el perfil y pulsa **Aplicar**. Si está ocupada, cierra al tráfico y espera a que se despeje. **Reabrir** vuelve a admitir viajes. F7 separa errores de red, accesibilidad, esperas, permisos y ciclos de bloqueo. Tab muestra el vehículo seguido, su líder o impedimento y el cruce solicitado. **Ctrl + F7** exporta las dependencias y los últimos intentos de recuperación a un JSON local en `user://`.

Con 2 elige Calle y pulsa sobre el eje de la carretera rural. Marca el extremo. La curva pide inicio, control y final. El último punto permite continuar el trazado. Con 1 selecciona la calle nueva y utiliza **Parcelar vía** para dejar solares libres o **Poblar vía** para crear solares con vivienda. Para construir directamente pulsa 4 y acerca el cursor al borde de la calle. La línea hacia la vía indica la entrada. En modo libre orienta esa entrada hacia la calzada. El contorno rojo indica que debes corregir el emplazamiento.

También puedes usar **3** para parcelar. **Prolongar vía** toma el extremo más cercano al clic. **Inspeccionar** alterna F7. **Cerrar al tráfico** impide asignar nuevos viajes que pasen por la vía. Se revisan los itinerarios afectados y se permite salir a los ocupantes si existe recorrido. Para retirarla espera a que indique despejada y pulsa **Demoler selección**. La selección se conserva si hay ocupación. Los enlaces rectos de 6 a 9 m requieren dos ejes existentes.

F3 y el cambio de semilla en EnvironmentLab quedan bloqueados tras la primera operación para proteger el historial. F6 alterna mañana, mediodía, tarde, nublado y noche. F9 cambia el mundo a 720 × 720 dentro de la ventana. F2 oculta también las guías.

```powershell
.\tools\Sprint-02B2.ps1 Barrio
.\tools\Sprint-02B2.ps1 Validar
.\tools\Sprint-02B2.ps1 Perfil
.\tools\Sprint-02B2.ps1 Mutaciones
.\tools\Sprint-02B2.ps1 Interfaz
.\tools\Sprint-02B2.ps1 Recuperacion -Segundos 120
.\tools\Urbano.ps1 Editor
.\tools\Urbano.ps1 Barrio
.\tools\Urbano.ps1 Laboratorio
.\tools\Urbano.ps1 Escala
.\tools\Urbano.ps1 Validar
```

[Guía técnica de construcción](docs/URBANISMO.md) · [Pruebas, rendimiento y grabaciones](docs/TESTING.md)

## Herramientas

```powershell
.\tools\Abrir-Editor.ps1
.\tools\Iniciar-Unscripted.ps1 -Escena scenes/laboratories/EnvironmentLab.tscn
.\tools\Iniciar-Unscripted.ps1 -Escena scenes/diagnostics/diagnostico.tscn
.\tools\Diagnostico.ps1 -ProbarMCP
.\tools\Validar-Proyecto.ps1 -Grafica
.\tools\Capturar-Escena.ps1 -Nombre nativa -Ancho 1920 -Alto 1080 -Fase 0.65
.\tools\Capturar-Escena.ps1 -Nombre orbita -Ancho 960 -Alto 540 -Giro -28 -Angulo 46 -Zoom 25 -Posicion 0,0.5,0 -Luz 1.2 -Fase 1.9 -SinUI
.\tools\Benchmark.ps1 -Render forward_plus -Calentamiento 120 -Muestras 600
.\tools\Perfil-Rural.ps1 matriz -Repeticiones 3
.\tools\Resistencia.ps1
```

Las pruebas con ventana requieren escritorio gráfico. Validar-Proyecto sin -Grafica usa headless. Abrir-Editor e Iniciar-Unscripted aceptan -Fotogramas 100 para una prueba acotada. Los registros locales se escriben en .local. Para recuperar el MCP opcional en otro equipo seguir [MCP_SETUP](docs/MCP_SETUP.md). El servidor y los clones técnicos no se incluyen en la ejecución del juego.

## Guías

- [Referencia y entorno Python](docs/REFERENCE_ANALYSIS.md), [generación](docs/ENVIRONMENT_GENERATION.md), [vegetación](docs/VEGETATION_SYSTEM.md) y [carretera](docs/ROAD_SYSTEM.md).
- [Tráfico](docs/TRAFFIC_SYSTEM.md), [cámara](docs/CAMERA_SYSTEM.md), [laboratorio y capturas](docs/GRAPHICS_SETTINGS.md).

- [Estado](docs/PROGRESS.md), [hoja de ruta](docs/ROADMAP.md), [diseño](docs/GAME_DESIGN.md) y [dirección artística](docs/ART_DIRECTION.md).
- [Arquitectura](docs/ARCHITECTURE.md), [decisiones](docs/DECISIONS.md), [VFX](docs/VFX_DESIGN.md) y [shaders](docs/SHADER_LIBRARY.md).
- [Pruebas](docs/TESTING.md), [rendimiento](docs/PERFORMANCE.md), [dependencias](docs/DEPENDENCIES.md) y [licencias](docs/LICENSES.md).
