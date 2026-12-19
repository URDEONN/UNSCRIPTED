# Sprint 01 · seguimiento

01-B a E. Video analizado en REFERENCE_ANALYSIS.md. Cámara aérea con ajuste de proyección, SubViewport, terreno de 512 m y ruta cerrada de 1062 m en scenes/main/rural.tscn. Primera vista en captures/sprint_01/iterations/base.png. Próximo control de calidad en vivero antes de poblar.

01-A. Rama creada desde origin/master 4f56f85. Diagnóstico independiente, controles y F5 aprobados. MCP 0.19.0 descubierto y verificado en copia aislada tras corregir el inicio durante el escaneo. Exclusiones del MP4 y derivados confirmadas.

## Archivo de Fase 0 al 19-12-2026

**Infraestructura funcional.** El último estado comprobado es el diagnóstico 3D independiente de Windows con Godot 4.8 estable. El proyecto arranca sin red, MCP ni biblioteca externa. La Fase 0 termina aquí. No se ha iniciado el Sprint 01.

## Criterios de cierre

|Bloque|Estado y evidencia|
|---|---|
|Proyecto, entorno, estructura y Git|Comprobados. Windows PowerShell 5.1.26100.10248, motor 4.8.stable.official.6b1d9928d, Python 3.11.9, Node 20.20.0, npm 10.8.2, Codex CLI 0.179.0, Git 2.45.1.windows.1, Git LFS 3.5.1. Git ya existía sin commits ni remoto. Se conservaron master e identidad.|
|Documentación y continuidad|AGENTS.md, README.md y guías en docs. El diseño a largo plazo se mantiene diferenciado del diagnóstico.|
|Biblioteca y licencias|13 de 13 repositorios presentes, limpios y evaluados por inspección. Sin incorporar clones. [Dependencias](DEPENDENCIES.md) y [licencias](LICENSES.md). Compatibilidad binaria externa sin probar.|
|MCP|Investigado, seleccionado, instalado, registrado, iniciado y conectado. Dos ejecuciones completas verificadas por stdio. [Instalación y respaldo](MCP_SETUP.md). Descubrimiento interactivo en la sesión Codex original sin comprobar.|
|Escena y automatización|Cámara, grid métrico, objetos, materiales, sol, sombras, esfera móvil e interfaz. Seis scripts principales y auxiliares comprobados. [Pruebas e imágenes](TESTING.md).|
|Rendimiento|Comparativa nativa 1080p con 600 fotogramas por modo tras 120 de calentamiento. Forward+ p95 2,703 ms. [Datos y limitaciones](PERFORMANCE.md).|
|Correcciones|Resueltos errores por entorno restringido, alta de escena de medición, dimensiones de ventana, retícula y lectura inicial del panel. Sin errores críticos pendientes en las pruebas finales.|

## Historial local de implementación

- 98d829d estructura y exclusiones.
- 9613ab7 complemento, registro reproducible y prueba MCP.
- c3c9000 diagnóstico interactivo.
- 7a1e102 automatización y regresión.
- El cierre documental se identifica con `git log -1 --oneline -- docs/PROGRESS.md`.

## Pendientes y reanudación

1. Leer AGENTS.md y revisar `git status -sb`. Ejecutar `.\tools\Validar-Proyecto.ps1`. Si se requiere integración del editor, usar el procedimiento en MCP_SETUP. El desarrollo por CLI no depende de reiniciar la conversación.
2. No hay referencias ambientales, de personajes, vehículos, VFX ni UI. Cuando se aporten, contrastarlas con ART_DIRECTION y registrar observaciones. Falta comprobar estabilidad de píxel, coste de vegetación, exportación y rendimiento real del futuro mundo.
3. Solo al autorizar Sprint 01, iniciar la prueba rural descrita en [ROADMAP](ROADMAP.md), conservando la escena técnica. La primera comparación prevista es cámara ortográfica nativa frente a 640×360 con escala 3×. Fijar semilla y encuadres antes de añadir densidad.

Sin push, publicación, servicios de pago ni cambios en los repositorios externos.


### Hito 01-F a H

Vivero revisado a dos escalas, copas refinadas y pradera poblada por lotes de 32 m. Inspeccionadas las vistas bosque, panorama, hojas y prado. Se corrigió el sombreado del pasto. Cuatro ajustes solares pendientes de comparar con tráfico. Validación gráfica con 38 scripts sin fallos.


### Hito 01-I a L

Escena rural de entrada, circulación en dos sentidos, seis carrocerías, cámara de seguimiento, viento, estelas condicionales, panel y EnvironmentLab independiente. Elegidos 50°, 960×540 y mediodía tras inspeccionar la matriz. El cruce inicial ya deja visible el compacto. La lectura de MultiMesh se verifica con GPU y la generación también antes de subir datos. Diagnóstico Fase 0 conservado.
