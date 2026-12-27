shader_type canvas_item;
uniform float field_width;
uniform float field_height;
uniform float travel;
uniform float shore;
uniform float clock;

void fragment(){
	vec4 scene = texture(TEXTURE,UV);
	vec2 p = (UV-.5)*vec2(field_width,field_height);
	float edge = smoothstep(.65,1.28,length(p/vec2(740.,357.)));
	vec3 c = scene.rgb*(1.-.24*edge);
	c += vec3(.078,.054,.012)*exp(-length((p-vec2(347.,-310.))*vec2(.0027,.0054)));
	COLOR = vec4(c,scene.a);
}
