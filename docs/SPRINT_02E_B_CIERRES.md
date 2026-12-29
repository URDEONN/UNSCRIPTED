# Sprint 02E-B — Constructor interactivo de cierres

Rama: `feat/02e-b-constructor-cierres` (worktree `UNSCRIPTED_02E_Cierres`,
base `948da87` = `origin/integration/02d-general`).

Convierte el sistema modular de cierres del Sprint 02D en una herramienta
jugable, editable y persistente: catálogo chileno de 27 elementos,
adaptación al terreno real, constructor por arrastre, cercado de parcelas,
accesos funcionales, panel propio e historial.

## Arquitectura

| Archivo | Rol |
|---|---|
| `world/urbanismo/cierres/cierres_modulares.gd` | Motor: `planificar()`, `trazar()`, `malla()`; 14 estilos; terreno_fn; aberturas; perímetros. |
| `world/urbanismo/cierres/catalogo.gd` | Catálogo de 27 elementos en 6 familias con opciones por pieza. |
| `world/urbanismo/cierres/terreno_cierres.gd` | Muestreo/densificado del terreno y 4 modos de adaptación (B3). |
| `world/urbanismo/cierres/puerta.gd` | Puertas y portones funcionales con bisagras/corredera (B6). |
| `world/urbanismo/cierres/controlador.gd` | Constructor: entrada, preview, validación, historial, parcelas, persistencia (B4/B5/B8). |
| `ui/02e_cierres/panel.gd` + `miniaturas.gd` | Panel glassmorphism con miniaturas procedurales reales (B7). |
| `scenes/02e_cierres/ConstructorCierres.tscn` | Escena de integración: instancia `rural.tscn` y activa la herramienta en runtime. |
| `tests/02e_cierres/check.gd` | 100+ comprobaciones headless. |
| `tests/02e_cierres/rendimiento.gd` | Métricas de generación 10–1000 m. |
| `tests/02e_cierres/capturas.gd` | 9 capturas PNG en `captures/02e_cierres/`. |

## Contrato de integración (B8)

```gdscript
var ctrl := preload("res://world/urbanismo/cierres/controlador.gd").new()
add_child(ctrl)
ctrl.activar({
    "juego": juego,            # Node raíz (opcional si se dan mundo/camara)
    "mundo": mundo,            # Node3D/SubViewport destino de la geometría
    "camara": camara,          # Camera3D para proyectar el ratón
    "terreno": mapa,           # Comarca (altura(x,z)), Callable o null
    "ciudad": ciudad,          # opcional
    "proveedor_parcelas": fn,  # Callable() -> Array[{id,p,tam,giro,acceso/accesos}]
    "proveedor_obstaculos": fn,# Callable() -> Array[{centro,tam,giro}]
    "proveedor_cierres": fn,   # Callable() -> Array de polilíneas existentes
    "interfaz": control,       # padre del panel (por defecto juego.interfaz)
    "material": material,      # Material de las mallas (fabrica.material)
    "ruta_guardado": "user://02e_cierres/",
})
```

Señales: `estado_cambiado`, `construccion_confirmada(datos)`,
`seleccion_cambiada(datos)`, `cancelacion_solicitada`.

Persistencia: `exportar_estado()` / `importar_estado()` / `guardar()` /
`cargar()` con `version`, `id="cierres_02e"`, cierres (id, item, puntos,
opciones serializadas — colores como `$color`, Callables omitidos) y
accesos con estado. Ruta de pruebas: `user://02e_cierres/` (el lanzador
usa `user://02e_cierres_test/` y `user://02e_cierres_demo/`).

Colisiones para vehículos: `colisiones_solidas()` devuelve cajas
`{centro, tam, dir, giro, alto, tipo}` por tramo y por puerta/portón
(cerrados; `null` cuando la hoja está abierta >85%). Adaptador listo para
`conduccion.gd`/`transito.gd` sin modificarlos.

## Controles

- **F9**: alternar constructor (en la escena de integración).
- Clic izquierdo: iniciar/confirmar punto; arrastrar: tramo en línea.
- Movimiento: previsualización fantasma (verde válida / roja con errores).
- Doble clic o Enter: finalizar. Esc: cancelar. Clic derecho: retroceder punto / cancelar.
- Suprimir: eliminar selección. Ctrl+Z / Ctrl+Y: deshacer/rehacer.
- R: rotar selección 15°. V: ajuste a cuadrícula 0.5 m.

Modos de trazado: línea, polilínea, rectángulo, perímetro cerrado, curva,
cercar parcela (clic sobre parcela), seleccionar, colocar puerta/portón.

## Adaptación al terreno (B3)

