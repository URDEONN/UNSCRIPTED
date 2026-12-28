// Ambos pasos proyectan sobre la misma capa en metros de mundo.
const float ALTURA_NUBES = 134.0;
const float ESCALA_NUBES = 1.0 / 1280.0;
uniform sampler2D campo_nubes : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float umbral_nubes = .50;

vec2 coordenada_nube(vec3 origen, vec3 direccion, vec2 desfase) {
	float avance = (ALTURA_NUBES - origen.y) / max(direccion.y, .065);
	return (origen.xz + direccion.xz * avance + desfase) * ESCALA_NUBES;
}

float densidad_nube(float campo) {
	return smoothstep(umbral_nubes - .025, umbral_nubes + .155, campo);
}
