extends RefCounted
## Las marcas de tiempo de las generaciones son milisegundos Unix.
## Godot solo expone el desfase actual. En Windows consultamos las reglas
## históricas locales en lote. Los únicos argumentos variables son enteros.

static func convertir(marcas: Array) -> Dictionary:
	var horas := {}
	var desplazamiento: int = Time.get_time_zone_from_system().bias*60
	var pendientes := PackedStringArray()
	for ms: int in marcas:
		if horas.has(ms):
			continue
		var local := Time.get_datetime_dict_from_unix_time(ms/1000+desplazamiento)
		horas[ms] = "≈ %02d/%02d/%04d %02d:%02d"%[local.day,local.month,local.year,local.hour,local.minute]
		if OS.get_name()=="Windows" and ms>=-62135596800000 and ms<=253402300799999:
			pendientes.append(str(ms))
	for i in range(0,pendientes.size(),256):
		_windows(pendientes.slice(i,i+256),horas)
	return horas

static func _windows(marcas: PackedStringArray,horas: Dictionary) -> void:
	var exe := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	if not FileAccess.file_exists(exe):
		return
	var comando := "foreach ($ms in @(%s)) { [DateTimeOffset]::FromUnixTimeMilliseconds($ms).ToLocalTime().ToString('dd/MM/yyyy HH:mm',[Globalization.CultureInfo]::InvariantCulture) }"%",".join(marcas)
	var salida := []
	if OS.execute(exe,["-NoLogo","-NoProfile","-NonInteractive","-Command",comando],salida)!=0 or salida.is_empty():
		return
	var lineas := str(salida[0]).replace("\r","").split("\n",false)
	if lineas.size()!=marcas.size():
		return
	for i in marcas.size():
		if lineas[i].length()==16:
			horas[marcas[i].to_int()] = lineas[i]
