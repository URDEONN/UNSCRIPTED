shader_type canvas_item;
render_mode unshaded;
uniform bool activa;
uniform bool sobre;
void fragment(){
	vec4 t = texture(TEXTURE,UV);
	float sombra = texture(TEXTURE,UV-vec2(0.,.036)).a;
	float borde = 0.;
	if(activa || sobre){
		for(int i=0;i<8;i++){
			float a = float(i)*.785398;
			borde = max(borde,texture(TEXTURE,UV+vec2(cos(a),sin(a))*TEXTURE_PIXEL_SIZE*2.45).a);
		}
	}
	vec4 fondo = mix(vec4(0.,0.,0.,sombra*.52),vec4(1.,.68,.12,activa ? 1. : .6),borde);
	COLOR = mix(fondo,vec4(t.rgb*(sobre ? 1.12 : 1.),1.),t.a);
}