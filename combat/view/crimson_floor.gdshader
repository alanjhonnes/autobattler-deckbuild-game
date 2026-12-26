shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "forest_noise.gdshaderinc"
uniform float travel;
varying vec2 world;

void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

vec3 soil(vec2 p){
	float grit = fbm(p*vec2(.066,.037));
	float earth = fbm(p*vec2(.009,.013));
	float rim = smoothstep(260.,550.,abs(p.y)+earth*112.);
	float light = exp(-abs(world.x-725.+grit*190.-95.)*.004);
	vec3 c = mix(vec3(.205,.128,.175),vec3(.555,.314,.212),earth);
	c *= .63+.47*grit;
	// Paired wheel ruts with gold light on their raised edges.
	float track = abs(abs(p.y+sin(p.x*.00491)*55.+grit*20.)-246.);
	c *= 1.-.24*(1.-smoothstep(4.,17.,track));
	c += vec3(.09,.045,.02)*(1.-smoothstep(0.,5.,abs(track-16.)))*grit;
	float chips = noise_at(floor(p*vec2(.31,.18)));
	c *= 1.-.21*smoothstep(.74,.93,chips);
	c += vec3(.15,.08,.04)*smoothstep(.72,.88,grit);
	c = mix(c,vec3(.21,.085,.119),rim*.79);
	c += vec3(.24,.12,.045)*light*(.29+smoothstep(.49,.79,grit));
	c += vec3(.39,.14,.032)*smoothstep(358.,550.,-p.y)*(.42+grit);
	// Ragged borders of ash surround the deeper charcoal burns.
	float burn = noise_at(p*vec2(.006,.004)+19.)+.27*(earth-.5)+.28*(grit-.5);
	float edge = smoothstep(.42,.58,burn)-smoothstep(.58,.71,burn);
	c += vec3(.061,.032,.027)*edge*grit;
	float charred = smoothstep(.54,.76,burn)*mix(.59,.94,smoothstep(75.,335.,abs(p.y)));
	vec3 coal = mix(vec3(.073,.054,.087),vec3(.245,.164,.174),grit);
	c = mix(c,coal,charred);
	return c;
}

void fragment(){
	vec2 p = floor(vec2(mod(world.x+travel,1280.),world.y));
	vec3 c = soil(p);
	if(p.x>1180.){
		c = mix(c,soil(p-vec2(1280.,0.)),smoothstep(1180.,1280.,p.x));
	}
	EMISSION = pow(c,vec3(2.2));
	ALBEDO = vec3(.26);
}

void light(){
	float d = max(dot(NORMAL,LIGHT),0.);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.31*d*d+.05*d);
}
