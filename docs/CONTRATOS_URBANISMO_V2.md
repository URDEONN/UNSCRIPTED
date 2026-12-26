# Contratos de Integración — Urbanismo V2 (Antigravity ↔ Codex)

Este documento define los contratos técnicos compartidos entre la rama visual y de herramientas (`feat/urbanismo-v2-antigravity`, **Antigravity**) y la rama de tráfico, colisiones, estacionamientos, datos de ciudad y persistencia (`fix/urbanismo-v2-codex`, **Codex**).

Base común verificada: `bdf361bd344d415e46b1b4f98d7bb232a9fa5545`.

> **Regla de aislamiento:** Antigravity no modifica `simulation/urbanismo/ciudad.gd`, `desvio.gd`, `estacionamiento.gd`, `viaje.gd`, `red.gd`, `control_trafico.gd`, `demanda.gd`, `simulation/vehicles/*`, `core/persistence/*` ni `scenes/main/rural.gd`. Todos los cambios requeridos en esos archivos se entregan aquí como contrato y diff propuesto.

---

## Convención espacial compartida

Todos los contratos usan la misma transformación entre coordenadas locales de parcela y coordenadas de mundo:

- **Origen local:** centro de la huella de la parcela `(0, 0)` y cota de apoyo `Y = 0.0`.
- **Ejes locales:** frente `+Z` (2D `(0, +1)`), derecha `+X` (2D `(+1, 0)`), arriba `+Y`.
- **Transformación 2D (lógica, navegación, simulación):**
  ```gdscript
  func local_a_mundo_2d(o: Dictionary, local_xz: Vector2) -> Vector2:
      return (o.p as Vector2) + local_xz.rotated(float(o.giro))
  ```
- **Transformación 3D (geometría, mallas, raycast):**
  ```gdscript
  var xf := Transform3D(Basis(Vector3.UP, -float(o.giro)), Vector3(o.p.x, o.cota, o.p.y))
  var p_mundo_3d: Vector3 = xf * Vector3(local_x, local_y, local_z)
  ```
- **Compatibilidad de IDs:** se conservan íntegramente los identificadores existentes `R01..R12`, `C01..C08`, `P01..P10` y sus dimensiones nominales `tam` para no invalidar partidas guardadas (formatos 1–4).

---

## Contrato 1 — Descriptor arquitectónico común (`CatEdif.descriptor`)

Ubicación implementada por Antigravity: `simulation/urbanismo/catalogo_edificios.gd`.

### Esquema retornado por `CatEdif.descriptor(tipo: String, variante: int) -> Dictionary`

```gdscript
{
    "id": "R07",                     # String: ID canónico
    "version": 2,                    # int: versión del descriptor
    "tam_parcela": Vector2(10, 8),   # Vector2: ancho X, fondo Z en metros
    "limites_parcela": Rect2(-5, -4, 10, 8),
    "es_abierto": false,             # bool: true en P06, P07, P10
    "normal_fachada": Vector2(0, 1), # Vector2: frente local +Z
    "huella_solida": [               # Array[Dictionary]: volúmenes sólidos reales (colisión/mobiliario)
        {"id": "cuerpo_ppal", "centro": Vector2(0, 0), "tam": Vector2(10, 8), "alto": 5.2}
    ],
    "puertas": [                     # Array[Dictionary]: anclajes exactos desde la misma receta procedural
        {"id": "unidad_izq", "pos": Vector2(-1.95, 4.0), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18},
        {"id": "unidad_der", "pos": Vector2(1.95, 4.0), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18}
    ],
    "accesos_peatonales": [          # Array[Dictionary]: senderos puerta -> límite de parcela/vereda
        {"id": "send_izq", "inicio": Vector2(-1.95, 4.0), "fin": Vector2(-1.95, 6.5), "ancho": 1.15},
        {"id": "send_der", "inicio": Vector2(1.95, 4.0), "fin": Vector2(1.95, 6.5), "ancho": 1.15}
    ],
    "accesos_vehiculares": [],       # Array[Dictionary]: portones reales (vacío en R07)
    "plazas": [],                    # Array[Dictionary]: compatible con plazas_locales(tipo, variante)
    "ventanas": [                    # Array[Dictionary]: vanos individuales para estado nocturno (U16)
        {"id": "v_p1_izq", "pos": Vector3(-3.55, 1.76, 4.0), "normal": Vector2(0, 1), "tam": Vector2(1.35, 1.18), "piso": 1}
    ],
    "zonas_mobiliario": [],          # Array[Rect2]: áreas locales donde se permite colocar mobiliario
    "zonas_transitables": [],        # Array[Rect2]: áreas abiertas transitables peatonal/vehicular
    "zonas_reservadas": [],          # Array[Rect2]: zonas excluidas de colocación automática
    "anclajes_decoracion": [],       # Array[Dictionary]: {tipo, pos: Vector2, giro: float}
    "luminarias": [],                # Array[Dictionary]: {id, pos: Vector3, dir: Vector3, tipo, alcance, color_hex}
}
```

