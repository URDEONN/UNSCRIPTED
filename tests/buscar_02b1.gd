extends SceneTree
## Buscar por contenido evita confundir archivos renombrados o de la misma semilla.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var p := preload("res://core/persistence/partidas.gd").new(args[0].trim_suffix("/")+"/")
	var tipo := args[1]
	for archivo: String in p._archivos():
		var s := p._leer(archivo)
		if s.is_empty() or s.formato!=1 or s.vehiculos.size()!=56 or s.mundo.semilla!=37129:
			continue
		var quietos := 0
		for u: Dictionary in s.vehiculos:
			quietos += int(u.velocidad<.01)
		if (tipo=="A" and s.completos==1 and s.objetos.size()==1 and quietos==56 and s.vehiculos[28].get("urbano",{}).get("espera",0)>2200) or (tipo=="B" and s.completos==51 and s.objetos.size()==15 and quietos==55):
			print("CASO ",archivo)
			quit()
			return
	quit(1)
