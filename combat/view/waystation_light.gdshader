shader_type canvas_item;

// The lens only sees the 3D stage. Motion and focus never soften the actors,
// cast markers or interface painted on top of it.
uniform float field_width = 1280.;
uniform float field_height = 500.;
uniform float travel;
uniform float shore;
uniform float clock;

const float BANK_SHIFT = 62.;

float offset_x(float x, float source) {
	return mod(x - source + 640.,1280.)-640.;
}

float lamp(vec2 p, float x) {
	float dx = offset_x(p.x+travel,x);
	float d = length(vec2(dx,p.y-181.));
	float flame = 1.+.065*sin(clock*6.+x)+.033*cos(clock*10.4+x*.1);
	return (exp(-d*.031)+.24*exp(-d*.012))*flame;
}

void fragment() {
	vec2 p = vec2(UV.x*1280.,(UV.y-.5)*field_height+250.);
	p.x = (UV.x-.5)*field_width+640.;
	float edge = abs(p.x-640.)/640.;
	float far = 1.-smoothstep(125.,238.,p.y);
	float near = smoothstep(416.,500.,p.y)*smoothstep(.38,1.,edge);
	float radius = far*.98+near*2.3;
	vec3 c = texture(TEXTURE, UV).rgb;
	if(radius>.1) {
		vec2 d = radius / vec2(field_width,field_height);
		vec3 blur = texture(TEXTURE,UV+vec2(d.x,0.)).rgb+texture(TEXTURE,UV-vec2(d.x,0.)).rgb;
		blur += texture(TEXTURE,UV+vec2(0.,d.y)).rgb+texture(TEXTURE,UV-vec2(0.,d.y)).rgb;
		blur += texture(TEXTURE,UV+d*.69).rgb+texture(TEXTURE,UV-d*.69).rgb;
		d.y = -d.y;
		blur += texture(TEXTURE,UV+d*.69).rgb+texture(TEXTURE,UV-d*.69).rgb;
		c = mix(c,blur*.125,.54+near*.35);
	}
	p.y += BANK_SHIFT;
	float coast = mod(p.x+shore,1280.);
	float lamp_dx = min(abs(offset_x(p.x+travel,218.)),abs(offset_x(p.x+travel,430.)));
	float post_dx = abs(offset_x(p.x+travel,0.));
	float breeze = sin(p.y*1.28+clock*1.7+sin(p.x*.113)) + sin(p.y*2.9-clock*2.4+p.x*.041);
	// Catch the arches and warm windows in the narrow open strip of water.
	if(p.y>175. && p.y<220. && coast>274. && coast<991. && lamp_dx>29. && post_dx>43.) {
		vec2 q = vec2(p.x+breeze*7.,349.-p.y+breeze*1.5);
		vec3 reflection = texture(TEXTURE,clamp(vec2((q.x-640.)/field_width+.5,(q.y-BANK_SHIFT-250.)/field_height+.5),vec2(0.),vec2(1.))).rgb;
		float wave = smoothstep(175.,179.,p.y)*(1.-smoothstep(192.,220.,p.y));
		c = mix(c,reflection*vec3(.78,.92,1.1),wave*(.42+breeze*.135));
	}
	float mist = sin(p.x*.023-clock*.19)+sin(p.x*.043+clock*.24+p.y*.12);
	float haze = exp(-abs(p.y-161.+mist*5.)*.022);
	c = mix(c,vec3(.45,.70,.81),haze*(.28+.05*mist));
	float moon = length(p-vec2(643.,48.+BANK_SHIFT));
	c += vec3(.065,.12,.15)*exp(-moon*.016)*smoothstep(21.,29.,moon);
	c += vec3(.09,.17,.23)*exp(-length((p-vec2(1020.,175.))*vec2(.54,1.))*.015);
	float beacon_x = abs(mod(coast-488.+98.,196.)-98.);
	float beacon = exp(-length(vec2(beacon_x,p.y-107.))*.139)*step(452.,coast)*step(coast,990.);
	c += vec3(1.,.56,.18)*beacon*.7*step(48.,post_dx);
	float lanterns = lamp(p,218.)+lamp(p,430.);
	c += vec3(1.,.43,.12)*lanterns*.57;
	float rim = length((UV-.5)*vec2(1.62,1.31));
	c *= 1.-.59*smoothstep(.51,1.04,rim);
	COLOR = vec4(c,texture(TEXTURE,UV).a);
}
