# Godot MCP · configuración local

## Revalidación de Sprint 01

La sesión de Codex descubrió las herramientas godot y comprobó get_version contra el motor 4.8. El editor de la raíz estaba desconectado. El cliente stdio enumeró 75 herramientas en 0.19.0+g040d0a537. En la prueba aislada el servidor conectó con el editor, comprobó la ruta, creó y guardó una escena, añadió y modificó nodos, inspeccionó el árbol, ejecutó el proyecto, leyó los errores y capturó el cubo. Se inspeccionó el PNG y se cerró solo la prueba. Cero errores de depuración. Se corrigió la carrera entre conexión y fin del escaneo. La copia usa el diagnóstico aunque cambie la entrada principal. Se conservaron los tres servidores y sus configuraciones.

## Elección del 19-12-2026

|Candidato|Cobertura y requisitos|Riesgo y decisión|
|---|---|---|
|[zeegzoog/godot-mcp](https://github.com/zeegzoog/godot-mcp) · [v0.19.0](https://github.com/zeegzoog/godot-mcp/releases/tag/v0.19.0), 16 de diciembre, MIT|Binario nativo Windows x64, stdio, GODOT_PATH, edición de escenas, recursos, inspección y depuración. Puente con token y WebSocket de loopback. La documentación incluye pruebas hasta 4.8, inicialmente preliminar.|Elegido por edición persistente y captura en ejecución, sin runtime npm adicional. Se comprobó 4.8 estable local. Mantener pareados ejecutable y plugin. [Seguimiento 0.19.1](https://github.com/zeegzoog/godot-mcp/issues/246) abierto al consultar la API.|
|[letsagents/godot-mcp](https://github.com/letsagents/godot-mcp) · [v1.1.0](https://github.com/letsagents/godot-mcp/releases/tag/v1.1.0), 12 de diciembre, MIT|Node ≥20, npm, integración stdio con Codex y complemento de depuración. [Pruebas documentadas en 4.8](https://github.com/letsagents/godot-mcp/blob/main/docs/compatibility.md). Node local compatible. Scripts de empaquetado Windows.|Muy adecuado para observar la partida y cambiar propiedades en ejecución. Menor cobertura documentada para construir y guardar escenas. [Consulta de incidencias](https://github.com/letsagents/godot-mcp/issues) sin resultados abiertos visibles. No instalado.|
|[Coding-Solo/godot-mcp](https://github.com/Coding-Solo/godot-mcp) · MIT|Node ≥18, npm, GODOT_PATH y servidor stdio. Arranque, nodos y registros sin exigir el mismo puente de editor. Instalación CLI documentada, viable en Windows en principio.|Sin release estable devuelta por el endpoint de GitHub ni verificación local de 4.8. [Incidencia 142](https://github.com/Coding-Solo/godot-mcp/issues/142) recoge problemas de limpieza de procesos. Menor cobertura de captura y estado vivo. No instalado.|

La actividad, incidencias y documentación orientaron la selección. Solo el primero se probó en esta máquina. No se ejecutaron instaladores remotos ni scripts de terceros de la biblioteca.

## Instalación reproducible

1. Usar Godot 4.8 x64 y la carpeta del repositorio como directorio de trabajo. El complemento ya está versionado en `addons/godot_mcp` y habilitado en project.godot. Procede de godot-mcp-addon.zip de la misma release. Se cotejó SHA-256 de ambos ZIP contra los metadatos de GitHub y se conservaron el código del plugin y la licencia. La comprobación de integridad no equivale a una auditoría de seguridad.
2. En otra instalación ejecutar `.\tools\Instalar-MCP.ps1 -Registrar`. Sin -Registrar solo recupera o verifica el binario. El instalador compara el ejecutable contra el ZIP fijado. Requiere red solo si falta el ZIP. No instala Node ni Python. Python 3.11 y la biblioteca estándar sirven para las pruebas.
3. Se usa [codex mcp add](https://developers.openai.com/codex/mcp/) con transporte stdio. Antes de modificar config.toml, copiarlo con sello de tiempo y contrastar hash. El script rehúsa sobrescribir godot y compara las entradas previas. El alta original usó el siguiente equivalente en PowerShell.

```powershell
. .\tools\Comun.ps1
$exe = Join-Path $Local 'mcp-0.19.0\godot-mcp-x86_64-pc-windows-msvc.zip.files\godot-mcp.exe'
codex.cmd mcp add godot --env "GODOT_PATH=$(Buscar-Godot)" -- $exe --feedback off
codex.cmd mcp get godot
```

|Archivo oficial v0.19.0|SHA-256|
|---|---|
|godot-mcp-x86_64-pc-windows-msvc.zip|bf3c68a5cb624927d88e5761f58d025644bf37739a99d8017258164d98572774|
|godot-mcp-addon.zip|db9445760b2ef7acfbb1a1c4602ce374e891b0155c1e044e51f4fb6ebc039ba0|

El registro es de usuario. El binario permanece en .local, excluido de Git. No se modificó PATH. El respaldo original es `%USERPROFILE%\.codex\config.toml.unscripted-20261219-174057.bak`. Roblox_Studio y patch conservaron sus definiciones. No compartir este archivo ni los tokens.

## Estado comprobado

- **Instalado y registrado** con Codex CLI 0.179.0. El servidor se llama godot y está habilitado. No es un servicio residente.
- **Iniciado** mediante cliente stdio directo, initialize, notifications/initialized y tools/list. Versión 0.19.0+g040d0a537, 75 herramientas anunciadas. get_version devolvió 4.8.stable.official.6b1d9928d antes de abrir el editor.
- **Conectado** al editor 4.8 estable, protocolo 2, complemento 0.19.0, en una copia temporal del proyecto con espacios en la ruta. El editor del proyecto real también activó y detuvo el plugin en 127.0.0.1 puerto 15658, calculado desde su ruta. El plugin puede escuchar además en el puerto local heredado 9333 si está libre. Requiere token. El servidor usa stdio, sin HTTP público. Son herramientas con capacidad de ejecutar código, no una barrera de aislamiento. Usar solo proyectos de confianza. La opción --feedback off deshabilita el canal de comentarios.
- **Probado** con las llamadas prefijadas por godot_ para get_version, launch_editor, get_project_info, create_scene, get_open_scenes, create_resource, set_resource_properties, add_node, set_node_properties, save_scene, get_node_properties, get_scene_tree, run_project, game_tree, run_output, game_screenshot, stop_project y close_editor. El cubo MCP_TEST quedó en (0.35, 0.1, 0), escala (2, 1.5, 1), material turquesa. Se verificaron escena guardada y árbol en ejecución. La captura se revisó visualmente. Cero errores y avisos de depuración. La parada forzada por stop_project informó código 1, distinto de la salida normal 0 por Escape. Se cerró la copia de editor y se eliminó su directorio temporal. Los archivos del usuario quedaron fuera de la prueba.
- **Pendiente** la exportación, el resto de las 75 funciones y la compatibilidad de versiones posteriores.

## Diagnóstico y recuperación

```powershell
.\tools\Diagnostico.ps1 -ProbarMCP
. .\tools\Comun.ps1
$env:GODOT_PATH = Buscar-Godot
python .\tools\probar_mcp.py
```

Si el editor está cerrado, el resultado CLI con puente offline es normal. Abrir el editor desde la raíz, revisar el plugin y repetir el diagnóstico. Comprobar la carpeta y GODOT_PATH, la coincidencia de versión y posibles procesos propios en el puerto. No apagar otro editor. Usar GODOT_MCP_NO_BRIDGE=1 solo para una importación automatizada sin puente. Para cambiar de versión, conservar respaldo y binario previo, revisar release, licencia y plugin antes de sustituir la pareja y repetir las pruebas en copia. Si falla el registro, comparar solo la sección godot con el respaldo y preservar cambios posteriores. La escena, pruebas, capturas y benchmark pueden funcionar sin servidor.

Si la paleta MCP de la sesión sigue sin mostrar godot, cerrar esa sesión después de guardar y ejecutar desde la raíz `codex.cmd resume --last`. Una sesión nueva desde esa carpeta también lee el registro. Ningún reinicio es necesario para ejecutar UNSCRIPTED.
