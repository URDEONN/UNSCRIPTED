shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
#define NUBE_ESPECULAR
#include "res://rendering/shaders/nube_solar.gdshaderinc"
uniform float noche : hint_range(0.0, 1.0) = 0.0;
instance uniform bool edificio_energizado = true;
uniform float hora_solar : hint_range(0.0, 24.0) = 22.0;
instance uniform float obra_inicio = -1e4;
uniform float reloj_obra = 0.;
varying float colocacion_obra;
varying vec3 local;
varying vec3 mundo_obj;
varying vec2 uv_arq;
float hash21(vec2 p){
	vec3 p3=fract(p.xyx*vec3(.1031,.103,.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
void vertex(){
	local=VERTEX;
	colocacion_obra=1.0;
	if(UV.x<-9.){
		float transcurso=reloj_obra-obra_inicio-UV.y;
		colocacion_obra=smoothstep(0.,.42,transcurso);
		float base=-16.-UV.x;
		VERTEX.y=mix(base,VERTEX.y,colocacion_obra);
	}
	posicion_solar=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	uv_arq=UV;
	mundo_obj=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
}
void fragment(){
	if(colocacion_obra<.012){ discard; }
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
		ROUGHNESS=.24;
		float fres=1.-abs(dot(NORMAL,VIEW));
		valor+=.34*fres+.10*sin(2.4*local.y+veta);
		if(uv_arq.x >= -6.1 && uv_arq.x < -5.4){
			// Agua residencial. Se mantiene opaca para no transparentar el terreno.
			float onda=sin(local.x*9.+local.z*6.+TIME*.65)+sin(local.z*12.-TIME*.55);
			valor+=medio*(.08*onda+.24*smoothstep(1.5,2.,onda))+.24*fres;
			ROUGHNESS=.14;
		}else if(uv_arq.x >= -4.1 && uv_arq.x < -3.4){
			if(edificio_energizado) EMISSION=vec3(1.,.69,.34)*noche*1.45;
		}else if(noche>0.01 && edificio_energizado){
			vec2 win_id;
			vec2 win_uv;
			if(uv_arq.x>=0.0){
				win_id=floor(uv_arq);
				win_uv=fract(uv_arq);
			}else{
				win_id=vec2(floor((local.x+local.z)*0.45),floor(local.y/2.9));
				win_uv=clamp(fract(vec2(local.x+local.z,local.y*0.65)),0.0,1.0);
			}
			vec2 sem_edif=floor(mundo_obj.xz*0.5+0.5);
			float bloque_h=floor(hora_solar*0.5);
			float r_estado=hash21(sem_edif*1.37+win_id*vec2(3.17,5.41)+vec2(bloque_h*0.73,bloque_h*0.29));
			float umbral_off=(hora_solar>=1.0 && hora_solar<5.5)?0.68:0.36;
			float encendida=step(umbral_off,r_estado);
			float r_temp=hash21(sem_edif*0.91+win_id*vec2(7.13,2.71));
			vec3 calido=mix(vec3(1.0,.66,.28),vec3(1.0,.82,.52),clamp(r_temp/0.72,0.0,1.0));
			vec3 frio=vec3(.82,.90,1.0);
			vec3 luz_int=mix(calido,frio,step(0.72,r_temp));
			float r_cort=hash21(sem_edif*2.11+win_id*vec2(11.3,4.9));
			float trans=1.0;
			if(r_cort<0.35){
				float grad_h=mix(0.72,1.0,smoothstep(0.0,0.65,1.0-abs(win_uv.x-0.5)*1.55));
				float grad_v=mix(0.76,1.0,1.0-win_uv.y*0.42);
				trans=grad_h*grad_v;
			}else if(r_cort<0.70){
				float abertura=smoothstep(0.14,0.23,win_uv.x)*(1.0-smoothstep(0.77,0.86,win_uv.x));
				trans=mix(0.36,1.0,abertura);
			}else{
				trans=mix(1.0,0.40,smoothstep(0.56,0.66,win_uv.y));
			}
			float peso_cara=abs(NORMAL.y)>0.7 ? 0.35 : 0.96;
			EMISSION=luz_int*encendida*trans*noche*peso_cara*1.12;
		}
	}else if(tipo==7){
		vec2 losa=local.xz/2.1;
		valor-=escala*.16*step(.974,max(fract(losa.x),fract(losa.y)));
		float poro=grano-.5;
		float humedad=(1.-smoothstep(.03,.52,local.y))*(.65+.35*veta);
		valor*=1.-.23*humedad;
		valor+=.05*poro*escala+.08*(veta-.5)*medio;
		ROUGHNESS=mix(.83,.94,humedad);
	}else if(tipo==8){
		float cepillado=hash21(floor(vec2(local.x+local.z,local.y)*vec2(19.,2.5)));
		valor+=.075*escala*(cepillado-.5);
		ROUGHNESS=mix(.49,.65,veta);
		METALLIC=.25;
	}else if(tipo==9){
		valor+=.12*grano;
	}
	vec3 tono=COLOR.rgb;
	if(tipo==4) tono=mix(tono,vec3(.43,.31,.24),.32*step(.96,veta)*grano);
	ALBEDO=pow(tono,vec3(2.2))*valor;
}