### Especificaciones clave de modelos rediseñados

| Modelo | Cambios clave de contrato |
|---|---|
| **R07** (Pareada 2P) | `garaje = false`, `accesos_vehiculares = []`, `plazas = []`. Dos puertas reales simétricas en `x = ±(w * 0.26 - 0.65)` (con `w = 10` → `±1.95`), `z = 4.0`, cada una con sendero propio alineado y portón peatonal en la reja. El estacionamiento longitudinal exterior queda delegado a Codex. |
| **P10** (Estacionamiento) | `es_abierto = true`. Entrada vehicular y salida vehicular reconocibles y separadas, carril interno de maniobra ≥ 5,0 m, plazas de dimensiones ≥ `2.6 × 5.0 m` alineadas con la demarcación real y anclajes de luminarias registrados en `luminarias`. Ninguna plaza queda bloqueada por caseta, barrera ni cerco. |
| **P05** (Escuela Básica) | Conserva ID `P05` (y huella compatible `20×14 m`, o propone variante nueva `P05_B` si se amplía). Dos accesos peatonales diferenciados, zonas de patio en `zonas_transitables`, cerco perimetral con portón alineado y `luminarias` de patio. |
| **P06** (Plaza de Armas) | `es_abierto = true`. **NO se trata como edificio sólido completo:** `huella_solida` contiene únicamente la fuente central y los alcorques/bases fijas. `zonas_mobiliario` declara las 4 áreas verdes/plazoletas internas editables; `zonas_transitables` declara los senderos en cruz y anillo perimetral; `anclajes_decoracion` publica la decoración inicial; `luminarias` registra los 4 faroles propios de la plaza. |
| **P07** (Multicancha) | `es_abierto = true`. Huella compatible `18×12 m` (o variante nueva si se amplía). Superficie deportiva en `zonas_transitables`, cierre perimetral con portón de acceso, arcos y tableros fuera de líneas de juego, `luminarias` en las 4 torres. |

### Diff propuesto para `simulation/urbanismo/ciudad.gd`

