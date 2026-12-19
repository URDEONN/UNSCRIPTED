# UNSCRIPTED

Simulador de sociedades autónomas para Windows. **Sprint 01** entrega una comarca rural de 512 × 512 metros, con cámara libre, viento y tráfico en ambos sentidos. Los habitantes y la persistencia de partidas siguen en diseño. [Informe y evidencias locales](docs/SPRINT_01_REPORT.md).

## Inicio

Usar Windows PowerShell 5.1 y Godot 4.8 estable x64. Se recomienda definir GODOT_PATH con la ruta al ejecutable. También se consulta la variable de usuario, Get-Command, GodotBin y WinGet. No se necesitan npm, Python, Codex ni conexión de red para jugar la escena. Python 3.11 se utiliza para las pruebas MCP. La primera importación puede crear cachés del editor en el perfil de Windows.

```powershell
Set-Location "$HOME\Documents\UNSCRIPTED"
.\tools\Validar-Proyecto.ps1
.\tools\Iniciar-Unscripted.ps1
```

También se puede importar project.godot desde el gestor de Godot. La entrada es `res://scenes/main/rural.tscn`. El lanzador de PowerShell pide una ventana sin bordes de 1920 × 1080. El diagnóstico conserva su ventana de 1280 × 720.

|Control de la ventana del juego|Acción|
|---|---|
|WASD, Mayús, botón central|Desplazar, acelerar, arrastrar|
|Q/E, rueda, R|Girar, cambiar de nivel de zoom, restaurar cámara|
|Tab, Espacio|Recorrer vehículos para seguirlos, pausar o reanudar tráfico y viento|
|F1, F2|Alternar diagnóstico o toda la interfaz|
|F3, F4|Siguiente semilla, alternar resolución nativa|
|F5, F6|Capturar en captures/sprint_01/final, cambiar luz|
|F7, F8, F9|Ver carriles, abrir o cerrar EnvironmentLab, alternar vista cuadrada|
|Escape|Cerrar laboratorio o abrir y cerrar el menú de pausa|

En la ventana del editor F5, F6 y F8 pueden controlar la ejecución de escenas. Probar las teclas en la ventana independiente con foco. En diagnóstico se conservan WASD, Q/E, rueda, espacio para la esfera, F1, F2, F5 en captures/diagnostics y Escape para cerrar.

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
