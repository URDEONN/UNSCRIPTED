shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
instance uniform float freno=0.;
instance uniform float reversa=0.;
instance uniform vec2 ruedas=vec2(0.);
instance uniform float ancho_eje=.85;
instance uniform float usar_tinte=0.;
instance uniform vec3 tinte_chapa=vec3(1.);
instance uniform float desgaste=0.;
uniform bool faros=true;
#define NUBE_ESPECULAR
#include "res://rendering/shaders/nube_solar.gdshaderinc"
void vertex(){
	if(UV.x>=4.){
		bool delantera=UV.x>=6.;
		vec3 centro=vec3(0.,UV.x-(delantera?6.:4.),UV.y);
		vec3 desplazamiento=VERTEX-centro;
		float cr=cos(ruedas.x);
		float sr=sin(ruedas.x);
		mat2 rodar=mat2(vec2(cr,sr),vec2(-sr,cr));
		desplazamiento.yz=rodar*desplazamiento.yz;
		NORMAL.yz=rodar*NORMAL.yz;
		if(delantera){
			float cd=cos(ruedas.y);
			float sd=sin(ruedas.y);
			mat2 orientar=mat2(vec2(cd,sd),vec2(-sd,cd));
			// El giro pivota alrededor del buje de cada lado.
			float pivote=sign(VERTEX.x)*ancho_eje;
			desplazamiento.xz=orientar*(desplazamiento.xz-vec2(pivote,0.))+vec2(pivote,0.);
			NORMAL.xz=orientar*NORMAL.xz;
		}
		VERTEX=centro+desplazamiento;
	}
	posicion_solar=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec3 c=pow(COLOR.rgb,vec3(2.2));
	ALBEDO=c;
	ROUGHNESS=.63;
	if(COLOR.a<.15){
		EMISSION=vec3(.19+freno*.81,.013+freno*.042,.005);
	}else if(COLOR.a<.35){
		EMISSION=faros ? vec3(.56,.51,.29) : vec3(0.);
	}else if(COLOR.a<.46){
		EMISSION=vec3(.78,.82,.77)*reversa;
	}else if(COLOR.a<.66){
		ALBEDO+=vec3(.038,.052,.068)*pow(1.-abs(dot(NORMAL,VIEW)),1.2);
		ROUGHNESS=.32;
	}else if(COLOR.a<.90 && usar_tinte>.5){
		float sombra=mix(.76,1.0,smoothstep(.72,.86,COLOR.a));
		vec3 base=pow(tinte_chapa,vec3(2.2))*sombra;
		vec3 polvo=vec3(.18,.16,.13);
		ALBEDO=mix(base,polvo,clamp(desgaste,0.,1.)*.42);
		ROUGHNESS=mix(.56,.88,clamp(desgaste,0.,1.));
	}
}
