float hash(vec2 p){
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float noise_at(vec2 p){
	vec2 a=floor(p);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(a),hash(a+vec2(1.,0.)),f.x),
		mix(hash(a+vec2(0.,1.)),hash(a+1.),f.x),f.y);
}

float fbm(vec2 p){
	return noise_at(p)*.53+noise_at(p*2.1)*.27+noise_at(p*4.4)*.14+noise_at(p*9.)*.06;
}
