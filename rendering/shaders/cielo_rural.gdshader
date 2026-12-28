shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://rendering/shaders/campo_nubes.gdshaderinc"

uniform vec4 cenit : source_color;
uniform vec4 horizonte : source_color;
uniform vec4 suelo_distante : source_color;
uniform vec4 color_solar : source_color;
uniform vec4 nube_clara : source_color;
uniform vec4 nube_oscura : source_color;
uniform vec3 direccion_sol = vec3(0.0, .83, -.56);
uniform vec3 direccion_luna = vec3(.21, .62, .76);
uniform vec2 fase_nubes;
uniform float dia = 1.0;
uniform float crepusculo = 0.0;

float semilla_estrella(vec2 celda) {
	vec3 h = fract(celda.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float estrellas(vec3 rayo) {
	vec2 uv = vec2(atan(rayo.x, rayo.z) / TAU + .5, acos(clamp(rayo.y, -1.0, 1.0)) / PI);
	vec2 rejilla = uv * vec2(360.0, 180.0);
	vec2 celda = floor(rejilla);
	float semilla = semilla_estrella(celda);
	vec2 punto = vec2(fract(semilla * 937.2), fract(semilla * 479.7)) * .62 + .19;
	float radio = mix(.064, .14, fract(semilla * 131.9));
	float brillo = 1.0 - smoothstep(radio * .45, radio + .05, length(fract(rejilla) - punto));
	return brillo * step(.982, semilla) * (.28 + .57 * fract(semilla * 803.5));
}

void vertex() {
	// El fondo pasa la prueba de profundidad solo donde no hay geometría opaca.
	POSITION = vec4(VERTEX.xy * 2.0, CLIP_SPACE_FAR + .000001, 1.0);
}

void fragment() {
	vec4 vista = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 1.0, 1.0);
	vec3 direccion = PROJECTION_MATRIX[3][3] > .5 ? vec3(0.0, 0.0, -1.0) : vista.xyz;
	vec3 rayo = normalize(mat3(INV_VIEW_MATRIX) * direccion);
	float elevacion = rayo.y;
	float vertical = pow(smoothstep(-.02, .80, elevacion), .57);
	vec3 col = mix(horizonte.rgb, cenit.rgb, vertical);
	col = mix(col, suelo_distante.rgb, smoothstep(.0, .42, -elevacion));
	float cara_sol = max(dot(rayo, direccion_sol), 0.0);
	float resplandor = pow(cara_sol, 12.0) * (.05 * dia + .50 * crepusculo);
	col = mix(col, color_solar.rgb, resplandor);

	float noche = 1.0 - smoothstep(.015, .23, dia);
	if (elevacion > .012 && noche > .001) {
		float cara_luna = dot(rayo, direccion_luna);
		float estrellas_visibles = smoothstep(.018, .30, elevacion) * noche;
		col += vec3(.64, .77, 1.0) * estrellas(rayo) * estrellas_visibles;
		float disco = smoothstep(.99962, .99982, cara_luna);
		vec3 lateral = normalize(cross(direccion_luna, vec3(0.0, 1.0, 0.0)));
		float fase = smoothstep(-.016, .004, dot(rayo, lateral + direccion_luna * .008));
		col += vec3(.63, .76, .94) * noche * (disco * (.20 + .43 * fase)
			+ .036 * pow(max(cara_luna, 0.0), 96.0));
	}
	float disco_sol = smoothstep(.99945, .99975, cara_sol) * smoothstep(-.022, .012, elevacion);
	col += color_solar.rgb * disco_sol * (.54 + .62 * dia);

	if (elevacion > .06 && CAMERA_POSITION_WORLD.y < ALTURA_NUBES) {
		vec2 uv = coordenada_nube(CAMERA_POSITION_WORLD, rayo, fase_nubes);
		float campo = texture(campo_nubes, uv).r;
		float cubierta = densidad_nube(campo);
		// Luz lateral y núcleo más grueso a partir de la misma capa de sombra.
		float relieve = campo - texture(campo_nubes, uv + direccion_sol.xz * .019).r;
		float lomo = smoothstep(umbral_nubes + .07, umbral_nubes + .29, campo);
		float claridad = clamp(.27 + .66 * smoothstep(-.08, .18, relieve)
			+ .28 * lomo + .13 * cara_sol, .0, 1.0);
		vec3 nube = mix(nube_oscura.rgb, nube_clara.rgb, claridad);
		float aire = smoothstep(.06, .25, elevacion);
		nube = mix(horizonte.rgb, nube, .34 + .66 * aire);
		col = mix(col, nube, cubierta * aire * mix(.61, .99, dia));
	}

	ALBEDO = col;
	ALPHA = 1.0;
}
