extends RefCounted

const Transito = preload("res://simulation/vehicles/transito.gd")
const MODELOS := Transito.NOMBRES

static func resumen(t: RefCounted,seleccion: int) -> String:
	var d = t.desvio
	var red = d.ciudad.red
	var parados := 0
	var cola := 0
	var ceden := 0
	var aislados := 0
	var demora := 0.
	var cruces := {}
	var permisos := 0
	var invalidas := 0
	for u in t.flota:
		parados += int(u.velocidad<.01)
		cola += int(u.espera>=10)
		ceden += int(u.estado=="ceda el paso" and u.motivo!="líder")
		aislados += int(u.estado=="sin ruta")
		demora = maxf(demora,u.espera)
	for v in d.urbanos.values():
		demora = maxf(demora,v.espera)
		if v.detenido:
			continue
		if v.retenido or not v.tramos[v.indice].g.is_empty():
			permisos += 1
		if d.ciclos.has(v.coche):
			cruces[v.tramos[v.siguiente_giro()].g.nodo] = true
	for n: Vector2i in d.reservas:
		var v = d.reservas[n]
		invalidas += int(v.detenido or v.revision!=red.revision or not d.urbanos.has(v.coche))
	var s := "\n%d carriles · %d errores de red · %d cierres"%[red.carriles.size(),red.errores.size(),d.cierres.size()]
	s += "\n%d sin acceso o retorno · %d sin ruta"%[red.inaccesibles.size(),aislados]
	s += "\n%d vehículos · %d en barrio · %d en marcha"%[t.flota.size(),d.urbanos.size(),t.flota.size()-parados]
	s += "\n%d parados · %d ceden · %d esperan ≥10 s"%[parados,ceden,cola]
	s += "\nMáx. %.1f s · %d permisos · %d inválidos"%[demora,permisos,invalidas]
	s += "\n%d cruces bloqueados · %d coches en ciclo"%[cruces.size(),d.ciclos.size()]
	s += "\n%d ciclos detectados · %d recuperaciones"%[d.bloqueos,d.recuperaciones]
	s += "\nRed v%d · %d esperas sin causa"%[red.revision,d.sin_causa.size()]
	s += "\nCtrl + F7 · exportar diagnóstico local"
	if seleccion<0 or seleccion>=t.flota.size():
		return s
	var u = t.flota[seleccion]
	var objetivo: float = u.deseada
	var espera: float = u.espera
	if d.urbanos.has(u.id):
		var viaje = d.urbanos[u.id]
		objetivo = 0. if viaje.detenido else viaje.objetivo()
		espera = maxf(espera,viaje.espera)
	s += "\n\n#%d %s · %.1f / %.1f km/h"%[u.id,MODELOS[u.tipo],u.velocidad*3.6,objetivo*3.6]
	s += "\n%s · %.1f s · %d recálculos"%[u.motivo if u.motivo else u.estado,espera,u.replanes]
	s += "\nÚltimo avance hace %.1f s"%[t.reloj-u.ultimo_progreso]
	if d.ultimos.has(u.id):
		var evento: Dictionary = d.ultimos[u.id]
		s += "\n%s · %s"%[evento.motivo,evento.resultado]
	if u.bloqueador>=0:
		s += "\nCadena "+ " → ".join(d.cadena_de(u.id))
		s += "\nEspera a #%d · %.1f m disponibles"%[u.bloqueador,u.separacion]
	s += "\nSeparación deseada %.1f m"%u.objetivo_libre
	if d.urbanos.has(u.id):
		var v = d.urbanos[u.id]
		var tramo: Dictionary = v.tramos[v.indice]
		s += "\n%s → %s"%[tramo.id,v.destino]
		if v.detenido:
			s += "\nAislado · reintento cada 5 s"
		else:
			s += "\nRuta %s · permiso %.1f s"%["vigente" if v.vigente(red) else "inválida",(d.pasos-d.desde_permiso.get(u.id,d.pasos))/30.]
			if v.fin_zona>=0:
				s += "\nZona compartida %s"%v.zona
			var giro: Dictionary = v.tramos[v.siguiente_giro()].g
			var estado := "en curso" if not tramo.g.is_empty() else ("concedido" if v.retenido else "sin permiso")
			s += "\nCruce %s · %s"%[giro.nodo,estado]
			s += "\nSalida %s"%giro.hasta
	else:
		s += "\nRuta rural · sentido %+d · líder #%d"%[u.sentido,u.lider]
	return s
