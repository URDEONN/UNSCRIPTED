extends "res://tests/perfil_02b.gd"
var fallos := 0

func exigir(ok: bool,nombre: String) -> void:
	if not ok:
		fallos += 1
		push_error(nombre)

func revisar(zoom: int) -> void:
	var vehiculo := j.flota.coches[0].position
	enfocar(Vector2(vehiculo.x,vehiculo.z),zoom,0.,42.)
	j.actualizar_faros()
	await foto("faros_%d_%d"%[j.trafico.flota.size(),zoom])
	var visibles := 0
	var sin_luz := 0
	for id in j.flota.coches.size():
		if j.camara.is_position_in_frustum(j.flota.coches[id].position):
			visibles += 1
			var i := j.flota.cercanos.find(id)
			if i<0 or not j.flota.proyectores[i].visible:
				sin_luz += 1
	print("ZOOM ",zoom," flota ",j.trafico.flota.size()," visibles ",visibles," sin haz ",sin_luz)
	exigir(visibles>0 and sin_luz==0,"Sin faros a zoom %d · %d vehículos"%[zoom,sin_luz])

func ejecutar() -> void:
	carpeta = "res://.local/"
	await cargar()
	j.menu.aviso.hide()
	j.pausado = true
	for cantidad in [28,64]:
		j.cantidad = cantidad
		j.reiniciar()
		j.reloj.segundos = j.reloj.SEGUNDOS_DIA*22./24.
		j.ciclo()
		for zoom in [12,54,94,125]:
			await revisar(zoom)
		j.modo_faros = 0
		j.actualizar_faros()
		for luz in j.flota.proyectores:
			exigir(not luz.visible,"apagado manual")
		j.pausado = false
		await medir("sin_haz_"+str(2*cantidad))
		j.reiniciar()
		j.reloj.segundos = j.reloj.SEGUNDOS_DIA*22./24.
		j.modo_faros = 2
		j.ciclo()
		await medir("panorama_"+str(2*cantidad))
		j.pausado = true
	if not fallos:
		print("ZOOM_02B2_OK")
	quit(int(fallos>0))
