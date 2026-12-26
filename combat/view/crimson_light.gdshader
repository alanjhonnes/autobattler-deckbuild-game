shader_type canvas_item;
#include "forest_noise.gdshaderinc"
uniform float field_width;
uniform float field_height;
uniform float clock;
uniform float shore;

void fragment(){
	vec2 p = (UV-.5)*vec2(field_width,field_height);
	vec4 scene = texture(TEXTURE,UV);
	float dust = fbm(vec2((p.x+shore-clock*29.)*.006,p.y*.035+clock*.17));
	float mist = exp(-abs(p.y+101.+dust*30.)*.026);
	vec3 c = mix(scene.rgb,vec3(1.,.49,.24),mist*dust*.69);
	c *= 1.-.51*smoothstep(.46,1.19,length(p/vec2(770.,365.)));
	COLOR = vec4(c,scene.a);
}
