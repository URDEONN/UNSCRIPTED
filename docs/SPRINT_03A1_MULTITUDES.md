# UNSCRIPTED — Sprint 03A.1: Multitudes, Integración Visual Humana y Barrio Real

## 1. Resumen ejecutivo

Este sprint integra en una rama experimental independiente (`feat/03a1-multitudes-barrio-real`) la infraestructura de navegación peatonal del **Sprint 03A** (`3314250269d7194456cf675ac13df7f097415d47`) y los personajes tridimensionales **Humanos V1** de Devin del **Sprint 03B** (`538a1e2c4b7b1c6d4f3e948a9deea3d4e356764c`) sobre la base común `integration/02e4-general` (`09be4c7147f1db0e7d5a79efd8228b030e05192d`).

Mediante el comando único `.\tools\Probar-03A1.ps1 -Modo Barrio`, el usuario abre el **Barrio REAL completo de UNSCRIPTED** (`res://scenes/main/rural.tscn` con `barrio-02c`), conservando intactos su terreno, vegetación, asfalto, veredas, pasos de cebra, semáforos, viviendas procedurales y personalizadas, cercos, portones, vehículos reales circulando, conducción en tercera persona, iluminación, ciclo día/noche, cámara, menú de construcción (`B`) y persistencia, ahora poblado con **50 Humanos V1** caminando, evitando colisiones, esperando en pasos de cebra con cesión vehicular IA, usando paraderos y desplazándose entre viviendas.

---

## 2. Auditoría independiente y correcciones sobre Humanos V1 (Devin)

### 2.1 Defectos reales reproducidos y corregidos (commit aislado `bb4592a`)
1. **Bug crítico de orientación en `humano_v1.gd::_actualizar_orientacion(delta)`**:
   - **Reproducción**: antes del parche, `tests/multitudes/test_orientacion_humanos_v1.gd` falló **12/13 pruebas** (`dir[4]=(0,0,1)` terminaba girado 90° lateral, giros de 180° terminaban caminando de espaldas `dot = -1.0`, trayectoria circular `min_dot = -1.0` y padre rotado `dot = 0.0`).
   - **Causa raíz**: la línea 169 proyectaba `_direccion` usando `_visual.global_transform.basis.inverse()`, que ya contenía `_yaw_actual`, restando el propio giro cada cuadro y haciendo converger el personaje a la mitad del ángulo o en sentido inverso.
   - **Corrección**: convertir `_direccion` con `global_transform.basis.inverse()` (nodo raíz `self`), proyectar en XZ y preservar `_yaw_actual` + pose inicial dentro de `_construir()` al cambiar de LOD.
   - **Verificación post-parche**: `TEST_ORIENTACION_HUMANOS_V1 fallos=0` (`dot = 1.000`, `osc = 0.0000` en las 8 direcciones, giros 90°/180°, trayectoria circular `min_dot = 0.990` y padre rotado `dot = 1.000`).
2. **Cabeza flotante en H05 (`malla_humano.gd::_cuello`)**:
   - El cilindro del cuello se extruía hacia `-Y` (`Vector3(0, -1, 0)`) hacia adentro del pecho en lugar de subir hacia la cabeza (`Vector3(0, 1, 0)`), dejando un hueco de aire visible bajo la barbilla en H05 (polera sin cuello alto). Corregido extruyendo hacia `+Y`.
3. **Cabello como banda con coronilla descubierta (`malla_humano.gd::_capa_pelo`)**:
   - La losa superior del pelo se colocaba a `y + ch * frac` (`0.55..0.78`), por debajo del tope del cráneo (`y + ch`), dejando piel visible arriba. Elevada a `y + ch * maxf(0.96, frac + 0.25)` cubriendo completamente la coronilla.
4. **Pies flotando ~16 cm sobre el suelo (`esqueleto_humano.gd`)**:
   - Las articulaciones `pie_izq`/`pie_der` estaban a `0.105 * H` (`~0.18 m`), haciendo flotar la suela sobre la vereda. Ajustadas a `0.024 * H` con `pant_len = 0.262 * H` para apoyar las suelas sobre `Y = 0.0`.
5. **Pantorrillas afiladas con salto en rodilla (`malla_humano.gd::_pantorrillas`)**:
   - Reemplazado el perfil `_gemelo` que se estrechaba abruptamente en rodilla y tobillo por un cilindro ahusado continuo (`_limb`) que conecta muslo y calzado sin huecos.

