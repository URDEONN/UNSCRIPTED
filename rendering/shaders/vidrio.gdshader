shader_type canvas_item;
render_mode unshaded;
uniform sampler2D mundo : filter_linear, repeat_disable;
uniform float radio = 14.0;
uniform vec2 medida;
uniform int nivel = 2;

void fragment() {
	vec2 q = abs((UV-.5)*medida)-medida*.5+radio;
	float d = length(max(q,vec2(0.)))-radio;
	float alpha = 1.-smoothstep(-1.,0.,d);
	vec2 ventana = 1./SCREEN_PIXEL_SIZE;
	vec2 cuadro = vec2(textureSize(mundo,0));
	vec2 escala = ventana/cuadro;
	vec2 centro = (SCREEN_UV-.5)*escala/min(escala.x,escala.y)+.5;
	vec3 color = vec3(.097,.099,.104);
	if(nivel==2){
		// Leer la textura del mundo evita copiar la pantalla o desenfocar controles.
		vec2 paso = SCREEN_PIXEL_SIZE*6.;
		color = texture(mundo,centro).rgb*.20;
		for(int i=0;i<8;i++){
			float a = float(i)*.785398;
			color += texture(mundo,centro+vec2(cos(a),sin(a))*paso).rgb*.1;
		}
		color = mix(color,vec3(dot(color,vec3(.24,.65,.11))),.65);
	}
	if (nivel==1) alpha*=.18;
	COLOR = vec4(color,alpha);
}