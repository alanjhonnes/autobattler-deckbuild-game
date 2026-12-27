shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "steppe_weather.gdshaderinc"
uniform float travel;
uniform float clock;
varying vec2 world;

void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

vec3 sward(vec2 p){
	float rim = smoothstep(160.,535.,abs(p.y));
	float patch = fbm(p*vec2(.007,.009));
	float tufts = fbm(p*vec2(.032,.063));
	float straw = hash(floor(p*vec2(.27,.37)));
	float tips = floor(tufts*5.)*.2;
	float wear = patch+.45*(tufts-.5)+.1*straw-.32*rim;
	vec3 turf = mix(vec3(.292,.43,.152),vec3(.745,.794,.312),tips+.15*straw+.24*(.55-patch));
	vec3 clay = mix(vec3(.54,.382,.226),vec3(.795,.65,.396),tufts+.16*straw);
	vec3 c = mix(turf,clay,smoothstep(.59,.84,wear));
	c *= 1.+.073*(straw-.5);
	c += vec3(.12,.108,.016)*smoothstep(.57,.86,tufts)*rim;
	float strokes = noise_at(floor(p*vec2(.13,.27)));
	c += vec3(.115,.09,.041)*smoothstep(.84,.99,strokes)*straw;
	float far = smoothstep(274.,553.,-p.y);
	c *= 1.-.34*smoothstep(385.,687.,p.y);
	c = mix(c,vec3(.81,.875,.356),far*.42);
	return c;
}

void fragment(){
	vec2 p = floor(vec2(mod(world.x+travel,1280.),world.y));
	vec3 c = sward(p);
	if(p.x>1170.){
		c = mix(c,sward(p-vec2(1280.,0.)),smoothstep(1170.,1280.,p.x));
	}
	c *= cloud_light(p,clock);
	EMISSION = pow(c,vec3(2.2));
	ALBEDO = vec3(.37);
}

void light(){
	float d = max(dot(NORMAL,LIGHT),0.);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.32*d*d+.055*d);
}
