shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform float noche : hint_range(0.0, 1.0) = 0.0;
varying vec3 local;
varying vec3 mundo_obj;
float hash21(vec2 p){
	vec3 p3=fract(p.xyx*vec3(.1031,.103,.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
void vertex(){
	local=VERTEX;
	mundo_obj=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
}
void fragment(){
	vec2 p=vec2(local.x+local.z,local.y);
	int tipo=int(round(COLOR.a*10.));
	float grano=hash21(floor((p+local.xz)*13.));
	float escala=1.-smoothstep(.09,.39,length(fwidth(local)));
	float veta=hash21(floor(local.xz*vec2(1.1,1.7)));
	float valor=.93+.11*grano+.06*veta;
	float huella=length(fwidth(local));
	float medio=1.-smoothstep(.24,.68,huella);
	ROUGHNESS=.9;
	EMISSION=vec3(0.0);
	if(tipo==1 || tipo==2 || tipo==3 || tipo==5){
		vec2 bloque=tipo==1?vec2(2.8,.22):(tipo==2?vec2(.36,.16):vec2(.62,.32));
		if(tipo==5){p=local.xz; bloque=vec2(.33,.36);}
		p/=bloque;
		p.x+=.5*mod(floor(p.y),2.);
		float junta=1.-step(.065,min(fract(p.x),fract(p.y)));
		valor+=medio*(hash21(floor(p))-.5)*.26+escala*junta*(tipo==2?.19:-.32);
		if(tipo==5){
			valor+=escala*(.14*cos(p.x*6.283)-.15*smoothstep(.73,1.,fract(p.y)));
			valor+=.09*(hash21(floor(local.xz*1.35))-.5);
		}
		if(tipo==1) valor+=escala*.095*sin(53.*local.y+3.*veta);
	}else if(tipo==4){
		vec2 chapa=local.xz*vec2(.4,1.12);
		valor+=escala*(.17*cos(local.z*31.)-.16*step(.944,fract(chapa.y)));
		valor+=medio*(.18*hash21(floor(chapa))-.085);
		ROUGHNESS=.65;
	}else if(tipo==6){
		ROUGHNESS=.29;
		valor+=.38*(1.-abs(dot(NORMAL,VIEW)))+.19*sin(2.4*local.y+veta);
		if(noche>0.01){
			float semilla_v=hash21(floor(mundo_obj.xz*0.37)+floor(local.xy*0.45));
			float encendida=step(.36,semilla_v);
			float calidez=.78+.22*hash21(floor(local.zy*0.6)+mundo_obj.xz*0.13);
			vec3 luz_int=mix(vec3(1.0,.64,.26),vec3(1.0,.80,.46),calidez);
			float peso_cara=abs(NORMAL.y)>0.7 ? 0.38 : 0.92;
			EMISSION=luz_int*encendida*noche*peso_cara;
		}
	}else if(tipo==7){
		vec2 losa=local.xz/2.1;
		valor-=escala*.16*step(.974,max(fract(losa.x),fract(losa.y)));
		valor*=.75+.25*smoothstep(.01,.4,local.y);
	}else if(tipo==8){
		ROUGHNESS=.57;
		METALLIC=.25;
	}else if(tipo==9){
		valor+=.12*grano;
	}
	vec3 tono=COLOR.rgb;
	if(tipo==4) tono=mix(tono,vec3(.43,.31,.24),.32*step(.96,veta)*grano);
	ALBEDO=pow(tono,vec3(2.2))*valor;
}
