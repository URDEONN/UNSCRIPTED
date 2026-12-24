shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
instance uniform float freno=0.;
instance uniform float usar_tinte=0.;
instance uniform vec3 tinte_chapa=vec3(1.);
instance uniform float desgaste=0.;
uniform bool faros=true;
void fragment(){
	vec3 c=pow(COLOR.rgb,vec3(2.2));
	ALBEDO=c;
	ROUGHNESS=.63;
	if(COLOR.a<.15){
		EMISSION=vec3(.19+freno*.81,.013+freno*.042,.005);
	}else if(COLOR.a<.35){
		EMISSION=faros ? vec3(.56,.51,.29) : vec3(0.);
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
