shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
varying vec3 local;
float hash21(vec2 p){
	vec3 p3=fract(p.xyx*vec3(.1031,.103,.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
void vertex(){local=VERTEX;}
void fragment(){
	vec2 p=vec2(local.x+local.z,local.y);
	int tipo=int(round(COLOR.a*10.));
	float grano=hash21(floor((p+local.xz)*13.));
	float escala=1.-smoothstep(.09,.39,length(fwidth(local)));
	float valor=.97+.06*grano;
	ROUGHNESS=.9;
	if(tipo==1 || tipo==2 || tipo==3 || tipo==5){
		vec2 bloque=tipo==1?vec2(2.8,.22):(tipo==2?vec2(.36,.16):vec2(.62,.32));
		if(tipo==5){p=local.xz; bloque=vec2(.27,.35);}
		p/=bloque;
		p.x+=.5*mod(floor(p.y),2.);
		float junta=1.-step(.065,min(fract(p.x),fract(p.y)));
		valor+=escala*((hash21(floor(p))-.5)*.29+junta*(tipo==2?.19:-.34));
	}else if(tipo==4){
		valor+=escala*(.14*cos(local.z*24.)+.09*hash21(floor(local.xz*vec2(.38,1.2))));
		ROUGHNESS=.65;
	}else if(tipo==6){
		ROUGHNESS=.29;
		valor+=.38*(1.-abs(dot(NORMAL,VIEW)));
	}
	ALBEDO=pow(COLOR.rgb,vec3(2.2))*valor;
}
