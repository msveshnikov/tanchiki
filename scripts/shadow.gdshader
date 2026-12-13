shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	vec2 r=abs(UV-.5);
	ALBEDO=vec3(.022,.014,.008);
	ALPHA=.77*(1.-smoothstep(.21,.5,pow(pow(r.x,3.)+pow(r.y,3.),.333)));
}

