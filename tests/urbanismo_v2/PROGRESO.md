# Urbanismo V2 · 26 de diciembre · fix/urbanismo-v2-codex

C3 recuperado por el usuario y validado con Godot 4.8 estable. Antes de C4 pasaron validacion_reservas_4c2 (254 vehículos, 53 reinserciones), urbanismo_integral_escenarios y demanda 02B.2 (56 vehículos, 120 s, 60 km/h, semilla 37127, 0 contactos, 0 saltos, 20 retornos).

C4–C6 implementados. R07 comparte plazas por lado y estación, P10 lee el descriptor o usa la demarcación anterior. Se conserva formato 4 con agenda y transporte opcionales. Los buses enlazan dos paraderos por recorrido y los taxis aceptan pedidos por edificio. El paradero usa propiedades taxi, linea, frecuencia y detencion. C7 limita consultas de accesos por sector, reutiliza perfiles y ordena solo decisiones vencidas.

Pasaron curvas, huellas, prioridad, edición, accesos, ciclo y servicios en tests/urbanismo_v2. Ciclo verificó 11 hogares y 3 fases de carga. Servicios comprobó dos detenciones físicas de 8 segundos y despacho de taxi. Pendiente consolidar perfil y regresiones largas finales, verificar P10 con el catálogo visual integrado y realizar las pruebas manuales del usuario. Sin integración con otras ramas.

## Registro anterior

# Punto de reanudación · rama fix/urbanismo-v2-codex

Base común bdf361b. C0–C3 en curso. No integrar sin autorización y los commits finales de los otros equipos. No se modificaron los recursos visuales ni el catálogo. Las pruebas se ejecutaron con Godot 4.8 estable en Windows.

## Cambios y límites

* C0 publicó CONTRATOS.md. Al leer después la propuesta de Antigravity se incorporaron los nombres descriptor, seleccionar_entidad, validar_eliminacion, eliminar_entidad, colocar_lote_mobiliario y pavimentos_trazos. El adaptador actual acepta huella_solida y zonas_mobiliario. La clave serializada red_electrica conserva nodos y cables. El cálculo y enlace con el módulo externo siguen pendientes.
* C1 usa huellas orientadas, índice espacial, corredor y titular de plaza. El guardado captura la curva y la fase. Falta verificar ida y vuelta de las tres fases con el mundo completo.
* C2 evalúa las señales antes de ordenar solicitudes. El escenario con 56 vehículos, 60 km/h, semilla 37127 y 120 s de demanda en estres_02b2.gd registró 19 contactos en la base. Una pasada de desarrollo llegó a 0 contactos, 0 saltos y 20 retornos. Repetir después del último ajuste rural.
* C3 añade validación espacial y operaciones de historial. La cuadrícula de pavimento permanece activa. Falta comprobar el consumo gráfico de trazos, el descriptor final y el borrado desde UI.

## Comprobaciones y próximo paso

Pasaron durante el desarrollo huellas.gd, prioridad.gd y edicion.gd de esta carpeta, empate_02b2, maniobra_02b2, red_urbana, red_02b, seguridad_02b, mutaciones_02b2, recuperacion_trafico_4c3 e integracion_demanda_4d. Son ejecuciones de revisiones intermedias. No constituyen la validación final.

Revisar validacion_reservas_4c2.gd con la flota mixta de 254 unidades y urbanismo_integral_escenarios.gd tras el ajuste de PARE. La última prueba de alta densidad falló por bloqueo interno tras 300 s, con 107 activos, 147 en reserva y 27 reinserciones. El ajuste de la trayectoria utiliza hasta 0,85 m adicionales en la travesía. Comprobar el ancho real y la continuidad de curvas antes de aprobarlo.

Continúan pendientes C4 (R07 exterior compartido y P10 con los accesos de Antigravity), C5 (agenda con reloj del mundo), C6 (buses y taxis) y C7 (compatibilidad, medición y validación gráfica y manual). Para comparar, repetir perfil_02b.gd sin VSync a 1920×1080, interna 960×540, calidad 1 y semilla 37127. En la RTX 3050 Laptop la base de integración registró 124 FPS, p95 9,27 ms, p99 9,46 ms y 281 MiB de memoria estática. No publicar el juego.
