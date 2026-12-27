shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "forest_noise.gdshaderinc"

uniform float travel;
uniform float clock;
uniform float shore;
varying vec2 ground;

void vertex(){
	ground = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

void fragment(){
	vec2 p = vec2(mod(ground.x+travel,1280.),ground.y);
	float z = p.y;
	float ripple = fbm(ground*vec2(.031,.083)+vec2(clock*.44,-clock*.68));
	float wave = noise_at(ground*vec2(.021,.17)+vec2(ripple*3.,clock));
	float glitter = smoothstep(.70,.94,wave);
	// Keep the outer formation rows (-460 and 470) and their target rings on stone.
	float pool = smoothstep(568.,596.,abs(z)+(ripple-.5)*16.);
	vec2 tile = p/vec2(128.,96.);
	tile.x += .5*mod(floor(tile.y),2.);
	vec2 seams = min(fract(tile),1.-fract(tile))*vec2(128.,96.);
	float grit = fbm(p*.068);
	float edge = min(seams.x,seams.y)-grit*3.;
	float shaft = exp(-abs(ground.x+z*.27-620.)*.004);
	vec3 rock = mix(vec3(.092,.22,.246),vec3(.43,.53,.46),.53*grit+.19*hash(floor(tile))+.24*shaft);
	rock *= .46+.54*smoothstep(-.7,2.,edge);
	rock += .075*(1.-smoothstep(2.,5.,edge))*step(.5,fract(tile.y));
	float radius = length(p-vec2(640.,0.));
	float ring = min(abs(radius-355.),abs(radius-370.));
	rock = mix(rock,vec3(.68,.56,.30),.44*(1.-smoothstep(1.,3.,ring))*smoothstep(1.,3.,edge));
	vec3 water = mix(vec3(.024,.24,.29),vec3(.14,.62,.59),ripple+shaft*.26);
	float shine = abs(mod(ground.x+shore+wave*49.,1280.)-665.);
	water += vec3(.64,.64,.34)*exp(-shine*.012)*wave;
	water += vec3(.31,.38,.35)*glitter;
	water += vec3(.12,.21,.18)*smoothstep(620.,845.,-z);
	vec3 c = mix(rock+.09*glitter,water,pool);
	c *= 1.-.42*smoothstep(420.,680.,z);
	EMISSION = pow(c,vec3(2.2));
	ALBEDO = vec3(.21);
}

void light(){
	float d = max(dot(NORMAL,LIGHT),0.);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.31*d*d+.05*d);
}