`Terreno.preparar(puntos, estilo, opciones, altura_fn)` devuelve puntos 3D
densificados + opciones + reporte (pendiente máx, desnivel, celdas a
nivelar). Modos:

- `plano`: conserva la Y entregada por el llamador.
- `pendiente`: Y = terreno real en cada muestra; pilares verticales y
  largueros inclinados.
- `escalonado` (panderetas): placas apiladas sobre el mínimo de terreno
  bajo cada luz; `postes_altura` corona cada pilar al módulo adyacente más
  alto; faldas de apoyo donde el terreno supera la base.
- `nivelacion`: sube la línea de diseño sobre los lomos cercanos,
  `apoyo=true` dibuja faldas de contención y `malla_nivelacion()` genera la
  previsualización translúcida de lo que habría que rellenar.

**Integración pendiente documentada**: el aplanado real del terreno
requeriría un adaptador hacia `world/urbanismo/obras.gd` (capas de altura
por vértice). Este sprint usa la alternativa autorizada: apoyos/zócalos +
reporte, sin tocar el generador central del terreno.

## Cercar viviendas y parcelas (B5)

`cercar_parcela(parcela, opciones)` acepta `{id, p, tam, giro, acceso,
accesos}` (contrato en metros, Vector3, Y vertical, coordenadas globales).
`ciudad.gd` ya expone `p/tam/giro/acceso` en `objetos`; la escena de
integración los entrega vía `proveedor_parcelas` sin modificar archivos
compartidos. Opciones: `lados` (frente/laterales/fondo), `distancia`
interior al límite, `item`, `accesos` (los puntos `acceso`/`accesos` se
convierten en vanos peatonales/vehiculares). `_tramo_libre` evita duplicar
tramos sobre cierres existentes (propios o del proveedor).

Sustitución de cierres procedurales 02D (los `_cerco_frente` de
`arquitectura.gd`): requiere que el generador exponga los tramos del cerco
como datos consultables; queda como integración pendiente — el adaptador
`proveedor_cierres` ya acepta polilíneas ajenas para la validación.

## Pruebas y métricas

- `tests/02e_cierres/check.gd`: **0 fallos** — catálogo (27 elementos, 6
  familias), 14 estilos en plano/pendiente, determinismo por semilla,
  perímetro cerrado con 4 esquinas, modos de terreno, puertas,
  controlador completo (crear, deshacer/rehacer, eliminar, cercar parcela,
  colocar puerta, colisiones, guardar/cargar roundtrip).
- `tests/02e_cierres/rendimiento.gd` (Ryzen 5 7535HS, RTX 3050, Godot
  4.8 Forward+): generación de malla por tramo de 10/100/500/1000 m con 4
  estilos representativos — **10 m: 10 ms · 100 m: 59 ms · 500 m: 288 ms ·
  1000 m: 613 ms** (~680 mil vértices totales en el peor caso). Sin nodos
  por pieza: cada cierre es un único `MeshInstance3D` + malla combinada.
- Capturas: `captures/02e_cierres/` (9 PNG 1600×900, verificados no
  uniformes) y galería autónoma `docs/galeria_02e_cierres.html` con imágenes
  en Base64 validadas como PNG decodificables.

## Comandos

```powershell
cd C:\Users\eduar\Documents\UNSCRIPTED_02E_Cierres

# Jugar con el constructor activo (F9 alterna)
.\tools\Probar-02E-Cierres.ps1 Constructor

# Solo abrir la escena (constructor apagado)
.\tools\Probar-02E-Cierres.ps1 Pendientes

# Validación headless completa
.\tools\Probar-02E-Cierres.ps1 Validar

# Regenerar capturas y galería
.\tools\Probar-02E-Cierres.ps1 CapTuras
python tools\galeria_02e_cierres.py
```

## Limitaciones reales

- No pude inspeccionar los PNG visualmente; la verificación es estructural
  (mallas no vacías, determinismo, mapeo de vértices, recuento de colores).
- La curva es una polilínea densificada (sin splines); suficiente para el
  trazado pero no interpola tangentes suaves.
- Las puertas no colisionan con peatones (no existe sistema de peatones);
  la colisión está expuesta vía `colision()`/`colisiones_solidas()`.
- La apertura automática por NPCs/vehículos queda como API pública
  (`abrir()/cerrar()/alternar()` + señal `estado_cambiado`), sin tocar
  `transito.gd`/`conduccion.gd`.
- Edición fina de puntos (arrastrar vértice existente) está cubierta por
  mover/rotar/eliminar a nivel de cierre completo; mover puntos sueltos
  de una polilínea queda como mejora futura.
- Mientras el constructor está activo consume los clics del mundo (el
  editor urbano y la selección de vehículos quedan en pausa); se
  desactiva con F9 o el botón ✕.
