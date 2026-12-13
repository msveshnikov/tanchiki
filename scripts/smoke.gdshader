shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint:source_color;
uniform float opacity;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX*=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),1.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float d=dot(p,p);
	float w=sin(9.*p.x+sin(7.*p.y))*sin(8.*p.y+sin(5.*p.x));
	ALBEDO=tint.rgb*(.96+w*.11);
	ALPHA=opacity*pow(max(0.,1.-d+.08*w),2.);
}

