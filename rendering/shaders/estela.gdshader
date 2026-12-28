shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

instance uniform float fase;
instance uniform float polvo;
instance uniform float fuerza = 1.;
instance uniform float forma;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec2 p = (floor(UV * 15.) + .5) / 15. - .5;
	vec2 oscilacion = .055 * vec2(cos(forma * 3.1), sin(forma * 2.7));
	float base = 1. - smoothstep(.10, .46, length(p * vec2(.87, 1.) + oscilacion));
	float grumo = 1. - smoothstep(.08, .27, length(p + vec2(-.18, .13) - oscilacion));
	float textura = .85 + .15 * sin(dot(p, vec2(83.2, 50.7)) + forma);
	vec3 color = vec3(.27, .28, .289);
	color = mix(color, vec3(.51, .36, .235), step(.5, polvo));
	color = mix(color, vec3(.39, .42, .245), step(1.5, polvo));
	ALBEDO = color;
	ALPHA = max(base, grumo * .72) * textura * sin(fase * 3.14159) * .30 * fuerza;
}
