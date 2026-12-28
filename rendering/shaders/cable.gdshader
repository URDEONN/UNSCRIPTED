shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never;

uniform vec3 grafito : source_color = vec3(.16,.17,.18);
varying float contraste;
varying float semiancho;

void vertex() {
	vec3 centro = (MODELVIEW_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 eje = normalize((MODELVIEW_MATRIX * vec4(NORMAL,0.)).xyz);
	vec4 clip = PROJECTION_MATRIX * vec4(centro,1.);
	vec4 direccion = PROJECTION_MATRIX * vec4(eje,0.);
	vec2 tangente = (direccion.xy * clip.w - clip.xy * direccion.w) * VIEWPORT_SIZE;
	vec2 normal_pantalla = vec2(-tangente.y,tangente.x) / max(.00001,length(tangente));
	float metros_por_pixel = 2. * max(.02,clip.w) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float radio_proyectado = UV.y / metros_por_pixel;
	semiancho = max(.72,radio_proyectado) + .55;
	float delta_cobertura = clamp(radio_proyectado / .72,.45,1.);
	contraste = mix(.67,1.,delta_cobertura);
	clip.xy += normal_pantalla * UV.x * semiancho * 2. / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
	VERTEX = centro;
}

void fragment() {
	ALBEDO = grafito;
	float distancia_al_borde = semiancho * (1. - abs(UV.x));
	ALPHA = smoothstep(.01,1.1,distancia_al_borde) * contraste;
}
