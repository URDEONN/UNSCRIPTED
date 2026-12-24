shader_type canvas_item;
render_mode unshaded;
uniform float exposicion = 1.;
void fragment() {
	vec2 p = UV;
	vec2 dims = vec2(textureSize(TEXTURE,0));
	p.y = (p.y-.5)*min(1.,dims.x/dims.y*.55)+.5;
	float gris = dot(texture(TEXTURE,p).rgb,vec3(.25,.63,.12));
	float l = pow(clamp(gris*exposicion,0.,1.),.8);
	float trama = sin((FRAGCOORD.x+FRAGCOORD.y)*1.85)*.024;
	l = max(.043,l*.94-.04+trama);
	l *= .64+.36*smoothstep(.27,.54,UV.y);
	vec2 q = abs((UV-.5)*vec2(1.,.55))-vec2(.45,.225);
	float borde = 1.-smoothstep(.047,.05,length(max(q,vec2(0.))));
	COLOR = vec4(vec3(l),borde*(1.-smoothstep(.59,1.,UV.y)));
}