```diff
--- a/simulation/urbanismo/ciudad.gd
+++ b/simulation/urbanismo/ciudad.gd
@@ func proponer(...)
-    var lx_g := CatEdif.x_garaje_local(tipo, variante_o) if not parcela else tam.x*.5-2.3
-    o.entrada = o.acceso+Vector2(lx_g,0).rotated(giro)
-    o.garaje = CatEdif.tiene_garaje(tipo) if not parcela else false
+    var desc: Dictionary = CatEdif.descriptor(tipo, variante_o) if not parcela else {}
+    var accesos_v: Array = desc.get("accesos_vehiculares", [])
+    o.garaje = not accesos_v.is_empty() if not parcela else false
+    var lx_g := float(accesos_v[0].pos.x) if o.garaje else (tam.x*.5-2.3)
+    o.entrada = o.acceso+Vector2(lx_g,0).rotated(giro)
+    o.descriptor_ver = int(desc.get("version", 1))
@@ func validar_mobiliario(p: Vector2, tipo_m: String) -> String:
     for o: Dictionary in objetos.values():
         if o.clase!="obra":
             continue
-        if distancia(o,p)<0.15:
-            return "Sobre una construcción"
+        var desc_o: Dictionary = CatEdif.descriptor(str(o.tipo), int(o.get("variante", int(o.id)%6)))
+        if bool(desc_o.get("es_abierto", false)):
+            var local_p: Vector2 = (p - o.p).rotated(-o.giro)
+            if desc_o.limites_parcela.has_point(local_p):
+                for hs: Dictionary in desc_o.get("huella_solida", []):
+                    var r_hs := Rect2(hs.centro - hs.tam * 0.5, hs.tam).grow(0.35)
+                    if r_hs.has_point(local_p):
+                        return "Sobre elemento fijo de la plaza"
+                var permitido := false
+                for zm: Rect2 in desc_o.get("zonas_mobiliario", []):
+                    if zm.has_point(local_p):
+                        permitido = true
+                        break
+                if not permitido:
+                    return "Zona reservada o de circulación"
+                continue
+        elif distancia(o,p)<0.15:
+            return "Sobre una construcción"
```

---

## Contrato 2 — Pintura del terreno extendida (U15)

Se conserva al 100% la lectura de `ciudad.pavimentos` (`Dictionary[Vector2i -> String]` con `PASO_PAVIMENTO = 1.0 m`) para compatibilidad con partidas existentes.

### Extensión aditiva propuesta: `ciudad.pavimentos_trazos`

```gdscript
# Array[Dictionary] ordenado cronológicamente (sin crear una segunda fuente incompatible).
{
    "id": 101,
    "op": "pintar",                  # "pintar" | "borrar"
    "forma": "circulo",              # "circulo" | "cuadrado" | "poligono" | "relleno"
    "tipo": "adoquin",               # "asfalto" | "hormigon" | "adoquin" | "maicillo" | "tierra" | "cesped"
    "centro": Vector2(42.0, 96.0),
    "radio": 6.5,
    "giro": 0.0,                     # rad (para cuadrado rotado o ajuste a parcelas)
    "dureza": 0.85,                  # 0.0 (borde suave) .. 1.0 (borde duro urbano)
    "puntos": PackedVector2Array(),  # solo forma == "poligono"
    "ajustar_parcelas": false,
}
```

### Rasterización y shader (responsabilidad de Antigravity)
- `world/terrain/superficie.gd` mantiene una máscara de cobertura por regiones (`64×64 m`, 2–4 px/m por región editada) en lugar de reconstruir todo el mapa.
- Nunca se filtran IDs discretos (evita mezclar materiales erróneos entre `pid=3` y `pid=5` dando `pid=4`). Se usa máscara de cobertura/peso para el material activo y mezcla orgánica únicamente donde `dureza < 1.0`.
- `ciudad.pavimentos` sigue poblándose como representación discreta de respaldo para exclusión de vegetación y consultas rápidas de lógica/persistencia antigua.

### Diff propuesto para `core/persistence/mundo.gd`
- En `capturar()`: añadir clave opcional `pavimentos_trazos = c.pavimentos_trazos.duplicate(true)`.
- En `_cargar_extras()`: leer `pavimentos_trazos` si existe; si no existe, reconstruir desde `pavimentos` (partidas antiguas) sin pérdida de datos.

---

## Contrato 3 — Selección, borrado y deshacer/rehacer (U11)

`ui/urbanismo.gd` **no elimina nodos visuales directamente ni muta los diccionarios de `ciudad.gd` para saltarse validaciones.**

### API propuesta en `simulation/urbanismo/ciudad.gd`

```gdscript
## Devuelve una descripción uniforme de la entidad bajo p (obra, solar, vía, mobiliario, señal, control).
func seleccionar_entidad(p: Vector2) -> Dictionary
# -> {"clase": "obra"|"solar"|"via"|"mobiliario"|"senal"|"control"|"ninguna",
#     "id": Variant, "p": Vector2, "giro": float, "tam": Vector2, "etiqueta": String}

## Devuelve "" si se puede eliminar o el motivo legible si está bloqueado.
func validar_eliminacion(sel: Dictionary) -> String

## Ejecuta la eliminación validada y registra la operación en historial (Ctrl+Z / Ctrl+Y).
func eliminar_entidad(sel: Dictionary) -> bool
```

