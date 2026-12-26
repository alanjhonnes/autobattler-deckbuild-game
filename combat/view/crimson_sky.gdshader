shader_type spatial;
render_mode unshaded, fog_disabled;
#include "forest_noise.gdshaderinc"
uniform float field_width;
uniform float field_height;
uniform float drift;
uniform float clock;

void fragment(){
	vec2 p = floor((UV-.5)*vec2(field_width,field_height)+vec2(640.,280.));
	float x = p.x+drift;
	float y = p.y;
	float sun = length(vec2(x-738.,y-88.));
	float clouds = fbm(vec2((x-clock*6.)*.005,y*.041));
	vec3 c = mix(vec3(.235,.09,.20),vec3(.98,.27,.18),smoothstep(-42.,115.,y+clouds*37.));
	c += vec3(.63,.43,.16)*exp(-sun*.006);
	c = mix(c,vec3(1.,.91,.58),1.-smoothstep(53.,54.,sun));
	c = mix(c,vec3(.37,.085,.18),smoothstep(.46,.81,clouds)*(.76-.32*smoothstep(25.,102.,y)));
	for(int i=0;i<3;i++){
		float n = float(i);
		float u = p.x+drift*(2.+n)+n*849.;
		float ridge = 159.+n*32.-fbm(vec2(u*.006,n))*95.;
		if(y>ridge){
			c = mix(vec3(.72,.23,.24),vec3(.28,.105,.17),n*.5);
			c += vec3(.37,.17,.06)*exp(-sun*.007);
		}
	}
	ALBEDO = pow(c,vec3(2.2));
}
