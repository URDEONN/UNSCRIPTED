shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert;
#define NUBE_ESPECULAR
#include "res://rendering/shaders/nube_solar.gdshaderinc"

uniform vec4 tinte : source_color = vec4(.68, .78, .85, .34);

void vertex() {
	posicion_solar = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float angulo = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	ALBEDO = tinte.rgb;
	ALPHA = tinte.a + (1.0 - tinte.a) * .13 * pow(angulo, 3.0);
	ROUGHNESS = .14;
	METALLIC = .08;
}
