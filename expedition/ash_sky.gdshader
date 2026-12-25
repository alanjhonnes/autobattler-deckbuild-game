shader_type spatial;
render_mode unshaded, fog_disabled;

uniform float clock;
uniform float drift;
uniform float field_height = 500.0;
uniform float field_width = 1280.0;

float grain(vec2 p) {
	return fract(sin(dot(p,vec2(41.3,271.9)))*16327.7);
}

float smoke(vec2 p) {
	vec2 t = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	vec2 g = floor(p);
	return mix(mix(grain(g),grain(g+vec2(1.,0.)),t.x),
		mix(grain(g+vec2(0.,1.)),grain(g+1.),t.x),t.y);
}

void fragment() {
	vec2 p = floor((UV-.5)*vec2(field_width,field_height)+vec2(640.,250.));
	vec2 q = vec2(p.x+clock*3.+drift,p.y)*vec2(.006,.028);
	float haze = .52*smoke(q)+.3*smoke(q*2.3)+.18*smoke(q*5.);
	vec3 sky = mix(vec3(.14,.07,.2),vec3(1.,.41,.12),smoothstep(-45.,155.,p.y+55.*haze));
	float d = length(p-vec2(720.,55.));
	sky += vec3(1.,.73,.24)*(exp(-d*.024)+1.-smoothstep(21.,23.,d));
	sky *= 1.-.45*smoothstep(.36,.76,haze);
	for(int i=0; i<3; i++){
		float layer=float(i);
		float x=p.x+.3*drift+layer*154.;
		float ridge=138.+layer*40.-72.*smoke(vec2(x*.009,layer))-14.*smoke(vec2(x*.033,2.));
		if(p.y>ridge){
			sky=mix(vec3(.48,.18,.18),vec3(.12,.07,.14),layer*.43);
			sky+=vec3(.5,.14,.03)*exp(-(p.y-ridge)*.065);
		}
	}
	ALBEDO = pow(sky,vec3(2.2));
}
