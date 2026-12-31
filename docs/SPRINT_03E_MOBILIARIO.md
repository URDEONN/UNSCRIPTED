# Sprint 03E — Biblioteca de Mobiliario Procedural V1

Rama: `feat/03e-mobiliario-procedural` · Base: `fix/03a2-multitudes-trafico-rendimiento` @ `59778eb`

Biblioteca original de muebles low-poly para interiores de UNSCRIPTED,
generada 100% de forma procedural en GDScript (sin assets externos, sin
Kenney, sin Blender en runtime).

## Arquitectura

```
world/mobiliario_v1/
  catalogo_mobiliario.gd      # contrato público (RefCounted)
  componentes.gd              # helpers de partes sobre el builder G
  materiales_mobiliario.gd    # 1 material por vértices + variantes de paleta
  modelos/
    catalogo_datos.gd         # registro id -> {script, func, nombre, categoria}
    camas.gd salas.gd sillas.gd mesas.gd escritorios.gd
    cocina.gd electro.gd bano.gd almacen.gd decoracion.gd
scenes/laboratories/mobiliario_v1/
  MobiliarioLab.tscn + mobiliario_v1_lab.gd   # laboratorio interactivo
  escena_demo.gd + Demo_{Dormitorio,Living,Cocina,Bano,Comedor}.tscn
tests/mobiliario_v1/
  check.gd benchmark.gd capturas.gd galeria.gd
tools/Probar-MobiliarioV1.ps1
docs/SPRINT_03E_MOBILIARIO.md
```

Reutiliza `world/infraestructura_procedural/utilidades/geometria_infraestructura.gd`
(builder `G`: `caja`, `caja_biselada`, `caja_orientada`, `lathe`, `tubo`,
`prisma_entre`, `cilindro_eje`, `disco`, `extruir_*`) y el estilo de
`catalogo.gd` de infraestructura.

## Contrato público (para Antigravity)

`res://world/mobiliario_v1/catalogo_mobiliario.gd` — clase `RefCounted`:

```gdscript
var cat := CatalogoMobiliario.new()   # preload del .gd
cat.listar()                    # -> Array[StringName] (91 ids)
cat.descriptor(&"silla_01")     # -> Dictionary
var nodo := cat.construir(&"silla_01", variante, lod)  # -> Node3D
```

`descriptor()` incluye: `id`, `nombre`, `categoria`, `variantes`,
`dimensiones_m` (Vector3), `huella_xz` (Vector2), `interacciones`,
`anclajes` (Dictionary de Transform3D locales), `colisiones`,
`capacidad`, `soporte`, `movilidad`, `masa_kg`, `colocacion`,
`espacio_libre`, `destruccion` {material, combustible, resistencia, piezas}.

`construir()` devuelve un `Node3D` con:
- `MeshInstance3D` estáticos (1 material compartido por vértices).
- `CollisionShape3D` simplificados (box/cilindro/cápsula).
- `Marker3D` `anclaje_<nombre>` por cada anclaje.
- Piezas móviles como `Node3D` pivote (meta `pieza`, `eje`): puerta de
  refrigerador, tapas, cajones — otro sistema puede rotarlas.
- `meta["descriptor"]` con `tris`, `piezas_moviles`, `colisiones`.

Convenciones: Y arriba, frente local **-Z**, origen en el centro de la base,
1 unidad = 1 m, anclajes en coordenadas locales del mueble.

### Anclajes

- `asiento` / `asiento_N`: centro de la superficie de apoyo, orientación
  frontal (-Z). Para sentar a un Humano V1.1: colocar la raíz del personaje
  en el anclaje y usar la acción `sentado` — la pose apoya la pelvis
  ~0.40 m por encima del origen del anclaje mirando -Z.
- `acostarse` / `acostarse_izq` / `acostarse_der` / `acostarse_inf` /
  `acostarse_sup`: punto de apoyo sobre el colchón; el personaje queda
  ~0.30 m sobre el anclaje, cuerpo a lo largo de +Z del mueble.
