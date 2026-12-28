extends RefCounted
## Las vistas de cámara y luz comparten la simulación en curso. Antes de
## modificar demanda, velocidad o semilla, se intercambia por una copia.
var mantenido := false
var aplicado := false
var inicial := {}
var original := {}
var camara := {}
var cambios := false
var anterior := 2
var seleccion := -1
var movimiento := Vector2.ZERO

func iniciar(j: Node) -> void:
	if mantenido:
		if original.is_empty():
			cambios = j.menu.cambios
		j.camara.arrastrando = false
		return
	inicial = j.ajustes()
	camara = j.menu.almacen.mundo.extraer(j.camara,j.menu.almacen.mundo.CAMARA)
	movimiento = j.camara.velocidad
	cambios = j.menu.cambios
	anterior = j.anterior
	seleccion = j.editor.seleccion
	j.camara.arrastrando = false

func aplicar(j: Node,v: Dictionary) -> void:
	aplicado = false
	var demanda: bool = v.densidad_transito!=j.densidad_transito if j.mapa.lineal else v.cantidad!=j.cantidad
	if original.is_empty() and (demanda or v.escenario!=int(j.mapa.lineal) or v.semilla!=j.semilla or v.kmh!=j.kmh):
		var contrato = j.menu.almacen.mundo
		var datos: Dictionary = contrato.capturar(j,j.menu.id,j.menu.nombre if j.menu.nombre else "Comarca",j.menu.creado)
		var copia: Dictionary = contrato.preparar(datos)
		if copia.is_empty():
			j.lab.mensaje.text = "No se pudo aislar la comparación."
			return
		original = {datos=datos,ciudad=j.editor.ciudad,trafico=j.trafico,obras=j.editor.obras,reloj=j.reloj}
		# Una copia de ciudad conserva las obras de la partida aun a velocidad ×5.
		j.reloj = j.Reloj.new()
		j.reloj.segundos = original.reloj.segundos
		j.reloj.factor = original.reloj.factor
		# La copia debe aceptar construcciones y seguir mostrando las etapas al cerrar F8.
		if v.escenario==int(j.mapa.lineal) and v.semilla==j.semilla:
			j.generar(copia)
	j.aplicar(v)
	j.menu.cambios = cambios
	aplicado = true

func restaurar(j: Node) -> void:
	mantenido = false
	if inicial.is_empty():
		return
	if not original.is_empty():
		j.reloj = original.reloj
		j.camara.seguimiento = -1
		j.tiempo = original.datos.mundo.tiempo
		j.kmh = inicial.kmh
		j.cantidad = inicial.cantidad
		j.densidad_transito = inicial.densidad_transito
		j.semilla = inicial.semilla
		j.generar(original)
		j.modo_faros = inicial.faros
		j.hora_guardada = original.datos.mundo.hora
		original = {}
	var plantar: bool = j.calidad!=inicial.calidad or j.densidad!=Vector3(inicial.arboles,inicial.pasto,inicial.flores)
	j.densidad = Vector3(inicial.arboles,inicial.pasto,inicial.flores)
	for k: String in ["preset","hora","calidad","viento","saturacion","contraste"]:
		j.set(k,inicial[k])
	j.sombras = bool(inicial.sombras)
	j.anterior = anterior
	if plantar:
		j.plantar()
	j.encuadrar()
	for k: String in camara:
		j.camara.set(k,camara[k])
	j.camara.velocidad = movimiento
	j.camara.actualizar()
	j.editor.seleccion = seleccion
	if j.guias.modo!=inicial.capa or j.guias.modo!=0:
		j.capa(inicial.capa)
	for k: String in ["saturacion","contraste"]:
		j.lienzo.material.set_shader_parameter(k,inicial[k])
	j.entorno.configurar_ensayo(inicial)
	j.ciclo()
	j.menu.cambios = cambios