### 2.2 Evaluación visual crítica por arquetipo (post-corrección)
- **H01 (Estudiante, 1.74 m)**: polerón burdeos, capucha, tirantes frontales, mochila negra y zapatillas blancas muy legibles a distancia isométrica y primer plano; buena proporción y silueta.
- **H02 (Mujer joven, 1.65 m)**: cabello castaño recogido, chaqueta azul, pantalón verde y bolso beige claramente distinguibles; contextura más esbelta coherente.
- **H03 (Trabajador, 1.78 m)**: contextura robusta, chaleco reflectante naranja con banda clara, barba corta, gorro y botas de trabajo muy reconocibles desde la cámara aérea.
- **H04 (Adulta mayor, 1.58 m)**: menor estatura, cabello gris recogido, chaleco lila, bolsa de compras y velocidad individual más pausada (`0.75–1.12 m/s`).
- **H05 (Joven alto, 1.85 m)**: tras corregir el cuello y el cabello, presenta silueta alta y estilizada con polera verde, pantalón beige y zapatillas oscuras sin desconexiones.
- **LOD2**: al ser malla estática fusionada sin huesos, es aceptable cuando la cámara ortográfica está alejada (`size > 82`), mientras que en vistas cercanas y medias (`size <= 82`) el gestor mantiene LOD0/LOD1 animados.

---

## 3. Arquitectura de integración (sin modificar archivos compartidos)

- **`scenes/laboratories/multitudes/BarrioMultitudes.tscn` + `barrio_multitudes.gd`**: envoltorio que instancia `res://scenes/main/rural.tscn` real con `barrio = true` e `integracion = true` (`barrio-02c`), acoplando `IntegradorMultitudes` y `PanelMultitudes` sin modificar `rural.gd`, `rural.tscn`, `transito.gd` ni `desvio.gd`.
- **`simulation/peatones/integrador_multitudes.gd`**: vincula `NavegacionPeatonal`, `GestorMultitudes`, `AdaptadorTraficoPeatonal` y `VisualizadorPeatonal` al mundo real; escucha `ciudad.cambio`, `ciudad.acera_modificada` y `constructor_cierres.colisiones_cambiadas` con debounce (0.20 s) y reconexión limpia ante recargas de partida.
- **`simulation/peatones/gestor_multitudes.gd`**: controla población (`0..500`, inicial `50`, semilla `37127`), proveedor reemplazable para futura integración 02F (Codex), aceleración/desaceleración, giro suavizado, desplazamiento lateral en vereda, adaptación a curvas/pendientes, reservas de paraderos/asientos y LOD consciente de cámara ortográfica (`size`) + distancia perspectiva con histéresis.
- **`simulation/peatones/evitacion_local.gd`**: evitación local O(n) con rejilla espacial (celda 3.5 m); preferencia consistente por la derecha frente a frente, adelantamientos, filas ante cruces y restricción estricta de nunca empujar peatones a la calzada ni a muros.
- **`simulation/peatones/cola_rutas.gd`**: cola incremental con presupuesto de `3.0 ms/cuadro`, prioridades (`ALTA`/`NORMAL`/`BAJA`), deduplicación por agente y caché invalidada por revisión.
- **`simulation/peatones/adaptador_trafico_peatonal.gd`**: lectura real de `Transito` (`flota`, `libres`, `pose(v)`), detección del vehículo conducido por el jugador sin alterar su control, sincronización de `ControlTrafico` y cesión progresiva de vehículos IA ante peatones cruzando/esperando mediante `v.limite_manual` y `v.velocidad`.
- **`rendering/diagnostico_peatonal/panel_multitudes.gd`**: panel técnico gris oscuro translúcido oculto por defecto (`P`), con controles libres que respetan `B`, `F`, `G`, `C`, `F1..F9`.

---

## 4. Controles del Barrio Real con Multitudes

| Tecla | Acción |
|---|---|
| `P` | Mostrar / ocultar panel técnico de multitudes |
| `H` | Alternar Humanos V1 reales / cápsulas de diagnóstico |
| `L` | Mostrar / ocultar overlay de red peatonal y rutas |
| `K` | Pausar / reanudar solo los peatones |
| `N` | Seguir siguiente peatón / liberar seguimiento |
| `B`, `F`, `G`, `C`, `WASD`, `Q/E`, `F1..F9` | Controles originales de UNSCRIPTED intactos |

---

## 5. Resultados de rendimiento gráfico real (GPU Forward+)

Entorno medido: **Windows · Godot `4.8-stable` · Renderer `forward_plus` · GPU `NVIDIA GeForce RTX 3050 Laptop GPU` · Ventana `1280×720` · VSync desactivado · Cámara ortográfica fija `size = 62.0` · Tráfico real activo (56 vehículos)**.

| Escenario | Humanos | FPS medio | Frame (ms) | p95 (ms) | p99 (ms) | Draw Calls | Prims (k) | Nodos | Paso sim (ms) | Memoria (MiB) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A. Sin peatones | 0 | **314.2** | 3.18 | 4.30 | 5.00 | 1262 | 1565.7 | 5733 | 0.01 | 282.6 |
| B. 25 humanos | 25 | **190.0** | 5.26 | 6.54 | 7.02 | 1310 | 1593.5 | 5858 | 1.35 | 286.8 |
| C. 50 humanos | 50 | **136.2** | 7.34 | 8.81 | 9.51 | 1327 | 1604.2 | 5983 | 2.80 | 288.1 |
| D. 100 humanos | 100 | **100.1** | 9.99 | 11.30 | 11.78 | 1414 | 1663.8 | 6233 | 5.00 | 293.5 |
| E. 250 humanos | 250 | **46.0** | 21.74 | 25.61 | 26.58 | 1629 | 1799.4 | 6983 | 14.77 | 310.9 |
| F. 500 humanos | 500 | **27.2** | 36.76 | 42.28 | 43.70 | 1937 | 1993.3 | 8233 | 25.83 | 334.5 |