- `superficie` / `apoyo`: plano horizontal (mesas, repisas, mesones).
- `acceso` / `acceso_2`: punto de aproximación frontal para interactuar.
- `bisagra` / `apertura` / `techo`: pivotes de piezas móviles y montaje.

### Colocación

`colocacion`: `libre` | `contra_pared` | `esquina` | `pared` | `ventana` |
`sobre_mueble` | `techo`. `espacio_libre` = Vector3 de área de aproximación
recomendada.

## Catálogo (91 ids)

- **A. Camas (10)**: cama_simple_01/02/03, cama_doble_01/02/03,
  cama_camarote_01/02, cama_nido_01, cama_madera_01.
- **B. Sofás/sillones (11)**: sofa_01..05, sofa_esquinero_01/02,
  sillon_01/02, futon_01, butaca_01.
- **C. Sillas (10)**: silla_01..04, silla_oficina_01/02,
  silla_plastica_01, silla_plegable_01, taburete_01, piso_bar_01.
- **D. Mesas (8)**: mesa_comedor_01/02/03, mesa_centro_01/02,
  mesa_lateral_01, velador_01/02.
- **E. Escritorios (8)**: escritorio_01/02/03, escritorio_esquinero_01,
  escritorio_pc_01/02, escritorio_estudiante_01, escritorio_oficina_01.
- **F. Cocina (10)**: lavaplatos_01/02, mueble_cocina_01/02/03,
  mueble_aereo_01/02, isla_cocina_01, despensa_01, meson_cocina_01.
- **G. Electrodomésticos (8)**: refrigerador_01/02, cocina_01/02,
  microondas_01, lavadora_01, televisor_01/02.
- **H. Baño (8)**: inodoro_01/02, lavamanos_01/02, ducha_01/02,
  tina_01, mueble_bano_01.
- **I. Almacenamiento (8)**: armario_01/02/03, comoda_01/02,
  estanteria_01/02, zapatero_01.
- **J. Decoración (10)**: lampara_pie/mensa/techo_01, alfombra_01/02,
  planta_interior_01/02, cuadro_01, espejo_01, cortinas_01.

`sofa_05` es un extra sobre el objetivo de 90: sofá de 3 plazas con
chaise longue (asiento extendido sin respaldo, anclaje `acostarse`).

## Pasada de calidad (diagnóstico geométrico)

`tests/mobiliario_v1/diagnostico.gd` mide el AABB real de cada modelo
contra `dimensiones_m` declaradas, `min_y` (base en suelo), anclajes y
piezas vacías: **DIAG_FALLOS=0** en los 91 ids. Correcciones aplicadas:

- `componentes.gd`: `tirador_barra` respeta la orientación del eje;
  `puerta_mueble` orienta la perilla hacia fuera (estaba embebida);
  `cojín` gana corona de tapizado; `cajón` acepta `facing` para islas.
- Modelos que flotaban corregidos: `silla_plastica_01` (0.41 m),
  `silla_oficina_01/002` (~0.05 m), `despensa_01` (0.30 m),
  `microondas_01` (0.10 m), `cama_madera_01` (0.05 m).
- `cilindro_eje` mal usado (va de `a` a `a+eje*largo`, no centrado):
  mangos de horno en `cocina_01/02` ya no sobresalen 0.44 m; puerta y
  manija de `refrigerador_01` re-centradas respecto a la bisagra.
- Sofás escuñeros reescritos como L reales sin solapes; `sofa_05`
  convertido de variante de color a chaise longue.
- Baño: perfil del inodoro corregido (estanque ~0.82 m); pedestal del
  lavamanos ya no deja la cubeta suspendida.
- Escritorios, almacenamiento, mesas, decoración: cajones/patras que
  sobresalían o solapaban, plantas colgantes con cadenas invertidas,
  dims declaradas ajustadas a la geometría real.

### Pilotos (los 6 obligatorios)

`silla_01` (patas torneadas, asiento, respaldo de 2 tablillas,
travesaños), `sofa_01` (3 plazas, cojines independientes, apoyabrazos,
faldón), `cama_simple_01` (cabecera con panel, colchón biselado,
almohada, manta), `refrigerador_01` (carcasa, puerta principal con
bisagra, congelador superior, tiradores, junta), `inodoro_01` (taza,
estanque, asiento y tapa con pivotes), `mesa_comedor_01` (tablero
biselado, 4 patas, estructura inferior, anclajes de 6 asientos).

