shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_schlick_ggx;
instance uniform float polarizado = 0.;
#define NUBE_ESPECULAR
#include "res://rendering/shaders/nube_solar.gdshaderinc"

varying vec3 nrm_mundo;

vec3 reflejo_cielo_02c(vec3 dir_ref) {
	float up = clamp(dir_ref.y, -1., 1.);
	vec3 cielo_alto = vec3(.24, .34, .46);
	vec3 horizonte = vec3(.66, .63, .52);
	vec3 suelo = vec3(.15, .16, .12);
	return up >= 0. ? mix(horizonte, cielo_alto, pow(up, .55)) : mix(horizonte * .55, suelo, pow(-up, .45));
}

void vertex() {
	nrm_mundo = normalize(mat3(MODEL_MATRIX) * NORMAL);
	posicion_solar = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	float p = clamp(polarizado, 0., 1.);
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0., 1.);
	float fresnel = pow(1. - ndv, 3.0);
	vec3 v_mundo = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	vec3 r_mundo = reflect(-v_mundo, normalize(nrm_mundo));
	vec3 base = mix(vec3(.11, .16, .20), vec3(.03, .04, .055), p);
	ALBEDO = mix(base, reflejo_cielo_02c(r_mundo), .28 + fresnel * .54);
	ALPHA = clamp(mix(.30, .68, p) + fresnel * .36, .26, .88);
	ROUGHNESS = .11;
	METALLIC = .18;
}