### Comportamiento transitorio (adaptador local en `ui/urbanismo.gd`)
Mientras Codex no exponga `seleccionar_entidad` / `eliminar_entidad`, `ui/urbanismo.gd` utiliza un adaptador local que:
- Resalta visualmente mobiliario, señales, controles, obras, solares y vías.
- Muestra confirmación contextual cuando se trata de vías o edificios con dependencias.
- Invoca los métodos públicos existentes (`ciudad.demoler()`, `ciudad.quitar_mobiliario()`, `ciudad.quitar_senal()`, `ciudad.quitar_control_cruce()`).
- Advierte claramente al usuario si deshacer/rehacer de mobiliario/señales está pendiente de integración en `ciudad.gd`.

---

## Contrato 4 — Especies seleccionables de árboles urbanos (U13)

Extensión compatible y opcional sobre los registros existentes de `ciudad.mobiliario[id]` cuando `tipo == "arbol_urbano"`:

```gdscript
{
    "id": 42,
    "tipo": "arbol_urbano",
    "p": Vector2(10.0, 20.0),
    "giro": 0.45,
    "via": 1,
    # Campos opcionales V2 (si faltan, se derivan determinísticamente del id):
    "especie": "quillay",            # quillay|peumo|boldo|maiten|espino|alamo|sauce|pino|cipres|arrayan|canelo|araucaria
    "tamano": 1.0,                   # float 0.6 .. 1.5
    "copa": "estandar",              # estandar|abierta|columnar|llorona|compacta
    "edad": "maduro",                # joven|maduro|viejo
    "semilla": 12345,                # int >= 0
}
```

- **No superponer árboles:** `mobiliario.gd` renderiza una única malla de árbol por registro (sin duplicar el árbol genérico debajo).
- **Persistencia:** `mundo.gd._guardar_mobiliario()` y `_cargar_extras()` ya usan `.duplicate()`, por lo que los nuevos campos sobreviven al guardado/carga sin cambios estructurales en el formato; solo se recomienda añadir validación de rango/lista blanca en `_cargar_extras()`.

---

## Contrato 5 — Infraestructura eléctrica (`simulation/infrastructure/red_electrica.gd`, U18)

Módulo lógico puro (`extends RefCounted`), sin ninguna dependencia a `Node`, render, UI ni VFX.

### Nuevo modelo de servicio
- **`P11` — Subestación de Distribución** (`tam = Vector2(12, 10)`, `categoria = "servicio"`, `region = "Chile · Energía"`). Implementado en `catalogo_edificios.gd` y `arquitectura.gd` (`_gen_p11`). Diff propuesto para `simulation/urbanismo/ciudad.gd`:
```diff
--- a/simulation/urbanismo/ciudad.gd
+++ b/simulation/urbanismo/ciudad.gd
@@ const MODELOS
+    "P11": ["Subestación Eléctrica", Vector2(12, 10), 1, 0, 2, "Chile · Energía"],
@@ const AREAS
+    "P11": 120,
@@ const CLASES
+    "P11": "Servicio",
```

### Esquema de datos serializable (`red_electrica.exportar()`)

```gdscript
{
    "version": 1,
    "modo_transicion": "legacy_activo",  # "legacy_activo" | "estricto"
    "nodos": [
        {"id": 1, "tipo": "subestacion", "p": Vector2(0, 0), "altura_anclaje": 6.2, "via": -1, "radio_servicio": 140.0, "edificio_id": 15},
        {"id": 2, "tipo": "poste_electrico", "p": Vector2(14, 0), "altura_anclaje": 7.22, "via": 2, "radio_servicio": 36.0, "mob_id": 41},
        {"id": 3, "tipo": "farol", "p": Vector2(28, 0), "altura_anclaje": 5.05, "via": 2, "radio_servicio": 0.0, "mob_id": 42}
    ],
    "cables": [
        {"id": 1, "a_id": 1, "b_id": 2, "auto": true},
        {"id": 2, "a_id": 2, "b_id": 3, "auto": true}
    ]
}
```

