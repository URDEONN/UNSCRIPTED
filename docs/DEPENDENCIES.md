# Biblioteca externa · evaluación del 19-12-2026

## Consulta técnica de 02A

Biblioteca local de 16 repositorios, consultada en lectura. Ninguno se añadió como dependencia. Los identificadores corresponden a los clones disponibles para la revisión.

|Fuente|Consulta y decisión|
|---|---|
|[Godot Road Generator](https://github.com/TheDuckCow/godot-road-generator) 7cbefde|RoadPoint, RoadContainer, RoadSegment y RoadIntersection separan conexiones, curvas, malla y carriles. Se eligió un grafo propio en partida y una sola superficie compartida con la ruta de 01 para evitar una dependencia de herramientas de edición.|
|[Building Generator](https://github.com/Oli4k/building-generator) c6e6623|Recetas, distribución de vanos, superficies por material y política de detalle. Se optó por una malla propia por variante y etapa, con material común.|
|[CityCrafter3D](https://github.com/immaculate-lift-studio/CityCrafter3D) 0831a19|Consulta limitada a la lógica de bloques y retícula. Se descartó la retícula para conservar frentes curvos. Ejemplos de terceros excluidos.|
|[Terrain3D](https://github.com/TokisanGames/Terrain3D) ea9067b|API de regiones y alturas. Comarca ya permite interpolación por triángulos y edición local sin extensión nativa.|
|Material Maker 8ab66fa y godot-3d-pixel-art ee08bef|Patrones de hiladas y materiales de muestreo nearest. Se conservan los shaders del proyecto y la cámara estabilizada.|
|FastNoise2 c35d604 y meshoptimizer 67a14bf|Se revisaron el banco de ruido y las restricciones de simplificación de bordes. Se conservan FastNoiseLite y mallas compartidas.|
|godot-demo-projects 64e8cd6 y Sky3D 6924a09|Consulta de rayos y tiempo de día. Selección analítica sobre alturas, cuatro luces predefinidas.|

La consulta a la caja de herramientas de Patch encontró un error de validación TLS. Se conservan las protecciones y el objetivo Windows. El servidor Godot MCP respondió a la consulta de versión. El puente del editor estaba desconectado. La importación, ejecución, lectura de registros y captura utilizaron CLI.


## Revisión del Sprint 01

Se comprobó la disponibilidad de los 13 clones. Consulta dirigida a Terrain3D, documentación de Terrain3DInstancer y separación de lotes por región, y godot-3d-pixel-art, isometric_camera.gd. Se eligió un pivote lógico propio con proyección ajustada y lotes de 32 m. Las evaluaciones de Material Maker, Sky3D, FastNoise2 y demos siguen como referencias. El suelo y la luz se generan con el motor. No se necesita cielo visible, extensión nativa ni reproductor de VFX.

Patch se consultó antes de crear recursos. La búsqueda abarcó terreno, bosque, hierba, flores, rocas, asfalto, vehículos, viento y efectos. Se utilizaron mallas y shaders propios. Sin importaciones externas, Blender ni gasto de créditos.

Instalación opcional exclusivamente en .local/analisis para métricas y video. Python 3.11.9, NumPy 2.4.6, opencv-python-headless 5.1.0.95 e imageio-ffmpeg 0.8.2. Versiones fijadas en tools/reference_analysis/requirements.txt. El juego funciona sin estas herramientas.

Raíz hermana `../UNSCRIPTED_Libraries`. Los 13 directorios son clones Git con HEAD disponible y sin cambios según `git --no-optional-locks status --porcelain`. La revisión fue de archivos locales, incluidos los README, las licencias, los proyectos, los manifiestos y los ejemplos indicados. Se usó la etiqueta local cuando existe y en los demás casos el hash de la instantánea. Un mínimo declarado en un manifiesto no prueba el funcionamiento del binario. Ningún clon se abrió en el editor, compiló, ejecutó ni instaló. No se actualizaron submódulos.

A integración recomendada, B referencia técnica, C herramienta externa, D integración futura condicionada a pruebas, E descartada para el alcance actual. La base ejecutable usa solamente Godot. No hay candidato A por ahora. Las licencias indicadas son las de raíz. Ver [licencias](LICENSES.md).

|Repositorio y versión local|Licencia y decisión|Evidencia y compatibilidad estimada con 4.8|Coste, utilidad y alternativa|
|---|---|---|---|
|[Effekseer](https://github.com/effekseer/Effekseer) 1808 · b570008|MIT · C|Examples/CustomAsyncLoader/main.cpp ilustra carga asíncrona. Editor externo, sin API Godot propia.|Autoría de partículas. Para compilar desde fuente hacen falta C++, CMake y submódulos como LLGI. Un editor precompilado evita la compilación. Para reproducir los efectos hace falta un runtime compatible. Alternativa GPUParticles3D.|
|[EffekseerForGodot4](https://github.com/effekseer/EffekseerForGodot4) 1.80.7 · 8706d29|MIT · D|Dev/Godot/addons/effekseer/effekseer.gdextension indica mínimo 4.2. Demo/scenes/MultiViewports.tscn. Sin DLL rastreada en esta copia.|Necesita el paquete nativo Windows x64 o CMake, godot-cpp y Effekseer. Comprobar importación, profundidad, varias vistas, exportación y versión del efecto antes de adoptar. Alternativa flipbooks y partículas de Godot.|
|[FastNoise2](https://github.com/Auburn/FastNoise2) c35d604|MIT · D|tests/FastNoiseBenchmark.cpp usa generadores SIMD. C++ sin interfaz GDScript directa.|Compilar con FastSIMD y CMake, añadir puente GDExtension solo si el perfil de generación lo exige. Medir determinismo por CPU frente a FastNoiseLite.|
|[godot-3d-pixel-art](https://github.com/astrellon/godot-3d-pixel-art) ee08bef|MIT · B|project.godot indica 4.2 Forward+. main.tscn incluye mundo y suelo. Revisar shaders y cámaras en copia aislada.|Sin recompilación nativa prevista. Estudiar cuantización y materiales sin importar su estética. Alternativa cámara ortográfica y SubViewport propios.|
|[godot-demo-projects](https://github.com/godotengine/godot-demo-projects) 64e8cd6|MIT · B|master apunta al desarrollo del motor. 3d/antialiasing/anti_aliasing.tscn permite estudiar muestreo. Preferir rama 4.8 por ejemplo.|Los casos GDScript no requieren compilar. Otros pueden precisar .NET o extensiones. Comparar con una escena mínima de Godot y revisar créditos por demo.|
|[GodotExplosionVFX](https://github.com/memo1918/GodotExplosionVFX) 49c16eb|MIT · B|GodotProject/BigExplosionScene.tscn usa GPUParticles3D en 4.2. El autor presenta una conversión sin soporte continuado.|Sin compilación nativa. Estudiar iluminación y capas, revisar shaders y procedencia de mapas. Alternativa ParticleProcessMaterial y atlas originales.|
|[GodotSimpleExplosionVFX](https://github.com/drcd1/GodotSimpleExplosionVFX) 493a77f|MIT · E|GodotFiles/Explosion/Explosions.tscn usa Spatial y Particles de 3.2.3. Regeneración documentada para Blender 2.80.|Requiere migración de escena, materiales y flujo de autoría. Recompilar no basta. Redundante con el port anterior y las partículas nativas.|
|[godot_voxel](https://github.com/Zylann/godot_voxel) 5c13111|MIT · E|project/addons/zylann.voxel/voxel.gdextension declara mínimo 4.4.1. project/tests/runner.tscn. No se ha validado la ABI.|Volumen editable útil para cuevas. Implica binarios compatibles o compilación C++/SCons como módulo o extensión y coste de mallado. El terreno rural admite mapas de altura con ArrayMesh.|
|[material-maker](https://github.com/RodZill4/material-maker) 8ab66fa|MIT con excepciones · C|Proyecto 4.7, demo/demo.tscn, complemento y extensión godotsteam presentes. Usarlo fuera del juego.|Producir texturas y exportar PNG verificando insumos. Sin recompilar para consumir PNG. Si se construye la herramienta revisar sus addons. Alternativas NoiseTexture2D y shaders.|
|[meshoptimizer](https://github.com/zeux/meshoptimizer) 67a14bf|MIT · C|demo/main.cpp muestra remapeo de índices y vértices. Biblioteca C++ independiente.|Para preprocesar usar herramienta compilada o CMake y C++. Riesgo de duplicar el trabajo del importador. Evaluar solo tras medir LOD de importación glTF de Godot.|
|[ozz-animation](https://github.com/guillaumeblanc/ozz-animation) 0.17.0 · 744eb9d|MIT · E|samples/playback/sample_playback.cc utiliza SamplingJob. Sin integración directa con Skeleton3D.|Precisa CMake, C++, conversores y puente propio. Duplicaría el sistema de poses y los formatos. Comenzar con AnimationTree y AnimationPlayer.|
|[Sky3D](https://github.com/TokisanGames/Sky3D) 2.2-dev · 6924a09|MIT · D|README declara 4.3+ en tres renderizadores. Proyecto 4.5. demo/Sky3DDemo.tscn tiene parámetros de cielo y color.|GDScript y shaders sin compilación nativa. Fijar release antes de probar coste, sincronización horaria y cielo poco visible desde arriba. Alternativa Sky, ProceduralSkyMaterial, Environment y Sol.|
|[Terrain3D](https://github.com/TokisanGames/Terrain3D) 1.2.0-dev · ea9067b|MIT · D|project/addons/terrain_3d/terrain.gdextension indica 4.6. project/demo/CodeGeneratedDemo.tscn separa entorno y jugador.|Regiones editables y LOD. Exige release con DLL x64 compatible o compilar con godot-cpp y SCons. Probar colisión, bordes, memoria y exportación. Alternativa ArrayMesh regional y HeightMapShape3D.|

Para reevaluar, ejecutar `tools/Diagnostico.ps1`, cotejar HEAD y licencias y probar una copia fuera del proyecto principal con la misma semilla, cámara, GPU y resolución. Registrar carga, exportación, tiempo p95, memoria y reversibilidad en DECISIONS antes de convertir D en A.
