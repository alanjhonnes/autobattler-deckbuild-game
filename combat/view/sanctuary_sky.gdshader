shader_type spatial;
render_mode unshaded, fog_disabled;
#include "forest_noise.gdshaderinc"

uniform float clock;
uniform float drift;
uniform float field_height;
uniform float field_width;

void fragment(){
	vec2 p = floor((UV-.5)*vec2(field_width,field_height)+vec2(640.,308.5));
	float x = p.x+drift;
	float y = p.y;
	float light = exp(-abs(x-640.)*.004);
	float cloud = fbm(vec2(x+clock*3.,y*3.)*.008);
	vec3 c = mix(vec3(.19,.57,.63),vec3(1.,.96,.71),cloud*.62+light*.64);
	for(int i=0;i<3;i++){
		float n = float(i);
		float u = p.x+drift*(1.+n)+n*132.;
		float top = -55.+n*48.+115.*light+115.*fbm(vec2(u*.009,n))-54.*noise_at(vec2(u/32.,n));
		if(y>top){
			float foliage = fbm(vec2(u,y)*.062);
			c = mix(vec3(.38,.69,.65),vec3(.035,.29,.31),n*.5);
			c += vec3(.13,.16,.06)*foliage+vec3(.21,.23,.07)*exp((top-y)*.09);
			c += vec3(.15,.18,.15)*light;
		}
	}
	// Water sheets break into vertical ribbons before disappearing into spray.
	float pos = abs(mod(p.x+drift*3.,1280.)-640.);
	float distance_to_fall = min(abs(pos-270.)-39.,abs(pos-503.)-14.);
	float fall = fbm(vec2(pos*.24,(y-clock*95.)*.018));
	float lip = 55.+24.*step(420.,pos)+4.*noise_at(vec2(pos*.18,2.));
	if(y>lip-11. && distance_to_fall<18.){
		float ledge = smoothstep(lip-11.,lip-2.,y+fall*5.)*(1.-smoothstep(2.,18.,distance_to_fall));
		c = mix(c,vec3(.09,.36,.32)+fall*.1,ledge);
	}
	if(y>lip){
		float sheet = 1.-smoothstep(-10.,5.,distance_to_fall+fall*14.);
		c = mix(c,vec3(.42,.77,.78)+vec3(.49,.27,.21)*fall,sheet);
	}
	float mist = smoothstep(86.,167.,y+cloud*18.);
	c = mix(c,vec3(.68,.94,.85),mist*.84);
	ALBEDO = pow(c,vec3(2.2));
}
