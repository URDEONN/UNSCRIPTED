extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Mundo = preload("res://core/persistence/mundo.gd")
var fallos := 0

func exigir(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		fallos += 1

func _initialize() -> void:
	var c := Ciudad.new(Ciudad.Mapa.new(37127))
	var p := Vector2(4,65)
	var a := {tipo="poste_electrico",p=p,extra={variante=2}}
	var b := {tipo="farol",p=p+Vector2(0,6)}
	exigir(not c.confirmar_lote([a,a]) and c.mobiliario.is_empty(),"atomicidad")
	var ids := c.colocar_lote_mobiliario([a,b])
	if ids.size()!=2:
		push_error(c.rechazo)
		quit(1)
		return
	exigir(c.historial.size()==1,"lote en historial")
	var v := c.trazar(Vector2(0,3),Vector2(0,115))
	exigir(v.error!="" and not c.confirmar(v),"acera sobre poste")
	c.actualizar_electricidad({nodos=[{id=7,mob_id=ids[0]},{id=8,mob_id=ids[1]}],cables=[{id=1,a_id=7,b_id=8}]})
	var sel := c.seleccionar_entidad(p)
	exigir(sel.id==ids[0] and c.eliminar_entidad(sel),"borrado preciso")
	exigir(c.electricidad.cables.is_empty() and c.mobiliario.size()==1,"dependencias")
	c.revertir()
	exigir(c.electricidad.cables.size()==1 and c.mobiliario[ids[0]].variante==2,"deshacer")
	c.revertir(true)
	exigir(c.mobiliario.size()==1 and c.electricidad.cables.is_empty(),"rehacer")
	var otro := Ciudad.new(c.mapa)
	Mundo.new()._cargar_extras({pavimentos=[[3,4,"adoquin"]]},otro)
	exigir(otro.pavimentos.size()==4,"migración 2 m")
	if fallos==0:
		print("EDICION_V2_OK")
	quit(int(fallos>0))
