shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://rendering/shaders/nube_solar.gdshaderinc"
uniform sampler2D follaje : filter_nearest, repeat_disable;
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
	float fase=dot(base.xz, vec2(.61,.39))+reloj*velocidad;
	float rafaga=smoothstep(.63,1.,sin(reloj*.73+dot(p.xz,vec2(.07,-.054))));
	float flex=UV.x>=0. ? .063 : (respuesta>1. ? .12*max(VERTEX.y,0.) : .0);
	float distancia=length(base-MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	float impulso=(1.-smoothstep(150.,265.,distancia))*smoothstep(.03,.46,VERTEX.y);
	vec2 onda=viento*intensidad*flex*respuesta*impulso*(.48+rafaga)*(.6*sin(fase)+.4*sin(p.z*2.3+p.x+reloj*2.6));
	VERTEX+=(vec4(onda.x,0.,onda.y,0.)*MODEL_MATRIX).xyz;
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
		vec4 h=texture(follaje,(floor(UV*22.)+.5)/22.);
		if(h.a<.5) discard;
		c*=.58+h.r*.73;
		c+=vec3(.15,.13,.09)*smoothstep(.77,.93,h.r);
	}else if(respuesta>1.){
		NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
	}
	ALBEDO=pow(c,vec3(2.2));
	EMISSION=ALBEDO*mix(.008,.046,claridad_vegetacion);
}
