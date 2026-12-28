shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://rendering/shaders/nube_solar.gdshaderinc"
uniform int depurar = 0;
uniform bool reticula = false;
uniform sampler2D pavimento_mapa : filter_nearest, repeat_disable;
uniform sampler2D pavimento_peso : filter_linear, repeat_disable;
uniform bool usar_pavimento = false;
varying vec2 metros;
varying vec4 ruta;
varying vec4 pintura;
varying float inclinacion;

float azar(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float ruido(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(azar(i),azar(i+vec2(1,0)),f.x),
		mix(azar(i+vec2(0,1)),azar(i+1.),f.x),f.y);
}
void vertex(){
	metros=VERTEX.xz;
	posicion_solar=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	ruta=CUSTOM0;
	pintura=CUSTOM1;
	inclinacion=length(NORMAL.xz)/max(.001,NORMAL.y);
}
// El eje lateral firmado interpola el centro incluso entre dos vértices de 1 m.
float marcas_viales(float d, float carretera) {
	if (pintura.w<.97) return 0.;
	float lateral=abs(pintura.x);
	float pista=pintura.z;
	float raya=0.;
	if (abs(pista)>.1 && d<1.2) {
		raya=(1.-smoothstep(.058,.114,lateral))*step(.24,cos(pintura.y*1.013417));
	}
	if (ruta.y>.5 && carretera<3.4) {
		raya=max(raya,1.-smoothstep(.057,.115,abs(carretera-3.17)));
	}
	if (pista>=-.05) {
		float x=abs(lateral-pista);
		float y=mod(pintura.y+16.,32.)-16.;
		float asta=max(x-.108,abs(y+.4)-.87);
		float punta=max(abs(y-.7)-.61,x-.46*(1.31-y));
		float flecha=1.-smoothstep(-.026,.031,min(punta,asta));
		raya=max(raya,flecha*.91);
	}
	return raya*smoothstep(.97,1.,pintura.w);
}
// El grano se diluye antes de convertirse en ruido de un píxel en movimiento.
float valor_asfalto(vec2 mundo, vec2 via, float rodadura, float borde, float detalle, float escala) {
	vec2 coord=mix(mundo*vec2(.35,.13),via*vec2(.78,.125),detalle);
	float mezcla=ruido(coord*.34);
	float desgaste=ruido(coord*1.65);
	float grano=azar(floor(mundo*7.))- .5;
	vec2 tramo=coord*vec2(.52,.77);
	vec2 celda=floor(tramo);
	vec2 local=abs(fract(tramo)-.5);
	float margen=max(local.x-.37,local.y-.29);
	float parche=(1.-smoothstep(-.018,.025,margen))*step(.89,azar(celda+37.));
	float fisura=1.-smoothstep(.005,.026,abs(fract(tramo.y+mezcla*.12)-.5));
	fisura*=step(.85,azar(celda+11.))*(1.-smoothstep(.28,.43,local.x));
	return .284+.030*(mezcla-.5)+.024*(desgaste-.5)
		+grano*mix(.024,.039,borde)*escala-.014*rodadura
		-.020*parche-.022*fisura*escala;
}
void fragment(){
	vec2 mundo=posicion_solar.xz;
	float detalle=1.-smoothstep(.09,.34,length(fwidth(mundo)));
	vec2 p=floor(mundo*5.5)/5.5;
	float d=COLOR.a>.84 ? 10. : abs(UV.x);
	float rural=d;
	float principal=min(d,ruta.x);
	float pavimento=min(principal,UV2.x);
	float ripio=UV2.y;
	d=min(pavimento,ripio);
	float barro=ruido(p*1.37)+.47*ruido(p*4.8);
	float grano=azar(floor(p*9.));
	float monte=COLOR.r;
	float agua=COLOR.g;
	float hierba=COLOR.b;
	float matas=ruido(p*vec2(3.,1.8)+barro);
	float parche=barro*.43+hierba*.81+.15*grano;
	float humedad=smoothstep(.14,.84,agua+ruido(mundo*.091)*.22-.11);
	vec3 prado=mix(vec3(.55,.543,.35),vec3(.355,.438,.255),humedad);
	prado=mix(prado,vec3(.215,.247,.126),monte*.68);
	prado+=.026*floor((parche-.72)*6.)+.033*(matas-.5);
	float tierra=smoothstep(.62,.78,1.12-hierba-agua*.45+barro*.2-.22*matas);
	vec3 tierra_rgb=mix(vec3(.47,.391,.278),vec3(.355,.294,.214),humedad*.78);
	tierra_rgb*=.84+barro*.20+grano*.095;
	float ladera=smoothstep(.11,.43,inclinacion);
	prado*=mix(1.,.88,ladera);
	float suelo_expuesto=max(tierra*.85,ladera*(.22+.32*matas));
	vec3 c=mix(prado,tierra_rgb,suelo_expuesto);
	int pid=0;
	if(usar_pavimento){
		vec2 uv_pav=(metros+vec2(256.0))/512.0;
		pid=int(round(texture(pavimento_mapa,uv_pav).r*255.0/32.0));
		vec2 mask_pd=texture(pavimento_peso,uv_pav).rg;
		float peso_pav=mask_pd.r;
		float dureza_pav=mask_pd.g;
		if(pid>0 && peso_pav>0.01){
			vec3 c_pav=c;
			if(pid==1){
				float vp=valor_asfalto(mundo,vec2(0.),0.,0.,0.,detalle);
				c_pav=vec3(vp,vp*.988,vp*.98);
			}else if(pid==2){
				vec2 losa=fract(metros/1.5);
				float junta=step(.955,max(losa.x,losa.y));
				float tono_l=azar(floor(metros/1.5));
				c_pav=vec3(.55,.535,.49)*(.91+.09*grano+.04*(barro-.5)+.04*(tono_l-.5)-.10*junta);
			}else if(pid==3){
				vec2 q=metros*vec2(2.6,3.4);
				q.x+=.5*mod(floor(q.y),2.);
				float junta=1.-step(.09,min(fract(q.x),fract(q.y)));
				float b_var=azar(floor(q));
				vec3 adq=mix(vec3(.44,.41,.36),vec3(.53,.49,.43),b_var);
				c_pav=adq*(.93+.08*grano-.24*junta);
			}else if(pid==4){
				float grava=ruido(p*2.6)+.42*grano;
				c_pav=vec3(.60,.535,.40)*(.88+.16*grava+.05*(barro-.5));
			}else if(pid==5){
				c_pav=tierra_rgb*(1.02+.08*grano);
			}else if(pid==6){
				// Césped natural cuidado: comparte escala pixel-art, ruido barro/matas/grano y
				// respuesta tonal del terreno natural, más uniforme y sin tierra desnuda.
				float cesp_parche=barro*.36+hierba*.48+.16*grano;
				vec3 cesp=mix(vec3(.48,.53,.315),vec3(.37,.44,.245),clamp(agua*.65+.18,0.0,1.0));
				cesp=mix(cesp,vec3(.30,.35,.195),monte*.22);
				cesp+=.028*floor((cesp_parche-.68)*5.)+.034*(matas-.5)+.022*(grano-.5);
				c_pav=cesp;
			}
			float w_eff;
			if(pid==5 || pid==6 || dureza_pav<0.65){
				float borde_org=(1.0-dureza_pav)*0.30*(barro-0.65+0.35*(matas-0.5));
				w_eff=smoothstep(0.10,0.90,peso_pav+borde_org);
			}else{
				w_eff=smoothstep(0.36,0.64,peso_pav);
			}
			c=mix(c,c_pav,w_eff);
		}
	}
	if(pid==0){
		c*=1.-.22*exp(-pow(abs(d-5.2),2.)*2.);
		c=mix(c,tierra_rgb*.88,1.-smoothstep(3.65,4.69,d+barro*.5));
	}else{
		c*=1.-.12*exp(-pow(abs(d-5.2),2.)*2.);
	}
	// La vereda se estrecha al llegar a perfiles sin acera.
	float ancho=ruta.z*smoothstep(3.5,5.55,rural);
	if(UV2.x<3.42+ancho && ancho>.02){
		float junta=step(.93,fract((metros.x+metros.y)*.58));
		c=vec3(.52,.51,.47)*(.92+.1*grano-.11*junta+.19*step(d,3.68));
	}
	// La berma y la tierra comparten con el asfalto la misma cobertura de borde.
	if(ruta.y>.02 && ruta.x<3.8+ruta.y){
		float desde=ruta.x-3.4;
		float grava=ruido(p*2.86)+.45*grano;
		vec3 arcen=mix(vec3(.35,.336,.311),tierra_rgb,.17+.36*smoothstep(0.,ruta.y,desde));
		arcen*=.88+.19*grava;
		float fuera=smoothstep(ruta.y-.27,ruta.y+.24,desde+.23*(barro-.7));
		c=mix(arcen,c,fuera);
	}
	if(ripio<4.){
		float carril=mix(1.62,1.7,ruta.w);
		float rodado=1.-smoothstep(.18,.5,abs(abs(ripio-carril)-.82));
		float borde=smoothstep(2.95,3.8,ripio+.31*(barro-.6));
		c=mix(tierra_rgb*(1.20-.26*rodado+.12*grano),c,borde);
	}
	d=pavimento;
	if(d<3.8){
		float centro=ruta.x<min(rural,UV2.x) ? 1.69-.08*ruta.y : 1.69;
		float huella=abs(abs(d-centro)-.89);
		float rodada=1.-smoothstep(.08,.49,huella);
		float borde=smoothstep(2.64,3.48,d);
		float eje_definido=smoothstep(.85,.99,pintura.w);
		float valor=valor_asfalto(mundo,pintura.xy,rodada,borde,eje_definido,detalle);
		vec3 asfalto=vec3(valor*.99,valor,valor*1.035);
		asfalto=mix(asfalto,tierra_rgb,.13*borde*(.64+.36*matas));
		float raya=marcas_viales(d,ruta.x);
		if(rural<1. && min(min(UV2.x,ripio),ruta.x)>5.)
			raya=(1.-smoothstep(.064,.134,rural))*step(.24,UV.y);
		raya*=smoothstep(.14,.53,barro+grano*.23);
		asfalto=mix(asfalto,vec3(.775,.754,.682),raya*(.43+grano*.35));
		c=mix(asfalto,c,smoothstep(3.32,3.5,d+.19*(barro-.7)+.095*(grano-.5)));
	}

	if(reticula){
		vec2 celda=abs(fract(metros+.5)-.5)/max(fwidth(metros),vec2(.001));
		c=mix(c,vec3(.78,.85,.72),.36*(1.-smoothstep(.18,.84,min(celda.x,celda.y))));
	}
	if(depurar==1 && min(mod(p.x,32.),mod(p.y,32.))<.18) c=vec3(1.,.56,.2);
	if(depurar==2) c=vec3(monte,agua,hierba);
	if(depurar==3 && min(pavimento,ripio)<7.) c=mix(c,vec3(.95,.24,.08),.6);
	if(depurar==8) c=mix(vec3(.18,.66,.4),vec3(.96,.32,.12),clamp(inclinacion/.32,0.,1.));
	if(depurar==9) c=mix(vec3(.66,.45,.26),vec3(.12,.55,.93),agua);
	ALBEDO=pow(max(c,vec3(.01)),vec3(2.2));
}
