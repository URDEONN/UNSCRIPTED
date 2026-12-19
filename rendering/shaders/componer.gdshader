shader_type canvas_item;
render_mode unshaded;
uniform float saturacion=1.;
uniform float contraste=1.;
void fragment(){
	vec3 c=texture(TEXTURE,UV).rgb;
	c=mix(vec3(dot(c,vec3(.299,.587,.114))),c,saturacion);
	c=(c-.32)*contraste+.32;
	COLOR=vec4(mix(c,floor(c*36.+.5)/36.,.39),1.);
}