## LODs y rendimiento (headless, RTX 3050 no medida en GPU)

- LOD0: inspección cercana. LOD1: vista intermedia. LOD2: isométrica.
- Catálogo: tris media ≈ 616, mín 116, máx 1376 (LOD0); LOD2 total 20 494.
- `benchmark.gd`: 1/100/500/1000 muebles → generación 0.63 ms/mueble
  amortizada (cache de specs + ArrayMesh compartida), frame lógico
  ≈ 6.9 ms con 1000 nodos (baseline del motor ~6.8 ms).
- Materiales: 1 `StandardMaterial3D` compartido (vertex color) +
  pantalla emisiva + vidrio translúcido. Sin luces dinámicas por mueble.

## Pruebas

- `check.gd`: **1396 OK / 0 fallos** — contrato, descriptors, mallas,
  colisiones, anclajes, determinismo, LODs, variantes, piezas móviles,
  base en suelo.
- `diagnostico.gd`: **DIAG_FALLOS=0** — AABB real vs dimensiones,
  min_y, anclajes (sin modelos flotantes ni sobredimensionados).
- `benchmark.gd`: 0 fallos (cifras arriba).
- `Validar-Proyecto.ps1`: **VALIDACION_OK** (354 scripts).
- `capturas.gd`: 136 PNG reales 1280×720 en `captures/03e_mobiliario/`
  (91 modelos iso, 36 vistas piloto, 5 demos, 4 LOD2) + `galeria.html`.

## Limitaciones

- Piezas móviles expuestas como pivotes; no hay controlador de
  apertura (responsabilidad de Antigravity).
- Colisiones son volúmenes primitivos aproximados, no la silueta exacta.
- Sin destrucción/fuego simulada (solo metadatos `destruccion`).
- Validación visual por inspección de capturas; las escenas demo son
  habitaciones de evaluación, no interiores definitivos.

## Comandos

```powershell
.\tools\Probar-MobiliarioV1.ps1 -Modo Laboratorio   # interactivo
.\tools\Probar-MobiliarioV1.ps1 -Modo Pilotos       # capturas pilotos
.\tools\Probar-MobiliarioV1.ps1 -Modo Dormitorio    # demo interactiva
.\tools\Probar-MobiliarioV1.ps1 -Modo Living
.\tools\Probar-MobiliarioV1.ps1 -Modo Cocina
.\tools\Probar-MobiliarioV1.ps1 -Modo Bano
.\tools\Probar-MobiliarioV1.ps1 -Modo Comedor
.\tools\Probar-MobiliarioV1.ps1 -Modo Validar
.\tools\Probar-MobiliarioV1.ps1 -Modo Benchmark
.\tools\Probar-MobiliarioV1.ps1 -Modo Capturas
.\tools\Probar-MobiliarioV1.ps1 -Modo Galeria
```

Laboratorio: `res://scenes/laboratories/mobiliario_v1/MobiliarioLab.tscn`
(teclado: 1-5 vistas, V=LOD, N=variante, A=anclajes, X=colisiones,
D=dimensiones, H=humano de escala, I=ocultar UI, args `--modelo/--lod/
--variante/--humano/--vista/--capturar`).

## Integración para Antigravity

1. `var cat = preload("res://world/mobiliario_v1/catalogo_mobiliario.gd").new()`
2. `cat.listar()` para el catálogo; `cat.descriptor(id)` para UI/colocación.
3. `cat.construir(id, variante, lod)` → añadir el Node3D a la habitación.
4. Colocar según `colocacion`/`espacio_libre`; usar `huella_xz` para
   reserva de suelo y `colisiones` ya incluidas en el nodo.
5. Sentarse/ acostarse: usar los `Marker3D anclaje_*` + acciones
   `sentado`/acostado de Humanos V1.1 (ver contrato arriba).
6. Piezas móviles: buscar hijos `Node3D` con meta `pieza` y rotar sobre
   su pivote (`eje` = "y" por defecto).
