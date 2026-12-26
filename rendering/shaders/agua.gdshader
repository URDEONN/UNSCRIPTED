shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert;

uniform vec3 color_superficie : source_color = vec3(0.24, 0.44, 0.48);
uniform vec3 color_profundo : source_color = vec3(0.10, 0.23, 0.28);
uniform vec3 color_espuma : source_color = vec3(0.72, 0.82, 0.84);
uniform float velocidad = 0.85;
uniform float escala_ondas = 3.6;
uniform float opacidad : hint_range(0.2, 1.0) = 0.88;

varying vec3 pos_local;
varying vec3 norm_local;

float hash21(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void vertex() {
	pos_local = VERTEX;
	norm_local = NORMAL;
}

void fragment() {
	vec2 p = pos_local.xz;
	float r = length(p);
	float t = TIME * velocidad;
	// Ondulación concéntrica desde el chorro + ola cruzada suave a escala pixel-art.
	vec2 pq = floor(p * 6.5) / 6.5;
	float onda_rad = sin(r * escala_ondas * 2.2 - t * 2.8);
	float onda_cruz = sin(pq.x * 5.2 + t * 1.4) * cos(pq.y * 4.8 - t * 1.1);
	float grano = hash21(floor(pq * 8.0 + vec2(floor(t * 2.0) * 0.25, 0.0)));
	float h_onda = 0.5 + 0.30 * onda_rad + 0.20 * onda_cruz;

	// Profundidad aparente: más oscuro hacia el interior de la taza, más claro en bordes.
	float borde = smoothstep(0.60, 2.25, r);
	vec3 col = mix(color_profundo, color_superficie, 0.38 + 0.35 * borde + 0.18 * h_onda);

	// Espuma sutil en caída del chorro (centro) y anillo exterior.
	float espuma_centro = 1.0 - smoothstep(0.12, 0.42, r + 0.08 * onda_cruz);
	float espuma_anillo = smoothstep(0.76, 0.96, h_onda) * (0.28 + 0.20 * grano);
	float es_chorro = 1.0 - step(0.6, abs(norm_local.y));
	float espuma = clamp(espuma_centro * 0.55 + espuma_anillo * 0.45 + es_chorro * 0.65, 0.0, 1.0);
	col = mix(col, color_espuma, espuma * 0.52);

	// Reflejo Fresnel controlado (sin brillo artificial nocturno).
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	col = mix(col, color_espuma, fresnel * 0.24);

	// Perturbación ligera de normal para especular solar/lunar realista.
	vec2 grad = normalize(p + vec2(0.0001)) * cos(r * escala_ondas * 2.2 - t * 2.8) * 0.10;
	NORMAL = normalize(NORMAL + vec3(grad.x, 0.0, grad.y) * (1.0 - es_chorro));

	ALBEDO = col;
	ROUGHNESS = 0.16;
	METALLIC = 0.04;
	SPECULAR = 0.42;
	ALPHA = es_chorro > 0.5 ? 0.72 : opacidad;
	EMISSION = vec3(0.0);
}
