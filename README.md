# UNSCRIPTED

Simulador de sociedades autónomas para Windows. **Fase 0** entrega una escena 3D interactiva de diagnóstico y un flujo de pruebas local. El mundo rural, los habitantes y la persistencia de partidas siguen en diseño.

## Inicio

Usar Windows PowerShell 5.1 y Godot 4.8 estable x64. Se recomienda definir GODOT_PATH con la ruta al ejecutable. También se consulta la variable de usuario, Get-Command, GodotBin y WinGet. No se necesitan npm, Python, Codex ni conexión de red para jugar la escena. Python 3.11 se utiliza para las pruebas MCP. La primera importación puede crear cachés del editor en el perfil de Windows.

```powershell
Set-Location "$HOME\Documents\UNSCRIPTED"
.\tools\Validar-Proyecto.ps1
.\tools\Iniciar-Unscripted.ps1
```

También se puede importar project.godot desde el gestor de Godot. La escena principal temporal es `res://scenes/diagnostics/diagnostico.tscn`. Los scripts admiten invocación por ruta absoluta desde otra carpeta.

|Control de la ventana del juego|Acción|
|---|---|
|WASD, Q/E, rueda|Desplazar, girar y acercar o alejar|
|Espacio|Pausar o reanudar la esfera|
|F1, F2|Alternar el panel o toda la interfaz|
|F5|Capturar PNG en captures/diagnostics|
|Escape|Cerrar la prueba|

En el editor F5 pertenece al editor. Para probarlo usar la ventana independiente del juego con foco.

## Herramientas

```powershell
.\tools\Abrir-Editor.ps1
.\tools\Diagnostico.ps1 -ProbarMCP
.\tools\Validar-Proyecto.ps1 -Grafica
.\tools\Capturar-Escena.ps1 -Nombre nativa -Ancho 1920 -Alto 1080 -Fase 0.65
.\tools\Capturar-Escena.ps1 -Nombre orbita -Ancho 960 -Alto 540 -Giro -28 -Angulo 46 -Zoom 25 -Posicion 0,0.5,0 -Luz 1.2 -Fase 1.9 -SinUI
.\tools\Benchmark.ps1 -Render forward_plus -Calentamiento 120 -Muestras 600
```

Las pruebas con ventana requieren escritorio gráfico. Validar-Proyecto sin -Grafica usa headless. Abrir-Editor e Iniciar-Unscripted aceptan -Fotogramas 100 para una prueba acotada. Los registros locales se escriben en .local. Para recuperar el MCP opcional en otro equipo seguir [MCP_SETUP](docs/MCP_SETUP.md). El servidor y los clones técnicos no se incluyen en la ejecución del juego.

## Guías

- [Estado](docs/PROGRESS.md), [hoja de ruta](docs/ROADMAP.md), [diseño](docs/GAME_DESIGN.md) y [dirección artística](docs/ART_DIRECTION.md).
- [Arquitectura](docs/ARCHITECTURE.md), [decisiones](docs/DECISIONS.md), [VFX](docs/VFX_DESIGN.md) y [shaders](docs/SHADER_LIBRARY.md).
- [Pruebas](docs/TESTING.md), [rendimiento](docs/PERFORMANCE.md), [dependencias](docs/DEPENDENCIES.md) y [licencias](docs/LICENSES.md).
