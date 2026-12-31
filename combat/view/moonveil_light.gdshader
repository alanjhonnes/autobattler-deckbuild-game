shader_type canvas_item;
#include "moonveil_illumination.gdshaderinc"

uniform float clock;
uniform float field_width;
uniform float field_height;
uniform float travel;

void fragment(){
	vec4 scene = texture(TEXTURE,UV);
	vec2 p = (UV-.5)*vec2(field_width,field_height)+vec2(640.,280.);
	float edge = smoothstep(.36,.71,length(UV-.5));
	vec3 c = scene.rgb*(1.-.24*edge);
	// Broad amber scattering around a much smaller, hot glass lantern.
	vec2 offset = vec2(mod(p.x+travel-158.+640.,1280.)-640.,p.y-128.);
	float lamp = length(offset);
	float halo = exp(-dot(offset,offset)*.00024);
	float core = exp(-lamp*.066);
	// Tint the scattered light where the lantern passes in front of blue mist.
	c *= vec3(1.,1.-.19*halo,1.-.56*halo);
	c += lantern_flame(clock)*(vec3(.33,.137,.019)*halo+vec3(.88,.52,.12)*core);
	COLOR = vec4(c,scene.a);
}