- El objetivo deseable de **≥ 60 FPS con 50 ciudadanos y tráfico real** se supera holgadamente (**136.2 FPS** reales en RTX 3050 Laptop, y **100.1 FPS** con 100 ciudadanos).
- En **M27 (estrés 500 solicitudes simultáneas)** con presupuesto `3.0 ms/cuadro`: 500/500 resueltas en 261 cuadros (`1456.2 ms` totales, peor cuadro `7.53 ms`, `p95 = 6.35 ms`, `p99 = 7.37 ms`).

---

## 6. Validaciones ejecutadas y resultados

- `.\tools\Diagnostico.ps1`: OK (Godot `4.8.stable.official.6b1d9928d`).
- `.\tools\Validar-Proyecto.ps1 -Grafica`: `Importacion OK`, `SCRIPTS 328 FALLOS 0`, `RURAL_TEST_OK`, `VALIDACION_OK`.
- `.\tools\Probar-02E-Vial.ps1 -Modo Validar`: `02E_VIAL_GEOMETRIA_FALLOS=0`, `GESTOR_02E_OK`, `INTEGRACION_02E4 fallos=0`.
- `.\tools\Probar-HumanosV1.ps1 -Modo Validar`: `CHECK_03B_FALLOS=0 OK=32`, `BARRIO_03B_FALLOS=0 OK=6`, `BENCH_03B_FALLOS=0`.
- `.\tools\Probar-Peatones.ps1 -Modo Validar`: **20/20 PASS** (`P01..P20`).
- `.\tools\Probar-03A1.ps1 -Modo Validar`: orientación `fallos=0`, regresión `P01..P20` (`20/20 PASS`) y aceptación `M01..M32` (`32/32 PASS`).

---

## 7. Capturas reales y galería offline

Generadas en `captures/03a1_multitudes/` (excluidas de Git) con galería offline `captures/03a1_multitudes/galeria.html`:
`01_barrio_panoramica.png`, `02_barrio_50_humanos.png`, `03_peatones_vereda.png`, `04_cruce_con_vehiculos.png`, `05_paradero_ocupado.png`, `06_acceso_vivienda.png`, `07_multitud.png`, `08_conduccion_peatones.png`, `09_barrio_nocturno.png`, `10_humanos_primer_plano.png`, `11_comparacion_lod.png`, `12_panel_diagnostico.png`, `13_barrio_sin_diagnostico.png`, `14_cinco_arquetipos.png`.

---

## 8. Comandos PowerShell 5.1

```powershell
.\tools\Probar-03A1.ps1 -Modo Barrio
.\tools\Probar-03A1.ps1 -Modo Barrio -Poblacion 25
.\tools\Probar-03A1.ps1 -Modo Barrio -Poblacion 50
.\tools\Probar-03A1.ps1 -Modo Barrio -Poblacion 100
.\tools\Probar-03A1.ps1 -Modo Barrio -Poblacion 250
.\tools\Probar-03A1.ps1 -Modo Barrio -Poblacion 500
.\tools\Probar-03A1.ps1 -Modo Laboratorio
.\tools\Probar-03A1.ps1 -Modo Humanos
.\tools\Probar-03A1.ps1 -Modo Validar
.\tools\Probar-03A1.ps1 -Modo Benchmark
.\tools\Probar-03A1.ps1 -Modo Capturas
.\tools\Probar-03A1.ps1 -Modo Galeria
```

---

## 9. Cambios compartidos / revisión futura con Codex (02F)

- **Ningún archivo de `scenes/main/`, `simulation/vehicles/`, `simulation/urbanismo/`, `core/persistence/` ni `project.godot` fue modificado** en esta rama experimental; toda la integración opera por composición externa (`BarrioMultitudes.tscn` + `IntegradorMultitudes` + `AdaptadorTraficoPeatonal`).
- **Para futura unificación con Codex (`02F`)**:
  1. Conectar `gestor.proveedor_ciudadanos` al registro definitivo de habitantes de 02F para sustituir la población temporal de demostración sin cambiar navegación ni renderizado.
  2. Trasladar las correcciones aisladas del commit `bb4592a` (`humano_v1.gd`, `esqueleto_humano.gd`, `malla_humano.gd`) hacia la rama definitiva de Humanos V1.
  3. Evaluar si la cesión vehicular de `AdaptadorTraficoPeatonal` se integra nativamente dentro de `Desvio` una vez estabilizada la rama 02F.