### Política de transición para partidas anteriores
- Si una partida cargada no contiene `red_electrica` ni ningún edificio `P11`, el sistema opera en `modo_transicion = "legacy_activo"`: todos los edificios y faroles permanecen energizados para evitar apagones inesperados en barrios antiguos.
- Cuando el jugador construye una subestación `P11` (o cambia explícitamente a modo estricto), la conectividad se calcula por BFS desde los nodos `subestacion`.

### Diff propuesto para `core/persistence/mundo.gd`
- Guardar `red_electrica = c.red_electrica.exportar()` (clave opcional).
- Al cargar, si falta `red_electrica`, inicializar con `modo_transicion = "legacy_activo"`.

---

## Contrato 6 — Colocación múltiple de postes por arrastre (U19)

### API propuesta en `simulation/urbanismo/ciudad.gd`

```gdscript
## Registra varios elementos de mobiliario (y conexiones eléctricas opcionales) en UNA sola
## entrada de historial compatible con Ctrl+Z / Ctrl+Y.
func colocar_lote_mobiliario(items: Array[Dictionary], metadatos := {}) -> Array[int]
# Cada item: {"tipo": String, "p": Vector2, "giro": float, "via": int, "extra": Dictionary}
```

- Mientras no esté integrado en `ciudad.gd`, `ui/urbanismo.gd` valida cada poste del arrastre contra `validar_mobiliario()` y confirma mediante llamadas sucesivas a `colocar_mobiliario()` agrupando la vista previa y evitando colocar sobre calzadas, accesos o intersecciones.

---

## Contrato 7 — Pasos peatonales contextuales y override manual (U08)

### Extensión opcional propuesta en `ciudad.gd`

```gdscript
# Diccionario opcional: nodo (Vector2i) -> { "<via_id>_<signo_hacia>": "auto" | "forzar" | "desactivar" }
var pasos_peatonales := {}

func configurar_paso_peatonal(nodo: Vector2i, via_id: int, signo_hacia: int, modo: String) -> bool
```

- `demarcaciones.gd` consulta `ciudad.pasos_peatonales` si existe; si no existe, aplica el criterio contextual `"auto"` basado en CONASET (continuidad de veredas, intersección real, jerarquía vial, proximidad a escuela/comercio/plaza, espacio disponible y sin duplicados).
- Las líneas de detención **nunca se eliminan** cuando se desactiva un paso de cebra.

---

## Contrato 8 — Integración en `scenes/main/rural.gd` (diff propuesto)

```diff
--- a/scenes/main/rural.gd
+++ b/scenes/main/rural.gd
@@ func actualizar_faros() -> void:
     if editor and editor.is_inside_tree():
-        var nivel_noche := 1.0 if oscuro else 0.0
+        var nivel_noche := clampf((0.24 - (reloj.altura_solar() if not ensayo_luz else (-0.5 if hora==NOCHE else 0.5))) / 0.28, 0.0, 1.0)
+        if hora_temporal >= 0.0:
+            nivel_noche = clampf((0.24 - (-cos(TAU * hora_temporal / 24.0))) / 0.28, 0.0, 1.0)
         editor.fabrica.material.set_shader_parameter("noche",nivel_noche)
-        editor.mobiliario.actualizar_iluminacion(faros or oscuro,camara.foco)
+        editor.mobiliario.actualizar_iluminacion(faros or oscuro,camara.foco,calidad)
+        if editor.mobiliario.has_method("sincronizar_luminarias_edificios"):
+            editor.mobiliario.sincronizar_luminarias_edificios(editor.ciudad)
```

Además, en `ui/urbanismo.gd` se conserva un adaptador local para actualizar faroles de edificios (`P06`, `P07`, `P10`, `P05`) y `nivel_noche` durante pruebas y escenas de laboratorio sin requerir cambios inmediatos en `rural.gd`.
