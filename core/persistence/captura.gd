extends RefCounted


static func guardar(vista: Viewport, destino: String) -> Error:
	if DisplayServer.get_name() == "headless" or FileAccess.file_exists(destino):
		return ERR_UNAVAILABLE
	await RenderingServer.frame_post_draw
	var imagen := vista.get_texture().get_image()
	if imagen == null or imagen.is_empty():
		return ERR_INVALID_DATA
	var error := imagen.save_png(destino)
	if error == OK:
		print("CAPTURA_OK ", destino)
	else:
		push_error("Error al guardar PNG %s: %s" % [destino, error_string(error)])
	return error
