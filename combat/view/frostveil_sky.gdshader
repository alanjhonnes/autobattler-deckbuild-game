shader_type spatial;
render_mode unshaded, fog_disabled;
#include "forest_noise.gdshaderinc"

uniform float field_width;
uniform float field_height;
uniform float clock;
uniform float drift;

void fragment(){
	vec2 p = (UV-.5)*vec2(field_width,field_height)+vec2(640.,280.);
	vec2 sky = p+vec2(drift,0.);
	float d = length(sky-vec2(904.,38.));
	vec3 c = mix(vec3(.042,.079,.128),vec3(.43,.51,.62),smoothstep(-45.,198.,p.y));
	c += vec3(.17,.19,.21)*exp(-d*.019);
	c += .42*smoothstep(.998,1.,hash(floor(sky)))*(1.-smoothstep(0.,133.,p.y));
	// Fine moving vertical folds above a gently curling green lower edge.
	float x = sky.x+clock*3.;
	float crest = 68.+25.*sin(.009*x+clock*.098)+14.*sin(.023*x+clock*.17)+11.*noise_at(vec2(.04*x,clock*.07));
	float rise = crest-p.y;
	float folds = noise_at(vec2(.19*x-.022*p.y,clock*.23));
	float curtain = exp(-abs(rise)*.046)*smoothstep(-6.,5.,rise)*(.38+.62*folds);
	c += vec3(.072,.36,.211)*curtain;
	vec2 lunar = floor(sky-vec2(904.,38.));
	c += vec3(.32,.3,.245)*exp(-abs(d-22.)*.116);
	c = mix(c,vec3(.99,.965,.9)-.22*smoothstep(.36,.67,fbm(lunar*.15)),1.-smoothstep(21.,23.,d));
	vec2 q = (sky+vec2(clock*6.,0.))*vec2(.007,.024);
	float clouds = fbm(q+fbm(q*.87)*1.53);
	c = mix(c,vec3(.24,.29,.36)+.3*clouds,smoothstep(.39,.79,clouds)*.71);
	ALBEDO = pow(c,vec3(2.2));
}
