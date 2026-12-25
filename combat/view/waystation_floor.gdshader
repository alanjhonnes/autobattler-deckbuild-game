shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
uniform float travel;
uniform float bank_offset;
uniform float shore;
uniform float clock;
varying vec2 ground;
varying vec2 water;

void vertex() {
	ground = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

float hash(vec2 p) {
	return fract(sin(dot(p,vec2(13.4,57.2)))*4113.7);
}

float noise_at(vec2 p) {
	vec2 a = floor(p);
	vec2 b = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),
		mix(hash(a+vec2(0,1)),hash(a+vec2(1,1)),b.x),b.y);
}

// Two crossing wave trains perturb the reflected image. Bounded phase
// changes let the surface shimmer without sliding along with the quay.
vec2 ripples(vec2 p) {
	vec2 q = p*vec2(.021,.085);
	float swell = noise_at(q+vec2(.24*q.y,-.31*q.x))-.5;
	float chop = noise_at(vec2(q.x*1.84-q.y*.37,q.y*1.48+q.x*.67)+swell)-.5;
	float bend = 3.8*swell + .48*sin(p.x*.037+p.y*.084);
	float a = sin(p.y*.32+p.x*.055+bend+.23*sin(clock*.68+p.x*.019));
	float b = sin(p.y*.51-p.x*.082+3.7*chop+.18*sin(clock*.84+p.y*.047));
	float c = sin(p.y*.76+p.x*.13-2.1*swell+chop+.28*sin(clock*1.12));
	return vec2(.31*a+.24*b+.16*c+.53*swell+.49*chop, .28*b-.23*a+.15*c+.58*chop);
}

void fragment() {
	bool paved = ground.y > -569.;
	// Puddles and their highlights share the paving's moving coordinates.
	// Keep the ripples continuous and snap only the stone texture to pixels.
	vec2 surface_uv = ground;
	if(paved) {
		surface_uv.x = mod(ground.x+travel,1280.);
	}
	vec2 p = paved ? floor(surface_uv/2.)*2. : surface_uv;
	float z = p.y+273.;
	float x = p.x;
	vec2 slope = ripples(surface_uv);
	float ripple = .5+.46*slope.x;
	float grain = noise_at(vec2(x*.08,z*.08));
	float band = floor(z / 64.);
	vec2 stone = vec2(x/128. + hash(vec2(band,4.)), z/64.);
	vec2 edge = abs(fract(stone)-.5)*vec2(128.,64.);
	float mortar = min(64.-edge.x,32.-edge.y) - grain*3.;
	float depth = smoothstep(-620.,340.,z);
	vec3 surface = mix(vec3(.19,.32,.45),vec3(.065,.10,.18),depth);
	float wet = smoothstep(.46,.66,noise_at(vec2(x*.013,z*.009))+.13*grain);
	if(paved) {
		surface *= .75+.32*hash(floor(stone))+.15*grain;
		surface *= mix(.48,1.,smoothstep(-1.,2.,mortar));
		surface += .073*(1.-smoothstep(2.,5.,mortar))*step(.5,fract(stone.y));
		wet *= smoothstep(-.5,2.,mortar);
	} else {
		wet = 1.;
		surface += slope.y*vec3(.045,.069,.086);
		// Mirror the bridge on the water mesh. Near trees and rocks occlude
		// the reflection through the same depth test as the river itself.
		float river = p.y+750.;
		float spread = smoothstep(0.,140.,river);
		float coast = mod(p.x+shore+slope.x*(2.+21.*spread),1280.);
		float arch = mod(coast-488.,98.)-49.;
		float span = smoothstep(463.,488.,coast)*(1.-smoothstep(1247.,1272.,coast));
		float reflected_y = river*.30+slope.y*(1.+10.*spread);
		float opening = length(vec2(arch,max(0.,reflected_y-5.)));
		float blur = 3.+11.*spread;
		float masonry = smoothstep(35.-blur,35.+blur,opening)*(1.-smoothstep(32.,56.,reflected_y));
		surface *= 1.-(.52-.31*spread)*masonry*span;
		float beacon = abs(mod(coast-488.+98.,196.)-98.);
		surface += vec3(.38,.21,.08)*exp(-beacon*.12)*span*smoothstep(.42,.8,ripple);
	}
	float bank_x = ground.x+bank_offset;
	float light = min(abs(mod(bank_x-218.+640.,1280.)-640.),abs(mod(bank_x-430.+640.,1280.)-640.));
	float moon = abs(surface_uv.x-643.+slope.y*43.);
	float streak = smoothstep(.36,.84,ripple);
	float glint = pow(streak,2.5)*exp(-moon*.019);
	surface += vec3(.22,.38,.45)*exp(-moon*.014)*(.18+wet*streak);
	surface += vec3(.04,.08,.115)*wet*(.28+streak);
	surface += vec3(.38,.52,.54)*glint*wet;
	float pool = exp(-length(vec2(light,(z+241.)*.57))*.006);
	float reflection = exp(-abs(light-14.*slope.y)*.023)*streak*wet;
	float flicker = 1.+.056*sin(clock*7.+light*.009)+.032*cos(clock*11.6);
	surface += vec3(1.,.48,.14)*(pool*.39+reflection*.74)*smoothstep(-320.,-210.,z)*flicker;
	float blue_dx = paved ? mod(surface_uv.x-997.+640.,1280.)-640. : surface_uv.x-997.;
	surface += vec3(.08,.19,.32)*exp(-length(vec2(blue_dx,z*.42))*.005);
	surface *= 1.-.45*smoothstep(520.,783.,z);
	EMISSION = pow(max(surface,vec3(0.)),vec3(2.2));
	ALBEDO = paved ? vec3(.13+.17*grain)*mix(.46,1.,smoothstep(-1.,2.,mortar)) : vec3(.18);
	water = vec2(wet,ripple);
}

void light() {
	// Broad grazing reflections break up on the wet stones, even for a
	// light high above them. Dry stones keep a softer pool of bounced light.
	float lambert = max(dot(NORMAL,LIGHT),0.);
	vec3 half_vector = normalize(LIGHT+VIEW);
	float glint = pow(max(dot(half_vector,NORMAL),0.),12.);
	vec3 source = ATTENUATION * LIGHT_COLOR;
	DIFFUSE_LIGHT += source * (.29*lambert*lambert+.035*lambert);
	SPECULAR_LIGHT += source * water.x * (.045+.36*glint)*smoothstep(.4,.81,water.y);
}
