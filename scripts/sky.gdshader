shader_type sky;
render_mode use_debanding;
float hash(vec2 p){
	vec3 a=fract(vec3(p.xyx)*.1031);
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float noise2(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
float fractal(vec2 p){
	float n=0., a=.5;
	for(int i=0;i<6;i++){
		n+=a*noise2(p);
		p=mat2(vec2(1.63,1.28),vec2(-1.28,1.63))*p;
		a*=.5;
	}
	return n;
}
void sky(){
	vec3 d=EYEDIR;
	float h=max(d.y,0.);
	vec3 col=mix(vec3(.63,.73,.85),vec3(.065,.24,.53),smoothstep(.0,.34,h));
	if(d.y>0.){
		vec2 uv=d.xz/(h+.04)*1.5;
		float n=fractal(uv);
		float light=clamp(.65+(n-fractal(uv+vec2(.12,.06)))*4.,0.,1.);
		vec3 cloud=mix(vec3(.56,.62,.7),vec3(1.65,1.52,1.34),light);
		col=mix(col,cloud,smoothstep(.43,.62,n)*smoothstep(0.,.16,h));
		float s=max(dot(d,LIGHT0_DIRECTION),0.);
		col+=vec3(1.,.79,.44)*(pow(s,16.)*.48+pow(s,500.)*3.+smoothstep(.99989,.99993,s)*16.);
	}
	COLOR=col;
}

