shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
uniform float travel;
uniform float bank_offset;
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

void fragment() {
	vec2 p = floor(ground/2.)*2.;
	float z = p.y+273.;
	// Beyond the paving, ripples follow the far bank instead of the path.
	float x = mod(p.x+(z > -296. ? travel : bank_offset),1280.);
	float ripple = .6*noise_at(vec2(x*.036+clock*.53,z*.129+clock*.57))
		+.4*noise_at(vec2(x*.062-clock*.8,z*.21+clock*.46));
	float grain = noise_at(vec2(x*.08,z*.08));
	float band = floor(z / 64.);
	vec2 stone = vec2(x/128. + hash(vec2(band,4.)), z/64.);
	vec2 edge = abs(fract(stone)-.5)*vec2(128.,64.);
	float mortar = min(64.-edge.x,32.-edge.y) - grain*3.;
	float depth = smoothstep(-620.,340.,z);
	vec3 surface = mix(vec3(.19,.32,.45),vec3(.065,.10,.18),depth);
	float wet = smoothstep(.46,.66,noise_at(vec2(x*.013,z*.009))+.13*grain);
	if(z > -296.) {
		surface *= .75+.32*hash(floor(stone))+.15*grain;
		surface *= mix(.48,1.,smoothstep(-1.,2.,mortar));
		surface += .073*(1.-smoothstep(2.,5.,mortar))*step(.5,fract(stone.y));
		wet *= smoothstep(-.5,2.,mortar);
	} else {
		wet = 1.;
		surface += (ripple-.5)*.13;
	}
	float bank_x = p.x+bank_offset;
	float light = min(abs(mod(bank_x-218.+640.,1280.)-640.),abs(mod(bank_x-430.+640.,1280.)-640.));
	float moon = abs(p.x-643.+(ripple-.5)*160.);
	float streak = smoothstep(.4,.79,ripple);
	surface += vec3(.22,.38,.45)*exp(-moon*.014)*(.18+wet*streak);
	surface += vec3(.04,.08,.115)*wet*(.28+streak);
	surface += vec3(.27,.51,.52)*smoothstep(.72,.85,ripple)*wet*exp(-moon*.006);
	float pool = exp(-length(vec2(light,(z+241.)*.57))*.006);
	float reflection = exp(-abs(light-22.*ripple)*.023)*streak*wet;
	float flicker = 1.+.056*sin(clock*7.+light*.009)+.032*cos(clock*11.6);
	surface += vec3(1.,.48,.14)*(pool*.39+reflection*.74)*smoothstep(-320.,-210.,z)*flicker;
	surface += vec3(.08,.19,.32)*exp(-length(vec2(p.x-997.,z*.42))*.005);
	surface *= 1.-.45*smoothstep(520.,783.,z);
	EMISSION = pow(max(surface,vec3(0.)),vec3(2.2));
	ALBEDO = vec3(.13+.17*grain)*mix(.46,1.,smoothstep(-1.,2.,mortar));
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
