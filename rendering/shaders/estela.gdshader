shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
instance uniform float fase;
instance uniform float polvo;
void vertex(){
	MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	VERTEX*=length(MODEL_MATRIX[0].xyz);
}
void fragment(){
	float r=length(floor(UV*12.)/12.-.46);
	ALBEDO=mix(vec3(.22,.218,.201),vec3(.41,.29,.15),polvo);
	ALPHA=(1.-smoothstep(.09,.48,r))*sin(fase*3.14159)*.21;
}
