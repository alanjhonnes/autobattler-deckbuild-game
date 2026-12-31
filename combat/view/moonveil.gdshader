shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "forest_noise.gdshaderinc"
#include "moonveil_illumination.gdshaderinc"

uniform float travel;
uniform float clock;
uniform float shore;
varying vec2 ground;

void vertex(){
	ground = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

// Uneven clods of packed earth. A narrow crease and a lit upper lip
// separate adjacent clods at the scale of a few screen pixels.
float clay(vec2 p, float grit){
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float nearest = 4.;
	float next_dist = 4.;
	float light = 0.;
	for(int i=0;i<4;i++){
		vec2 corner = vec2(float(i%2),float(i/2));
		float seed = hash(cell+corner);
		vec2 delta = f-corner-.57*(vec2(seed,fract(seed*47.))-.5);
		float d = dot(delta,delta);
		if(d < nearest){
			next_dist = nearest;
			nearest = d;
			light = .46*seed-.22-delta.y*.53;
		}else{
			next_dist = min(next_dist,d);
		}
	}
	float joint = 1.-smoothstep(.012,.129,next_dist-nearest);
	return light*(.45+.55*grit)-joint*.49;
}

float hollow(vec2 p, vec2 center, vec2 radius){
	vec2 q = (p-center)/radius;
	q.x += q.y*.24;
	return length(q);
}

// Pool boundaries stay fixed in the mud. Only the reflected light ripples.
vec3 wet_ground(vec3 earth, vec2 p, float soil, float grit, float patch){
	float basin = min(hollow(p,vec2(1090.,218.),vec2(79.,68.)),
	                  hollow(p,vec2(1030.,247.),vec2(48.,29.)));
	basin = min(basin,hollow(p,vec2(415.,48.),vec2(54.,44.)));
	basin = min(basin,hollow(p,vec2(164.,-284.),vec2(66.,42.)));
	basin = min(basin,hollow(p,vec2(848.,-161.),vec2(36.,30.)));
	basin = min(basin,hollow(p,vec2(522.,-362.),vec2(35.,31.)));
	float depth = 1.-basin+(soil-.5)*1.47+(grit-.5)*.27+.12*sin(p.x*.13+p.y*.024);
	depth = max(depth,(patch-.794)*4.+(soil-.5)*.36)-smoothstep(330.,482.,abs(p.y));
	earth *= .76+.24*smoothstep(.0,.32,-depth);
	if(depth < -.08){ return earth; }
	float wave = noise_at(vec2(p.x*.071,p.y*.145+clock*.94));
	float sheen = noise_at(vec2(p.x*.093+clock*.23,p.y*.23+wave*.81));
	float glint = smoothstep(.67,.91,sheen)*wave;
	// The road moves past the light. Let each pool catch the glint in turn.
	float light_x = moonveil_moon(shore*(9./44.))+153.;
	float moon = exp(-abs(ground.x-light_x+18.*(wave-.5))*.056);
	float amber = exp(-abs(p.x-158.+(wave-.5)*26.)*.04);
	float shade = smoothstep(.43,.76,noise_at(vec2(p.x*.065,p.y*.014+wave*.49)));
	vec3 sky = mix(vec3(.068,.102,.144),vec3(.19,.34,.52),.2+.68*wave)*(1.-.55*shade);
	sky += vec3(.86,.91,1.)*moon*(.32+sheen)*(.94-.46*shade)+vec3(.45,.57,.72)*glint;
	sky += vec3(.84,.42,.07)*amber*(.4+sheen);
	float pool = smoothstep(-.032,.054,depth);
	vec3 c = mix(earth,sky,pool*smoothstep(-.14,.23,depth));
	return c+vec3(.24,.29,.34)*(1.-smoothstep(.0,.065,abs(depth)))*smoothstep(.51,.82,grit);
}

// The two wheels follow the same bend, with independent wear and small slips.
float wheel(vec2 p, float soil, float grit){
	float side = sign(p.y);
	float offset = 19.*sin(p.x*.008)+8.*sin(p.x*.026)+5.*sin(p.x*.051+side);
	float d = p.y+11.-side*143.+offset+18.*(soil-.5)+4.*(grit-.5);
	float wear = noise_at(vec2(p.x*.012,side*3.1));
	float width = 13.+9.*wear;
	float groove = 1.-smoothstep(4.,width,abs(d));
	float lip = 1.-smoothstep(0.,11.,abs(d+width));
	return (.17*lip-.39*groove)*(.4+.6*smoothstep(.17,.65,wear));
}

vec3 road(vec2 p){
	vec2 q = floor(p*vec2(1.5,.52));
	float gravel = hash(q);
	float grit = noise_at(q*.49);
	float soil = fbm(p*vec2(.029,.049));
	float patch = fbm(p*vec2(.006,.009));
	float verge = smoothstep(390.,591.,abs(p.y)+142.*(soil-.47)+46.*sin(p.x*.024));
	// Skew and warp the sample lattice to break up rows of equally sized clods.
	vec2 dirt = mat2(vec2(.86,.51),vec2(-.51,.86))*(p*vec2(.138,.078));
	dirt += vec2(soil,patch)*2.2+vec2(grit,gravel)*.19;
	float lumps = clay(dirt,grit);
	vec3 c = mix(vec3(.176,.14,.143),vec3(.39,.30,.25),smoothstep(.16,.84,soil));
	c *= .86+.23*patch+.15*(gravel-.5)+.2*(grit-.5)+.56*lumps;
	c *= 1.+wheel(p,soil,grit);
	c = mix(c,vec3(.041,.104,.114)+vec3(.09,.12,.07)*grit,verge);
	float shaft = smoothstep(.37,.78,patch+.08*sin(p.x*.021+p.y*.004));
	c += vec3(.11,.095,.09)*shaft*(.33+soil);
	c += vec3(.24,.23,.21)*smoothstep(.913,.998,gravel)*smoothstep(.52,.74,grit);
	c = wet_ground(c,p,soil,grit,patch);
	float lamp = exp(-length((p-vec2(158.,-437.))*vec2(.010,.006)));
	c += vec3(.91,.44,.085)*lamp*(.74+grit*.54)*lantern_flame(clock);
	c += vec3(.98,.51,.09)*lantern_flame(clock)*exp(-abs(p.x-158.)*.051)*max(0.,-p.y/450.)*grit;
	return c;
}

void fragment(){
	vec2 p = vec2(mod(ground.x+travel,1280.),ground.y);
	vec3 c = road(p);
	if(p.x > 1190.){
		c = mix(c,road(p-vec2(1280.,0.)),smoothstep(1190.,1280.,p.x));
	}
	c *= 1.-.68*smoothstep(420.,675.,abs(p.y));
	EMISSION = pow(max(c,vec3(0.)),vec3(2.2));
	ALBEDO = vec3(.37);
}

void light(){
	float d = max(dot(NORMAL,LIGHT),0.);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.32*d*d+.055*d);
}
