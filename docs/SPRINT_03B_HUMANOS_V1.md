# Sprint 03B — Humanos V1: generación procedural y animación

## Entrega 03B.1 para 03A.2

La escena `res://rendering/humanos_v1/humano_v1.tscn` es la entrada animada y conserva el contrato documentado abajo. Los cinco GLB de `rendering/humanos_v1/modelos/` son exportaciones estáticas de la pose de reposo en LOD0. Incluyen el material y los colores de vértice, usan metros y tienen el origen entre los pies. Godot importa los GLB directamente.

`tools/exportar_humanos_glb.gd` regenera los archivos a partir del constructor. `tests/humanos_v1/check_glb.gd` comprueba que los cinco modelos importados coincidan con el recuento de triángulos del generador y tengan material, color, altura y apoyo válidos.

Rama: `feat/03b-humanos-v1-devin` · Base: `09be4c7` (`integration/02e4-general`)
Alcance: primera generación de personajes humanos funcionales, low-poly,
articulados y deterministas. Sin IA, navegación ni persistencia mundial.

## Punto de entrada estable

`res://rendering/humanos_v1/humano_v1.tscn` — nodo raíz `Node3D`, instanciable
de forma independiente. Motor: Godot 4.8, GDScript tipado, 1 unidad = 1 m,
Y arriba, frente local -Z, origen entre los pies.

## Archivos implementados

| Archivo | Rol |
|---|---|
| `rendering/humanos_v1/perfil_humano.gd` | Catálogo H01–H05 + resolución determinista por semilla (paletas, contexturas, tallas, estilos). |
| `rendering/humanos_v1/esqueleto_humano.gd` | `Skeleton3D` con 19 huesos (cadera→cabeza, brazos, piernas, pies), rests locales y globales. |
| `rendering/humanos_v1/malla_humano.gd` | Constructores de partes por hueso en LOD0/1/2 (cajas biseladas, lathe, cilindros). |
| `rendering/humanos_v1/constructor_humano.gd` | Ensambla esqueleto + `BoneAttachment3D` por parte; LOD2 = malla fusionada estática; 1 material compartido por vértices. |
| `rendering/humanos_v1/animacion_humana.gd` | Animación procedural por pose de huesos (8 estados + secuencia de levantarse). |
| `rendering/humanos_v1/humano_v1.gd` / `.tscn` | Contrato público, LOD switching, orientación, stats. |
| `scenes/laboratories/humanos_v1/HumanosV1Lab.tscn` + `humanos_v1_lab.gd` | Laboratorio visual interactivo. |
| `tests/humanos_v1/check.gd` | Contrato, determinismo, arquetipos, acciones, LODs, ciclos (headless). |
| `tests/humanos_v1/barrio.gd` | Prueba urbana read-only con infraestructura real del proyecto. |
| `tests/humanos_v1/benchmark.gd` | Generación + coste de frame con 1/25/50/100/250. |
| `tests/humanos_v1/capturas.gd` (+ sondas de depuración) | Capturas reales 1600×900 del piloto y arquetipos. |
| `tools/Probar-HumanosV1.ps1` | Lanzador con modos Laboratorio/Barrio/Validar/Benchmark/Capturas. |

## Contrato público definitivo

```gdscript
func configurar(datos: Dictionary) -> void
func establecer_movimiento(velocidad: Vector3, direccion: Vector3) -> void
func establecer_accion(accion: StringName) -> void
func establecer_lod(nivel: int) -> void
func obtener_perfil() -> Dictionary
func estadisticas() -> Dictionary   # extra: generado_ms, mallas, triangulos
```

Configuración mínima: `{"id": 1, "semilla": 37127, "arquetipo": "H01", "altura_m": 1.74}`.
`configurar` también acepta `"lod": 0|1|2` y overrides opcionales del perfil
(`contextura`, `talla`, `pelo`, `atuendo`, `inferior`, `calzado`, `barba`,
`accesorios`, `postura`). `establecer_movimiento` controla solo la
representación visual (zancada y orientación); el sistema externo posiciona
el nodo raíz. Acciones válidas: `quieto, caminar, correr, sentado, conducir,
esperar, panico, caido` (inválida → `quieto`).

## Los cinco personajes

| ID | Nombre | Altura | Rasgos |
|---|---|---|---|
| H01 | Estudiante | 1.74 m | Polerón burdeos + capucha + mochila negra + pantalón oscuro + zapatillas blancas. |
| H02 | Mujer joven | 1.65 m | Cabello castaño recogido, chaqueta azul, pantalones verdes, bolso beige. |
| H03 | Trabajador | 1.78 m | Contextura robusta, chaleco reflectante naranja con banda clara, uniforme azul, botas, gorro. |
| H04 | Adulta mayor | 1.58 m | Cabello gris recogido, chaleco lila, bolsa de compras, postura diferenciada. |
| H05 | Joven alto | 1.85 m | Pelo voluminoso, polera verde manga corta, pantalón beige, zapatillas oscuras. |

Variedad procedural posterior a los 5: 4 contexturas × 6 tallas × 8 estilos
de pelo × 6 tonos de piel × 6 atuendos × 4 inferiores × 4 calzados ×
3 barbas × 9 accesorios. Todo resuelto por `semilla + arquetipo` con
`RandomNumberGenerator` — mismo perfil ⇒ mismo personaje, siempre.

## Animaciones (procedurales, por pose de huesos)

