extends Node
const M = preload("res://scenes/02e_arquitectura/muestrario.gd")
var barrio_escena: Node
var anterior := ""

func _ready() -> void:
	anterior = M.C.Persistencia.dir_base_override
	M.C.Persistencia.dir_base_override = "user://02e3/arquitectura"
	barrio_escena = preload("res://scenes/main/rural.tscn").instantiate()
	var j := barrio_escena
	j.menu.almacen.raiz = "user://02e3/partidas/"
	j.menu.preferencias = "user://02e3/autoguardado.cfg"
	add_child(j)
	var ciudad: RefCounted = j.editor.ciudad
	var via: Dictionary = ciudad.trazar(Vector2(-94,55),Vector2(111,55),"Calle",Vector2.INF)
	if not ciudad.confirmar(via):
		push_error(via.error)
		return
	j.editor.obras.refrescar()
	var ia: Node = j.editor.integrador_arq
	var c: M.C = ia.controlador
	c.activar(ia._contexto_mundo())
	for i in 10:
		var p := Vector3((i%5-2)*27,0,36 if i<5 else 74)
		M.casa(c,i,p,0 if i<5 else PI)
		var nivelacion := c.preparar_terreno_vivienda("parcela",INF,0.0,1.5)
		if not nivelacion.ok:
			push_error(str(nivelacion))
		var r := c.confirmar_vivienda(false)
		if not r.ok:
			push_error(str(r))
	ia.cerrar_todo()
	j.camara.foco = Vector3(0,0,55)
	j.camara.size = 86
	j.camara.objetivo = 86
	j.camara.actualizar()
	var coche := Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(0,j.mapa.altura(0,55),55))
	j.trafico.libres[0] = coche
	j.trafico.flota[0].velocidad = 0.0
	j.trafico.flota[0].avance = 0.0
	j.flota.sincronizar(0,coche)
	j.seleccionado = 0
	if "Conducir" in OS.get_cmdline_user_args():
		j._conducir.call_deferred()
	if "Noche" in OS.get_cmdline_user_args():
		j.reloj.segundos = 22 * 3600
		j.iluminar()
	print("BARRIO_02E3 ",ciudad.viviendas_personalizadas.size()," viviendas")

func _exit_tree() -> void:
	M.C.Persistencia.dir_base_override = anterior
