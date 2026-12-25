shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

varying vec2 metros;

float azar(vec2 p) {
	vec3 a = fract(p.xyx * vec3(.1031, .1030, .0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3. - 2. * f);
	return mix(mix(azar(i), azar(i + vec2(1.0, 0.0)), f.x),
		mix(azar(i + vec2(0.0, 1.0)), azar(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	metros = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz.xz;
}

void fragment() {
	vec2 p = floor(metros * 4.6) / 4.6;
	float barro = ruido(p * 1.37) + .47 * ruido(p * 4.8);
	float grano = azar(floor(p * 9.));
	float desgaste = smoothstep(0.16, 0.64, barro * 0.78 + grano * 0.28);
	vec3 tinta = COLOR.rgb * (0.90 + 0.12 * grano - 0.08 * (1.0 - desgaste));
	ALBEDO = pow(max(tinta, vec3(0.01)), vec3(2.2));
	ALPHA = clamp(desgaste * (0.58 + grano * 0.24) * COLOR.a, 0.30, 0.80);
}