`quieto` (respiración sutil), `caminar`, `correr` (zancada sincronizada con
la velocidad real, anti-deslizamiento), `esperar` (peso alterno), `sentado`,
`conducir` (manos al volante), `panico`, `caido` (simplificado) y secuencia
interno de levantarse. Transiciones suavizadas por interpolación angular.
LOD2 no anima huesos (malla estática): la animación corre a ~30 Hz para
LOD0/1 — mitiga el coste de `set_bone_pose` en multitudes.

## Mediciones reales (headless, este equipo — Ryzen/RTX 3050 laptop)

Generación por personaje (promedio de 8 instancias):

| LOD | ms/persona | tris | nodos | materiales |
|---|---|---|---|---|
| 0 | ~12–14 | ~2218 | 35 | 1 |
| 1 | ~4 | ~666 | 35 | 1 |
| 2 | ~4 | ~642 | 4 | 1 |

Escalas de población (headless, lógica sin GPU):

| n | generación total | frame medio | tris totales |
|---|---|---|---|
| 1 | 12 ms | 6.8 ms | 2 280 |
| 25 | ~0.4 s | 7.7 ms | 54 596 |
| 50 | ~0.9 s | 6.8 ms | 109 120 |
| 100 (LOD1) | ~0.7 s | 6.9 ms | 65 600 |
| 250 (LOD2) | ~1.6 s | 6.9 ms | 158 320 |

El frame headless ~6.8 ms es el baseline del motor en este equipo; el costo
marginal por humano es bajo. Mediciones **gráficas** (draw calls, GPU) no se
inventan: el laboratorio `HumanosV1Lab.tscn` permite observarlas en sesión
real (modo `Laboratorio`). 250 LOD2 ≈ 158k tris — dentro del presupuesto
típico, pero debe medirse en GPU real antes de fijar densidad de ciudad.

## Pruebas ejecutadas

- `tests/humanos_v1/check.gd` → `CHECK_03B_FALLOS=0 OK=32` (contrato,
  determinismo, 5 arquetipos, 8 acciones, LOD 2280>668>644 tris, 15 ciclos
  crear/liberar, reconfiguración en caliente).
- `tests/humanos_v1/barrio.gd` → `BARRIO_03B_FALLOS=0 OK=7` (paradero, banca
  y tótem reales vía `Catalogo.construir` en solo lectura; 3 caminantes,
  espera en anclaje del paradero, sentado en banca, pánico; 240 frames).
- `tests/humanos_v1/benchmark.gd` → `BENCH_03B_FALLOS=0`.
- Capturas reales 1600×900 en `captures/03b_humanos_v1/` (16 vistas del
  piloto H01, arquetipos frontal/iso, LODs lado a lado, laboratorio ×4,
  barrio). Verificadas por análisis de píxeles: cabeza con ojos, cabello con
  volumen, vestimenta por arquetipo y silueta humana legible.
- `Validar-Proyecto.ps1` ejecutado como regresión (ver resultado en commit).

## Incidencias técnicas resueltas

- **Rest de huesos hijos**: `set_bone_rest` espera reposo *local* al padre;
  corregido en `esqueleto_humano.gd` (poses globales correctas por hueso).
- **Doble escalado** de altura en el esqueleto — corregido.
- **UVs LOD2**: `uvs.append` fuera del bucle de vértices → "Invalid array
  format"; corregido (1 UV por vértice).
- **Godot #95751**: `BoneAttachment3D` queda en el origen hasta la primera
  actualización de pose → `reset_bone_poses()` tras construir.
- **Rendimiento**: animación de huesos a 30 Hz + LOD2 estático sin huesos.
- **`bisel` de `caja_biselada`** es distancia absoluta (≤45 % dimensión
  mínima): `_caja` convierte fracción → distancia.

## Limitaciones declaradas

- Sin `AnimationPlayer`: la animación es procedural por código; suficiente
  para V1, migrable a GLB+esqueleto compatible después (jerarquía estable
  de 19 huesos con nombres documentados en `esqueleto_humano.gd`).
- `sentado`/`conducir` cambian la pose pero no reposicionan la raíz: el
  sistema externo debe colocar al personaje sobre el asiento (el test usa
  `anclajes` del paradero y offset manual en la banca).
- `caido` es una pose simplificada; sin ragdoll (fuera de alcance V1).\n- Manos/pies son geometría simplificada; pelo "largo/afro" usa variantes
  volumétricas, no simulación.
- Mediciones GPU pendientes de sesión gráfica interactiva; headless mide
  solo lógica/CPU.

## Comandos PowerShell

```powershell
cd C:\Users\eduar\Documents\UNSCRIPTED_03B_Humanos
.\tools\Probar-HumanosV1.ps1 -Modo Laboratorio   # laboratorio interactivo
.\tools\Probar-HumanosV1.ps1 -Modo Barrio        # prueba urbana headless
.\tools\Probar-HumanosV1.ps1 -Modo Validar       # proyecto + 3 pruebas
.\tools\Probar-HumanosV1.ps1 -Modo Benchmark     # escalas 1..250
.\tools\Probar-HumanosV1.ps1 -Modo Capturas      # PNGs en captures/03b_humanos_v1/
```

## Criterio de aceptación

Personajes low-poly con silueta humana legible (cabeza con ojos y cabello
con volumen, torso trapezoidal, extremidades articuladas, calzado
diferenciado), 5 arquetipos distinguibles, animación articulada con 8
estados, LOD0/1/2, generación determinista por semilla y contrato público
estable listo para que la simulación sustituya placeholders sin reescribir.
