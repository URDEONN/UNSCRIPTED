# UNSCRIPTED · instrucciones de continuidad

Simulación social emergente original, de un jugador y offline para Windows. Fase 0 limitada a infraestructura y diagnóstico. Antes de cambiar de sprint, confirmar el alcance pedido por el usuario. Consultar primero README.md, docs/PROGRESS.md, ROADMAP.md, DECISIONS.md y ARCHITECTURE.md. Ver GAME_DESIGN.md y ART_DIRECTION.md antes de diseñar contenido. Mantener la documentación en español.

## Entorno y límites

- Verificar `git status --short` y conservar cambios del usuario. Sprint 01 autorizado desde master actualizado. Tras verificar origin https://github.com/URDEONN/UNSCRIPTED.git y hacer fetch, desarrollar, probar, crear commits pequeños y hacer push exclusivamente a `sprint/01-rural-environment`. Abrir PR en borrador hacia master al terminar. Sin merge, force, borrado de ramas, reescritura, cambios de identidad ni publicación del juego. Excluir vídeos, derivados privados, cachés, ejecutables MCP, tokens, configuraciones personales, capturas y resultados automáticos.
- Godot 4.8 estable, GDScript tipado, PowerShell 5.1. Detectar el motor con tools/Comun.ps1. No fijar rutas personales. Python para pruebas y generación. Un shader debe tener entrada en SHADER_LIBRARY.md. Introducir C++ solo si un perfil lo justifica.
- Conservar el flujo de Patch (patch.gg). Consultar primero la guía y las herramientas MCP o pch, y buscar en su caja de herramientas y biblioteca antes de crear o buscar recursos para el juego. Priorizar contenido original. Para una futura versión web jugable recomendar publicación en Patch, usar pch dev o pch check y comprobar consola, captura, bucle y salas si corresponde. Patch publica juegos de navegador. Este objetivo es PC local. No publicar sin autorización.
- Para tareas Blender leer primero Cloud Blender de Patch, comunicar coste antes y después, revisar la escena tras cada cambio y detener la sesión propia. La Fase 0 excluye trabajos de pago. No gastar créditos ni usar APIs comerciales.
- `../UNSCRIPTED_Libraries` solo para consulta dirigida. Revisar DEPENDENCIES.md y LICENSES.md antes de cualquier adopción. No modificar repositorios externos ni ejecutar scripts ajenos sin revisión. Las referencias están en references, fuera de importación.
- Consultar MCP_SETUP.md. Mantener Roblox_Studio y patch. Usar godot por stdio desde la raíz. Verificar carpeta activa antes de escribir. No exponer el puente, imprimir tokens, cambiar configuración sin respaldo ni cerrar sesiones ajenas. Usar CLI si el puente no está disponible.

## Diseño y validación

- Una unidad por metro. Identidad lógica estable e independiente de nodos. Composición, recursos de configuración y señales locales. Sin dependencias de la simulación hacia UI, render o VFX. Evitar autoloads para estado local, ECS prematuro, trabajo por cuadro sin necesidad y scripts de relleno.
- Núcleo en core, generación en world, sistemas en simulation. Vistas en rendering, vfx y ui. Escenas de entrada, pruebas y laboratorios separadas en scenes. Conservar los .uid de Godot. La escena técnica debe poder seguir ejecutándose independientemente.
- Ejecutar `.\tools\Diagnostico.ps1` y `.\tools\Validar-Proyecto.ps1`. Para cambios visuales añadir -Grafica, capturar al menos dos vistas reales, inspeccionar y contrastar con referencias disponibles. Nunca usar headless como evidencia gráfica. Consultar TESTING.md y PERFORMANCE.md. Registrar versión, GPU, escena y parámetros al medir. Distinguir observaciones, planes e hipótesis.
- Al terminar, actualizar PROGRESS, decisiones y pruebas, revisar archivos preparados y `git diff --cached --check`. Anotar bloqueos y próximo paso verificable. Al reanudar no repetir instalaciones ni asumir concluido un criterio sin evidencia.
