shader_type spatial;
render_mode unshaded, fog_disabled;
#include "forest_noise.gdshaderinc"
#include "moonveil_illumination.gdshaderinc"

uniform float field_width;
uniform float field_height;
uniform float drift;
uniform float clock;

void fragment(){
	vec2 p = (UV-.5)*vec2(field_width,field_height)+vec2(640.,280.);
	// The moon has its own long orbit, independent of the repeating road.
	vec2 moon = vec2(moonveil_moon(drift),45.);
	vec2 delta = p-moon;
	float d = length(delta);
	vec2 sky = floor(p+vec2(drift,0.));
	float dawn = smoothstep(-16.,166.,p.y);
	vec3 c = mix(vec3(.001,.005,.032),vec3(.033,.17,.43),dawn);
	c += vec3(.043,.105,.23)*exp(-d*.013);
	float star = hash(sky);
	c += vec3(.46,.72,.99)*smoothstep(.9975,1.,star)*(1.-dawn);
	vec2 q = sky*vec2(.015,.042)+vec2(clock*.025,0.);
	float cloud = fbm(q+fbm(q*1.9)*.6);
	c += vec3(.072,.16,.32)*smoothstep(.48,.8,cloud)*(.18+dawn);
	c += vec3(.23,.36,.52)*exp(-abs(d-20.)*.097);
	if(d < 22.){
		float maria = fbm(floor(delta)*.18);
		vec3 disc = vec3(1.,.998,.94)-vec3(.31,.26,.17)*smoothstep(.43,.72,maria);
		c = mix(disc,c,smoothstep(20.,22.,d));
	}
	ALBEDO = c;
}
