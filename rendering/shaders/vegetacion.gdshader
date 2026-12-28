shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://rendering/shaders/nube_solar.gdshaderinc"
uniform sampler2D follaje : filter_nearest_mipmap, repeat_disable;
uniform float reloj;
uniform vec2 viento=vec2(.85,.36);
uniform float velocidad=1.3;
uniform float intensidad=.55;
uniform float respuesta=1.;
uniform float claridad_vegetacion=1.;
varying vec3 tono;
void vertex(){
	vec3 base=MODEL_MATRIX[3].xyz;
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float fase = dot(base.xz,vec2(.61,.39)) + reloj * velocidad;
	float pulso = .66 + .34 * sin(reloj * .61 + dot(base.xz,vec2(.054,-.069)));
	bool hoja = UV.x >= 0.;
	float flex = hoja ? .054 + .011 * max(VERTEX.y,0.)
		: (respuesta > 1. ? .16 * pow(max(VERTEX.y,0.),1.3) : 0.);
	float distancia = length(base - MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	float peso = (1.-smoothstep(110.,225.,distancia))*smoothstep(.03,.55,VERTEX.y);
	float onda = .73*sin(fase) + .27*sin(dot(p.xz,vec2(.85,1.15))+reloj*2.35);
	vec2 desplazamiento = viento * (intensidad*flex*respuesta*peso*pulso*onda);
	VERTEX += (vec4(desplazamiento.x,0.,desplazamiento.y,0.)*MODEL_MATRIX).xyz;
	posicion_solar=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 inst_tint = (INSTANCE_CUSTOM.r + INSTANCE_CUSTOM.g + INSTANCE_CUSTOM.b) > 0.001 ? INSTANCE_CUSTOM.rgb : vec3(1.0);
	tono=COLOR.rgb*inst_tint;
	if (UV.x<0. && respuesta<=1.) {
		tono*=.82+.31*fract(sin(dot(floor(VERTEX.xz*23.),vec2(53.1,17.6)))*1983.1);
	}
}
void fragment(){
	vec3 c=tono;
	if(UV.x>=0.){
		float huella = max(length(dFdx(UV)),length(dFdy(UV)));
		vec4 h = texture(follaje,UV);
		float umbral = mix(.50,.29,smoothstep(.026,.14,huella));
		if (h.a < umbral) discard;
		float hoja = clamp(h.r/max(h.a,.42),0.,1.);
		c *= .61 + hoja * .69;
		c += vec3(.095,.084,.047)*smoothstep(.73,.97,hoja);
	}else if(respuesta>1.){
		NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
	}
	ALBEDO=pow(c,vec3(2.2));
	EMISSION=ALBEDO*mix(.008,.046,claridad_vegetacion);
}
