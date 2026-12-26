shader_type canvas_item;
uniform float clock;
uniform float field_height;
uniform float field_width;
#include "forest_noise.gdshaderinc"

void fragment(){
	vec2 p = (UV-.5)*vec2(field_width,field_height);
	vec3 c = texture(TEXTURE,UV).rgb;
	float shaft = noise_at(vec2((p.x+.36*p.y)*.016,clock*.08));
	float edge = smoothstep(.48,1.25,length(p/vec2(700.,370.)));
	c += vec3(.145,.129,.065)*shaft*shaft*(1.-smoothstep(-205.,140.,p.y));
	COLOR = vec4(c*(1.-.55*edge),texture(TEXTURE,UV).a);
}
