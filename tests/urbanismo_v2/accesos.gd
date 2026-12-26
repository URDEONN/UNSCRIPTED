extends "res://tests/urbanismo_v2/huellas.gd"

func _initialize() -> void:
	var c := Ciudad.new(Ciudad.Mapa.new(37127))
	var via := c.trazar(Vector2(-80,90),Vector2(80,90))
	exigir(c.confirmar(via),"Vía de prueba "+via.error)
	if not c.vias.has(via.id):
		quit(1)
		return
	var est := Est.new()
	var ids := []
	for x: float in [-12.,12.,48.]:
		var o := c.proponer("P10" if x>40 else "R07",Vector2(x,104),0.)
		exigir(c.confirmar(o),"Obra "+o.error)
		if o.tipo=="R07":
			exigir(not o.garaje and Ciudad.plazas_edificio(o,c.vias).is_empty(),"R07 sin garaje privado")
		ids.append(o.id)
	c.avanzar(21.)
	var a := est.plazas_de(c,ids[0])
	var b := est.plazas_de(c,ids[1])
	var comun := ""
	for pl: Dictionary in a:
		exigir(pl.dir.dot(Vector2.RIGHT)>.99 and pl.punto.y-1.05>94.9,"Tangente fuera de acera y carril")
		for otra: Dictionary in b:
			if otra.id_plaza==pl.id_plaza:
				comun = pl.id_plaza
				exigir(est.tomar(comun,2) and not est.tomar(comun,3),"Una plaza no admite dos titulares")
				c.mobiliario[301] = {id=301,p=pl.punto,giro=0.,tipo="paradero"}
				c.revision += 1
				break
	exigir(comun!="","Plaza compartida entre vecinos")
	for pl: Dictionary in est.plazas_de(c,ids[0]):
		exigir(pl.id_plaza!=comun,"Excluir paradero")
	var publicas := est.plazas_de(c,ids[2])
	exigir(publicas.size()==6,"Seis cajones públicos")
	for i in 6:
		exigir(not est.reservar_plaza(c,ids[2],i+10,0).is_empty(),"Siguiente plaza libre")
	exigir(est.reservar_plaza(c,ids[2],80,0).is_empty(),"P10 lleno")
	est.liberar_vehiculo(12)
	exigir(est.reservar_plaza(c,ids[2],80,0).get("plaza_idx",-1)==2,"Reutilizar la vacante")
	_probar_pasillo(est)
	if not fallos:
		print("ACCESOS_V2_OK")
	quit(int(fallos>0))

func _probar_pasillo(est: Est) -> void:
	# Contrato del descriptor con dos portones y caseta real, sin importar la rama visual.
	for x: float in [-7.,-4.2,-1.4,1.4,4.2,7.]:
		var pl := {punto=Vector2(x,-4.2),dir=Vector2.DOWN,lx=x,eje=Vector2.RIGHT,
			maniobra=Vector2(x,.6),entrada=Vector2(-5.6,7),salida=Vector2(5.6,7)}
		var h := Huellas.new()
		Huellas.agregar(h.fijas,Huellas.objeto({p=Vector2(-1.6,4.6),tam=Vector2(2.2,2.6),giro=0.}))
		var ini := Vector2(-10.6,14.87)
		h.insertar(Huellas.auto(3,0,ini,Vector2.RIGHT))
		var ent := est.construir_maniobra_entrada(ini,Vector2.RIGHT,pl)
		exigir(h.reservar(3,ent,false,false,0.,pl.cambio),"Entrada por pasillo a x="+str(x))
		h.insertar(Huellas.auto(3,0,pl.punto,pl.dir))
		var sal := est.construir_maniobra_salida(pl,Vector2(10.6,14.87),Vector2.RIGHT)
		exigir(h.reservar(3,sal,false),"Salida por pasillo desde x="+str(x))
