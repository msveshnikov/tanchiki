shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 tint:source_color;
uniform float opacity;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX*=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),1.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	// A tongue: narrow at the top, round at the bottom.
	p.x*=1.+max(0.,-p.y)*.9;
	float d=dot(p,p);
	float core=pow(max(0.,1.-d),2.);
	ALBEDO=mix(tint.rgb,vec3(1.,.9,.62),core*core)*1.2;
	ALPHA=opacity*min(1.,core*1.6);
}
