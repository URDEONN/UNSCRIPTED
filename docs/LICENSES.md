# Procedencia y licencias

## Sprint 01

Las carrocerías, el circuito, el generador vegetal, el atlas de hojas creado en memoria, el terreno y los shaders son originales. El clip local de FireOwlGames se utilizó solo para observación y estadísticas. No se incluyen clip, audio, imágenes extraídas ni copias de modelos o texturas.

Las utilidades instaladas por pip para uso local se mantienen separadas. Consultar los avisos de NumPy, OpenCV, imageio-ffmpeg y del binario FFmpeg que incorpora antes de redistribuir herramientas. No se empaqueta ninguno de estos programas. Siguen pendientes los avisos de una eventual exportación del juego.

- El diagnóstico, la retícula, el código de pruebas y las herramientas locales son propios de UNSCRIPTED. Se usa la tipografía integrada en Godot. No se han incorporado recursos de Patch, juegos de referencia ni de los 13 clones. No se ha asignado una licencia pública al proyecto.
- [Godot Engine](https://godotengine.org/license/) es MIT. Antes de distribuir un ejecutable, incluir el aviso del motor y los avisos de terceros pertinentes según la [guía de cumplimiento](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html).
- [Godot MCP 0.19.0](https://github.com/zeegzoog/godot-mcp/tree/v0.19.0) de Oleg Alexandrov, copyright 2026, MIT. Se conserva el texto completo en `addons/godot_mcp/LICENSE`. El complemento es de editor. El ejecutable local se excluye de Git. Comprobar exclusión del complemento en una futura exportación.
- [Inventario de los 13 repositorios](DEPENDENCIES.md). Se inspeccionaron LICENSE en Effekseer, EffekseerForGodot4 y FastNoise2, LICENSE.txt en ambas explosiones, Sky3D y Terrain3D y LICENSE.md en los seis restantes. Son MIT en la raíz, con avisos específicos de terceros y posibles excepciones por archivo. Effekseer incluye avisos para herramienta y runtimes. Ambas explosiones conservan el aviso de Duarte David. Material Maker explicita excepciones. Revisar recursos individuales, fuentes, bibliotecas nativas, submódulos y demos por separado antes de copiar o distribuir.
- Para cada incorporación futura, anotar archivo, autor, enlace, revisión, licencia, cambios y forma de atribución. Conservar texto de permiso y copyright de copias sustanciales MIT. Una referencia conceptual no otorga permiso sobre sus activos.

## Autoría de 02A

Se generan localmente las formas de edificios, cierres, vehículos de calibración mediante los modelos propios de 01, iconos, señalética y materiales. Sin recursos importados ni nuevas obligaciones de redistribución. Se revisaron las licencias MIT de los núcleos de Godot Road Generator, Building Generator, CityCrafter3D (en addons/citycrafter) y Terrain3D. Las licencias de código no se extendieron a sus bibliotecas de muestra. Ningún modelo, textura ni ejemplo de Kenney se utilizó o incorporó. Las cinco fotografías privadas disponibles y los vídeos sólo se emplearon para observación. Los ejecutables, fotografías, capturas y secuencias permanecen fuera de Git.

## Recursos de interfaz 02B.3

- Inter Variable de rsms/inter, Bebas Neue y Barlow Condensed de google/fonts. SIL OFL 1.1. Textos junto a las fuentes en ui/fonts.
- Iconos de Lucide (ISC y avisos de origen incluidos) y Phosphor (MIT). Véanse ui/icons/Lucide-LICENSE.txt y Phosphor-Icons-LICENSE.txt.
- Encuadre de PreviewLab adaptado de ProtoForge Kit Browser, revisión f72ec64. Licencia MIT junto a la escena en scenes/laboratories.
- Comparador de capturas de Godot Visual Regression, revisión cd5098e. Licencia MIT en tests/Godot-Visual-Regression-LICENSE.txt.
- Miniaturas producidas con los generadores de UNSCRIPTED. Las referencias privadas no se distribuyen.

## Sprint 03F

[LimboAI v1.9.0](https://github.com/limbonaut/limboai/releases/tag/v1.9.0), de Serhii Snitsaruk y colaboradores, se incorpora en `addons/limboai` con licencia MIT e iconos de editor. Se conservan `LICENSE.md` y `LOGO_LICENSE.md`. El logotipo de Aleksandra Snitsaruk tiene licencia CC BY 4.0. El manifiesto se limita a Windows x64 y usa los binarios editor y plantilla release del paquete oficial para Godot 4.8. Los ejemplos y sus recursos permanecen en la biblioteca de referencia. [Utility AI 0.2.0](https://github.com/Pennycook/godot-utility-ai), MIT, se consultó como referencia conceptual.
