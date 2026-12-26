# Auditoría Visual y Técnica — Urbanismo V2 (Etapa A0)

## 1. Entorno y metadatos de medición

- **Rama y commit base:** `feat/urbanismo-v2-antigravity` sobre `bdf361bd344d415e46b1b4f98d7bb232a9fa5545`.
- **Worktree:** `C:\Users\eduar\Documents\UNSCRIPTED_Anti_V2`.
- **Motor:** Godot `4.8.stable.official.6b1d9928d`.
- **Renderizador y GPU:** Vulkan `1.4.341` · `Forward+` · `NVIDIA GeForce RTX 3050 Laptop GPU`.
- **Resolución de captura:** ventana `1280 × 720` (SubViewport interno `960 × 540`, escala nearest, calidad `1`).
- **Semilla y escenario:** `37127` (`rural.tscn`), 56 vehículos, 113 815 instancias vegetales iniciales.
- **Script reproducible:** [capturas_urbanismo_v2.gd](file:///c:/Users/eduar/Documents/UNSCRIPTED_Anti_V2/tests/capturas_urbanismo_v2.gd) ejecutado con `-- --fase=antes` (22 PNGs en `captures/urbanismo_v2/antes/`, excluidos de Git).
- **Estado de referencias externas:**
  - `references/` contiene únicamente `.gitkeep` (sin imágenes locales ni ZIP `UNSCRIPTED_02B3_Referencias.zip` presente en este worktree).
  - `../UNSCRIPTED_Libraries` inventariado en solo lectura (18 repositorios; sin modificaciones ni copias directas).
  - Recursos de **Kenney** estrictamente excluidos.

> **Nota sobre captura `16_postes_arrastre_calle.png`:** la vía curva de prueba `v_curva` (`(65, yb-32) -> (125, yb-62)`) fue omitida por `ciudad.trazar()` con aviso `Calzada superpuesta` respecto al circuito rural `vias[0]`. En el encuadre se observa la carretera rural real. Se ajustará el trazado de esa toma al regenerar `--fase=despues` (en A6/A7) para mostrar la colocación por arrastre sobre una curva urbana dedicada.

---

## 2. Matriz de defectos confirmados (U03–U22)

| Bloque | Archivos y líneas clave | Evidencia visual (`captures/urbanismo_v2/antes/`) | Causa raíz confirmada | Etapa | Criterio de aceptación |
|---|---|---|---|---|---|
| **U03** R07 pareada sin garaje | `simulation/urbanismo/catalogo_edificios.gd:103-118,522-523,590-596`; `world/urbanismo/arquitectura.gd:473-490` | `01_r07_cinco_pareadas.png`, `02_r07_puertas_senderos_cercos.png` | `R07` declara `garaje=true`, `ala_garaje=2.6` y plaza en `+3.55`, pero `_gen_r07` no construye ningún garaje (solo una losa gris `CONCRETO_PAD` en línea 487). `o.acceso` apunta al centro `(0,4)` frente al muro cortafuego. | **A1** | `R07` sin garaje ni losa ficticia; 2 puertas reales y 2 senderos independientes alineados por descriptor; 5 pareadas verificadas. |
| **U04** Estacionamiento P10 | `world/urbanismo/arquitectura.gd:1029-1047,1081`; `catalogo_edificios.gd:471-486,570-574` | `03_p10_estacionamiento.png`, `03b_p10_cercano.png` | Carece de entrada/salida clara y carril de maniobra; tope amarillo aislado al centro sin líneas; rótulo `ESTACIONAM.` flotando en medio del asfalto (`z_off=-2.75`, `y=2.52`); caseta y barrera desvinculadas del flujo. | **A3** | Entrada y salida claras, carril interno ≥ 5 m, plazas demarcadas compatibles con vehículos, acceso peatonal, iluminación y anclajes exportados en `CatEdif.descriptor("P10")`. |
| **U08** Pasos peatonales excesivos | `world/urbanismo/demarcaciones.gd:46-89` | `04_intersecciones_cebras.png` | `reconstruir()` pinta paso de cebra en todo brazo con vereda o control, saturando cruces en T y empalmes residenciales tranquilos. | **A2** | Criterios contextuales CONASET (continuidad de veredas, intersección real, jerarquía, proximidad a escuela/comercio/plaza, espacio, sin duplicados, override manual). Líneas de detención preservadas. |
| **U11** Selección y borrado | `ui/urbanismo.gd:563-578,732-761,872-892,1122-1155` | `17_plaza_seleccion_borrado.png` | El modo `Elegir` no selecciona mobiliario/señales/controles; el modo `Demoler` usa `quitar_extra_cerca()` directo sin resaltado por entidad, sin confirmación contextual ni acceso a deshacer/rehacer de extras. | **A5** | Selección visual clara, resaltado, vista previa de borrado, confirmación contextual, feedback de restricciones y respeto al contrato transaccional con Codex. |
| **U12** Cercos y modo magnético | `world/urbanismo/arquitectura.gd:154-182,338,366,397,429,453,470,490,512,537,561,592,617`; `ui/urbanismo.gd:1314-1343` | `01_r07_cinco_pareadas.png`, `02_r07_puertas_senderos_cercos.png` | `_cerco_frente()` dibuja un cerco continuo sin aberturas frente a puertas y accesos vehiculares. En `R07` la reja/murete bloquea ambas puertas. En `R04` línea 429 hay error de signo cuando `lado == -1`. | **A1** | Rejas residenciales con portones peatonales alineados al descriptor; en modo magnético colocadas detrás de la vereda siguiendo ángulo/curva sin invadir peatonal ni accesos. |
| **U13** Árboles seleccionables | `world/urbanismo/mobiliario.gd:38-42,239-266`; `world/vegetation/vivero.gd` | `15_catalogo_arboles.png` | Solo existen 2 mallas (`viv.arbol(2,0)` y `viv.arbol(0,1)`) asignadas por `idx % 2`. No hay selección de especie, tamaño, forma de copa, edad visual ni semilla. | **A5** | 12 especies chilenas/referencia (`quillay`, `peumo`, `boldo`, `maiten`, `espino`, `alamo`, `sauce`, `pino`, `cipres`, `arrayan`, `canelo`, `araucaria`), controles en UI y cero superposición con árbol genérico. |
| **U14** Textura de césped pintado | `rendering/shaders/suelo.gdshader:97-101` | `05_cesped_natural_vs_pintado.png`, `05b_cesped_cercano.png` | El `pid == 6` (`cesped`) usa un verde plano con seno `sin(metros.x * 1.57)`, sin la escala pixel-art `p = floor(metros * 4.6) / 4.6`, ruido `barro`/`matas`/`grano` ni variaciones tonales del prado natural. | **A2** | Césped pintado coherente en textura, ruido, escala, tonalidad y respuesta a luz con el terreno natural, diferenciando jardín cuidado vs vegetación silvestre. |
| **U15** Pintura del terreno | `world/terrain/superficie.gd:17-32`; `rendering/shaders/suelo.gdshader:72-102` | `05b_cesped_cercano.png`, `06_pintura_circular.png` | Textura R8 de 1 m/celda (`filter_nearest`) con IDs discretos produce bordes escalonados en círculos y diagonales. No existe dureza, giro, polígonos ni relleno. | **A2** | Pincel circular/cuadrado suave y duro, tamaño ajustable, ajuste a parcelas/edificios, relleno, polígonos simples, arrastre y borrado mediante máscara de cobertura regional sin mezclar IDs discretos. |
| **U16** Ventanas nocturnas partidas | `rendering/shaders/arquitectura.gdshader:43-53` | `07_ventanas_anochecer.png`, `07b_ventanas_cercano.png` | **Confirmado en `R04` (`07b`):** `hash21(floor(mundo_obj.xz*0.37) + floor(local.xy*0.45))` corta ventanas a mitad en franjas negras y amarillas. Solo un tono cálido; nula iluminación local exterior. | **A4** | Estado coherente por ventana/habitación, cálida/fría/apagada, cortinas/divisiones intencionales, variación determinista por edificio y hora, y luz suave local acotada por distancia/calidad. |
| **U17** Alumbrado público y faroles de plaza | `world/urbanismo/mobiliario.gd:51-59,232-233,267-278,301-318` | `08_alumbrado_calle_residencial.png`, `09_plaza_iluminada_noche.png` | **Confirmado:** (1) Los 4 faroles de `P06` y las torres de `P07`/`P10` no se registran en `_faroles_pos` (se ven apagados en `09`). (2) `OmniLight3D` omnidireccional débil (`energy=1.9`, `range=14`) sin orientación hacia pavimento/vereda. (3) `_faroles_focos` usa `Basis()` identidad en línea 273 ignorando el giro del poste. | **A4** | Pool ampliado con luces dirigidas hacia calzada/vereda, atenuación/alcance/temperatura realistas, apagado diurno, presupuesto por cámara/calidad y registro de faroles integrados en edificios (`P05`, `P06`, `P07`, `P10`). |
| **U18** Electricidad | No existe módulo bajo `simulation/infrastructure/` | `14_red_electrica.png` | Solo existe el poste decorativo `poste_electrico`; no hay subestación `P11`, red lógica, suministro ni cables suspendidos. | **A6** | Módulo lógico puro `simulation/infrastructure/red_electrica.gd` + servicio `P11` + tendido catenario agrupado + autocomexión/manual + modo transición `legacy_activo`. |
| **U19** Colocación múltiple de postes | `ui/urbanismo.gd:797-821,1314-1343` | `16_postes_arrastre_calle.png` | Solo colocación individual por clic. | **A6** | Arrastre continuo con previsualización, intervalo ajustable, seguimiento de rectas/curvas, orientación automática, rechazo de inválidos y lote compatible con deshacer. |
| **U20** Escuela P05 | `world/urbanismo/arquitectura.gd:903-926,1077,1081` | `12_escuela_p05.png`, `12b_escuela_cercano.png` | **Bug grave confirmado:** la losa de cimiento global (`nivel>=2`, techo en `Y=0.36`) entierra por completo la minicancha (`Y=0.13..0.15`), dejando solo dos placas blancas sueltas. El rótulo `ESCUELA` flota en medio del patio chocando con el mástil. Ala lateral sin ventanas ni cerco. | **A3** | Rediseño escolar chileno realista (volúmenes diferenciados, aulas, acceso principal, patio real visible, techumbres, ventanas, cerco con portón, señalética y recreación), preservando ID `P05`. |
| **U21** Plaza de Armas P06 | `world/urbanismo/arquitectura.gd:929-960`; `world/urbanismo/mobiliario.gd:133-139`; `rendering/shaders/arquitectura.gdshader:43-53` | `09_plaza_iluminada_noche.png`, `10_fuente_agua_cercano.png`, `11_banca_cercano.png`, `17_plaza_seleccion_borrado.png` | **Tres bugs graves confirmados:** (1) Agua con `COLOR.a = 0.6` entra en rama vidrio (`tipo==6`) y **brilla amarillo sólido de noche**. (2) Bancas de `P06` son tablas planas sin patas ni respaldo (línea 958). (3) La plaza se trata como edificio sólido completo, bloqueando decoración interna. | **A3 / A5** | Bancas completas con patas/asiento/respaldo; shader de agua dedicado sin emisión nocturna (ondas, profundidad, color, reflejos controlados); zonas públicas editables exportadas en descriptor. |
| **U22** Multicancha P07 | `world/urbanismo/arquitectura.gd:963-983` | `13_multicancha_p07.png`, `13b_multicancha_cercano.png` | **Confirmado:** arcos son bloques blancos sólidos sin travesaño/malla; tableros sin aro ni soporte independiente; sin cerco perimetral ni portón; graderías pisan la línea lateral; faltan áreas, círculo central y llave. | **A3** | Superficie deportiva proporcionada con demarcaciones completas, arcos reales, tableros y aros, cierre de protección con acceso, torres de luz funcionales y margen de seguridad. |

---

## 3. Revisión de discrepancias en todas las viviendas (`R01..R12`)

Revisión exhaustiva de `world/urbanismo/arquitectura.gd` frente a `simulation/urbanismo/catalogo_edificios.gd` y `ciudad.gd`:

| Modelo | Huella | `garaje` | Discrepancia puerta vs `o.acceso` `(0, +tam.y/2)` | Discrepancia garaje vs `x_garaje_local` | Cerco frontal (`_cerco_frente`) |
|---|---|---|---|---|---|
| **R01** | `8×7` | Sí (lat.) | Puerta en `x = -sl * 1.1` (desfasada 1,1 m) | Carport en `±5.55`, catálogo `±4.95` (desfase 0,60 m) | Continuo, **sin portón peatonal** |
| **R02** | `11×9` | Sí (lat.) | Puerta en `x = sl * 0.4` | Carport en `±7.05`, catálogo `±6.30` (desfase 0,75 m) | Continuo, **sin portón peatonal** |
| **R03** | `14×10` | Sí (int.) | Puerta en `x = -sl * 2.9` (desfasada 2,9 m) | Coincide (`±4.90`) | Continuo, **sin portón peatonal** |
| **R04** | `17×11` | Sí (int.) | Puerta en `x = -sl * 3.5` (desfasada 3,5 m) | Coincide (`±6.20`) | Continuo, **sin portón** + **bug de signo con `lado == -1`** en línea 429 (`+12.3 m`) |
| **R05** | `13×9` | Sí (lat.) | Puerta centrada pero retraída (`z - 1.1`) | Carport en `±8.05`, catálogo `±7.30` (desfase 0,75 m) | Continuo, **sin portón peatonal** |
| **R06** | `7×7` | Sí (lat.) | Puerta en `x = -sl * 1.1` (desfasada 1,1 m) | Carport en `±5.05`, catálogo `±4.45` (desfase 0,60 m) | Continuo, **sin portón peatonal** |
| **R07** | `10×8` | **No (corregir)** | 2 puertas reales en `x = ±1.95`; `o.acceso` apunta al muro cortafuego central | **Garaje inexistente** (solo losa gris ficticia en `+3.55`) | Continuo, **bloquea ambas puertas y la losa** |
| **R08** | `12×9` | Sí (int.) | Puerta en `x = -sl * 2.9` (desfasada 2,9 m) | Coincide (`±4.20`) | Continuo, **sin portón peatonal** |
| **R09** | `15×10` | Sí (int.) | Puerta en `x = -sl * 3.5` (desfasada 3,5 m) | Coincide (`±5.40`) | Continuo, **sin portón peatonal** |
| **R10** | `16×10` | Sí (lat.) | Puerta en `x = -sl * 1.2`, `z = 4.5` | Carport en `±9.55`, catálogo `±8.80` (desfase 0,75 m) | Continuo, **sin portón peatonal** |
| **R11** | `13×10` | Sí (int.) | Puerta en `x = -sl * 1.9` | Coincide (`±4.60`) | Continuo, **sin portón peatonal** |
| **R12** | `16×9` | Sí (int.) | Puerta en `x = -sl * 5.0` (desfasada 5,0 m) | Coincide (`±5.60`) | Seto vivo continuo, **sin abertura** |

**Conclusión A1:** además de corregir `R07` por completo, en **A1** se unificarán las coordenadas de puertas y garajes en `CatEdif.descriptor()` y se dotará a `_cerco_frente()` de aberturas/portones peatonales en todas las viviendas `R01..R12`, corrigiendo el error de signo de `R04` y los desfases de `x_garaje_local` en `R01`, `R02`, `R05`, `R06` y `R10`.

---

## 4. Hallazgos secundarios detectados durante la inspección visual

- En `02_r07_puertas_senderos_cercos.png` un poste `farol` colocado por `equipar_via` quedó dentro de la franja visual frente al cerco de una R07 (relacionado con `dist_acera` y la posición del cerco/límite de propiedad).
- En `09_plaza_iluminada_noche.png` la iluminación de la calle frente a la plaza es mucho más débil que la de los faros de los vehículos; la plaza permanece casi en penumbra salvo por el brillo anómalo del agua.
- En `10_fuente_agua_cercano.png` el árbol urbano y el árbol de la plaza se integran bien con la estética pixel-art 3D y la interfaz glassmorphism de `17_plaza_seleccion_borrado.png` se conserva nítida y coherente.

---

## 5. Resumen de cierre (A1–A7 · antes vs después)

| Etapa | Commit | Bloques resueltos | Evidencia principal (`captures/urbanismo_v2/despues/`) | Estado |
|---|---|---|---|---|
| **A0** | `94e9c52` | Auditoría, baseline y contratos Codex | `antes/` (22 PNGs) + `CONTRATOS_URBANISMO_V2.md` | Cerrado |
| **A1** | `f2bd3df` | **U03**, **U12** (`R07` sin garaje, descriptor común, portones, rejas magnéticas) | `01`, `02` | Cerrado y verificado |
| **A2** | `6da8386` | **U14**, **U15**, **U08** (césped natural, doble textura `1024×1024`, cebras CONASET) | `04`, `05`, `05b`, `06` | Cerrado y verificado |
| **A3** | `5656c2b` | **U20**, **U04**, **U21**, **U22** (`P05`, `P10`, `P06` + `agua.gdshader` + bancas, `P07`) | `03`, `03b`, `10`, `11`, `12`, `12b`, `13`, `13b` | Cerrado y verificado |
| **A4** | `ae3ede6` | **U16**, **U17** (ventanas por vano + `hora_solar`, pool 36 `SpotLight3D` + 12 `OmniLight3D`) | `07`, `07b`, `08`, `09` | Cerrado y verificado |
| **A5** | `37dd41e` | **U13**, **U11** (12 especies en `Vivero` + selección/confirmación/undo UI) | `15`, `17` | Cerrado y verificado |
| **A6** | `3a8f268` | **U18**, **U19** (`red_electrica.gd`, `P11`, cables catenarios, arrastre de postes) | `14`, `16` | Cerrado y verificado |
| **A7** | *(este commit)* | Barrido final `despues/`, 155 miniaturas `PreviewLab`, regresión y docs | `despues/` (22 PNGs) + `ui/previews/` | Cerrado y verificado |

**Bloqueos / pendientes de integración con Codex:** los adaptadores locales en `ui/urbanismo.gd` permiten probar y validar todas las mejoras dentro del juego; falta únicamente que Codex incorpore los diffs propuestos en `CONTRATOS_URBANISMO_V2.md` para `ciudad.gd`, `mundo.gd` y `rural.gd` (registro nativo y persistencia de `P11`, `pavimentos_trazos`, `red_electrica`, `colocar_lote_mobiliario`, `seleccionar_entidad`/`eliminar_entidad`, `pasos_peatonales` y zonas editables de `P06`).
