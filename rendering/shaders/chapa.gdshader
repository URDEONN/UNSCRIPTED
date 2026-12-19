shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
instance uniform float freno=0.;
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
	}
}
