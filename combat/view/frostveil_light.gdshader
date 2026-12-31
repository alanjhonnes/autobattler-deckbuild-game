shader_type canvas_item;
#include "frostveil_weather.gdshaderinc"

uniform float clock;
uniform float field_width;
uniform float field_height;
uniform float travel;

vec3 glow(vec2 p,float radius,float t){
	float r = length(vec2(wrapped_x(p.x),p.y))/radius;
	return flame(t)*(vec3(.221,.112,.036)*exp(-r*r)+vec3(.47,.29,.11)*exp(-r*3.6));
}

void fragment(){
	vec4 scene = texture(TEXTURE,UV);
	vec2 p = (UV-.5)*vec2(field_width,field_height)+vec2(640.+travel,280.);
	vec3 c = scene.rgb*(1.-.23*smoothstep(.37,.72,length(UV-.5)));
	c += glow(p-vec2(166.,119.),60.,clock);
	c += glow(p-vec2(1115.,231.),38.,clock+2.);
	COLOR = vec4(c,scene.a);
}

