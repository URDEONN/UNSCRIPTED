extends SceneTree
## Genera galería HTML offline del catálogo de mobiliario V1 (Sprint 03E).
## Lee captures/03e_mobiliario/modelo_*.png y descriptors del catálogo.
## Salida: captures/03e_mobiliario/galeria.html (autocontenida, sin servidor).
## headless: godot --headless --path . --script tests/mobiliario_v1/galeria.gd

const CATALOGO = preload("res://world/mobiliario_v1/catalogo_mobiliario.gd")

var _catalogo = CATALOGO.new()
var _dir := "res://captures/03e_mobiliario"


func _init() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var abs_dir := ProjectSettings.globalize_path(_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		push_error("No existe " + abs_dir + " — ejecutar -Modo Capturas primero.")
		quit(2)
		return
	var pngs := {}
	var d := DirAccess.open(abs_dir)
	if d == null:
		push_error("No se pudo abrir " + abs_dir)
		quit(2)
		return
	for f in d.get_files():
		if f.ends_with(".png") and f.begins_with("modelo_"):
			pngs[f.trim_prefix("modelo_").trim_suffix(".png")] = f
	var html := _cabecera()
	var ids := _catalogo.listar()
	var con_captura := 0
	for id in ids:
		var sid := str(id)
		var png: String = pngs.get(sid, "")
		if png == "":
			continue
		con_captura += 1
		html += _ficha(id, png)
	html += _pie()
	var ruta := abs_dir + "/galeria.html"
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f == null:
		push_error("No se pudo escribir " + ruta)
		quit(2)
		return
	f.store_string(html)
	f.close()
	print("GALERIA_OK fichas=%d de %d -> %s" % [con_captura, ids.size(), ruta])
	quit(0)


func _cabecera() -> String:
	return """<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8">
<title>UNSCRIPTED · Mobiliario V1 — Galería</title>
<style>
body{font-family:Segoe UI,Arial,sans-serif;background:#22262b;color:#e8e4da;margin:0;padding:16px}
h1{font-size:20px;margin:0 0 4px}
.sub{color:#9aa0a4;font-size:12px;margin-bottom:16px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));gap:14px}
.card{background:#2c3138;border:1px solid #3a4048;border-radius:8px;padding:10px}
.card img{width:100%;height:170px;object-fit:contain;background:#3a4048;border-radius:4px;cursor:zoom-in}
.card h3{font-size:13px;margin:8px 0 2px;font-family:Consolas,monospace}
.meta{font-size:11px;color:#9aa0a4;line-height:1.5}
.badge{display:inline-block;background:#3a5a7a;color:#dfe8f0;border-radius:3px;padding:1px 6px;font-size:10px;margin-right:4px}
#visor{position:fixed;inset:0;background:rgba(0,0,0,.85);display:none;align-items:center;justify-content:center;z-index:9}
#visor img{max-width:92vw;max-height:92vh}
#visor span{position:absolute;top:12px;right:20px;color:#fff;font-size:22px;cursor:pointer}
</style></head><body>
<h1>UNSCRIPTED · Mobiliario V1</h1>
<div class="sub">Biblioteca procedural low-poly · Sprint 03E · capturas reales de Godot 4.8 (haz clic para ampliar)</div>
<div class="grid">
"""


func _ficha(id: StringName, png: String) -> String:
	var d: Dictionary = _catalogo.descriptor(id)
	var dim: Vector3 = d.get("dimensiones_m", Vector3.ONE)
	var tris := -1
	# tris desde la captura no está disponible; se omite o se calcula:
	var n: Node3D = _catalogo.construir(id, 0, 0)
	tris = _contar_tris(n)
	n.queue_free()
	var interacciones: Array = d.get("interacciones", [])
	var badges := ""
	for i in interacciones:
		badges += "<span class='badge'>%s</span>" % str(i)
	return """<div class="card">
<img src="%s" onclick="ver(this.src)" alt="%s">
<h3>%s</h3>
<div class="meta">%s · %s<br>Dim: %.2f × %.2f × %.2f m · huella %.2f × %.2f m<br>LOD0: %d tris · %d variantes · masa %.0f kg<br>%s%s</div>
</div>
""" % [png, sid_safe(id), sid_safe(id), d.get("nombre", ""), d.get("categoria", ""),
		dim.x, dim.y, dim.z,
		float(d.get("huella_xz", Vector2.ZERO).x), float(d.get("huella_xz", Vector2.ZERO).y),
		tris, int(d.get("variantes", 1)), float(d.get("masa_kg", 0.0)),
		badges, "".join(d.get("anclajes", {}).keys().map(func(k): return "<span class='badge'>@%s</span>" % k))]


func sid_safe(id: StringName) -> String:
	return str(id)


func _contar_tris(n: Node) -> int:
	var total := 0
	for mi in _meshes(n):
		var m: Mesh = mi.mesh
		if m != null:
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null and idx.size() > 0:
					total += idx.size() / 3
				else:
					var verts = arr[Mesh.ARRAY_VERTEX]
					total += verts.size() / 3
	return total


func _meshes(n: Node) -> Array:
	var out := []
	for h in n.get_children():
		if h is MeshInstance3D:
			out.append(h)
		elif h is Node3D:
			out.append_array(_meshes(h))
	return out


func _pie() -> String:
	return """</div>
<div id="visor" onclick="this.style.display='none'"><span>&times;</span><img id="vimg"></div>
<script>
function ver(src){document.getElementById('vimg').src=src;document.getElementById('visor').style.display='flex'}
</script>
</body></html>"""
