shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform int depurar = 0;
uniform bool reticula = false;
varying vec2 metros;
varying vec2 ruta;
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
	ruta=CUSTOM0.xy;
	inclinacion=length(NORMAL.xz)/max(.001,NORMAL.y);
}
void fragment(){
	vec2 p=floor(metros*4.6)/4.6;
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
	vec3 prado=mix(vec3(.51,.54,.335),vec3(.37,.433,.25),agua);
	prado=mix(prado,vec3(.215,.247,.126),monte*.68);
	prado+=.038*floor((parche-.72)*6.)+.046*(matas-.5);
	float tierra=smoothstep(.62,.78,1.12-hierba-agua*.45+barro*.2-.22*matas);
	vec3 tierra_rgb=vec3(.417,.349,.24)*(.76+barro*.29+grano*.14);
	vec3 c=mix(prado,tierra_rgb,tierra*.85);
	c*=1.-.22*exp(-pow(abs(d-5.2),2.)*2.);
	c=mix(c,tierra_rgb*.88,1.-smoothstep(3.65,4.69,d+barro*.5));
	// La vereda se estrecha al llegar a perfiles sin acera.
	float ancho=1.48*smoothstep(3.5,5.55,min(principal,ripio));
	if(UV2.x<3.42+ancho && ancho>.02){
		float junta=step(.93,fract((metros.x+metros.y)*.58));
		c=vec3(.52,.51,.47)*(.92+.1*grano-.11*junta+.19*step(d,3.68));
	}
	d=pavimento;
	if(d<3.8){
		float huella=abs(abs(d-1.69)-.89);
		float parches=ruido(p*vec2(.4,.69)+barro*.19);
		float corte=abs(ruido(metros*vec2(.58,1.25)+barro*.24)-.5);
		float fisura=(1.-smoothstep(.004,.037,corte))*step(.63,parches)*step(.62,barro);
		float valor=.26+.036*barro+.028*(grano-.5)+.013*floor(ruido(p*.25)*4.)
			-.037*(1.-smoothstep(.04,.42,huella))-.048*step(.68,parches)-.078*fisura;
		vec3 asfalto=vec3(valor,valor*.988,valor*.98);
		float raya=(1.-smoothstep(.064,.134,d))*step(.24,ruta.x<rural ? ruta.y : UV.y)*smoothstep(.14,.53,barro+grano*.23);
		if(min(UV2.x,ripio)<5. || max(rural,ruta.x)<5.) raya=0.;
		asfalto=mix(asfalto,vec3(.775,.754,.682),raya*(.43+grano*.35));
		c=mix(asfalto,c,smoothstep(3.32,3.5,d+.19*(barro-.7)+.095*(grano-.5)));
	}
	if(ripio<4.){
		d=ripio;
		float rodado=1.-smoothstep(.18,.5,abs(abs(d-1.62)-.82));
		float borde=smoothstep(2.95,3.8,d+.31*(barro-.6));
		c=mix(c,tierra_rgb*(1.20-.26*rodado+.12*grano),smoothstep(3.4,3.82,pavimento)*(1.-borde));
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
