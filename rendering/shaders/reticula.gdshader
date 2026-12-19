shader_type spatial;

uniform vec3 suelo : source_color = vec3(0.43, 0.52, 0.54);
uniform vec3 tinta : source_color = vec3(0.32, 0.42, 0.45);
uniform float paso_m : hint_range(0.1, 5.0) = 1.0;
varying vec2 plano;
varying float cara;

void vertex() {
	plano = VERTEX.xz / paso_m;
	cara = max(NORMAL.y, 0.0);
}

void fragment() {
	vec2 distancia = abs(fract(plano + 0.5) - 0.5);
	vec2 pixeles = distancia / max(fwidth(plano), vec2(0.0001));
	float trazo = 1.0 - smoothstep(0.1, 0.95, min(pixeles.x, pixeles.y));
	ALBEDO = mix(suelo, tinta, trazo * cara);
	ROUGHNESS = 1.0;
}
