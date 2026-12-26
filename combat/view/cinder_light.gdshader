shader_type canvas_item;
#include "forest_noise.gdshaderinc"
uniform float clock;
uniform float shore;
uniform float field_height;
uniform float field_width;

void fragment(){
	vec2 p = (UV-.5)*vec2(field_width,field_height);
	// Refract only the scenery just above the river. Actors are composited later.
	float altitude = -108.-p.y;
	float band = smoothstep(-9.,3.,altitude)*(1.-smoothstep(9.,54.,altitude));
	vec2 sample_uv = UV;
	if(band>0.){
		vec2 air = vec2((p.x+shore-clock*24.)*.053,(p.y+clock*39.)*.105);
		float ripple = noise_at(air)-.5+.46*(noise_at(air*2.3)-.5);
		vec2 bend = vec2(4.6*ripple,1.7*(noise_at(air+17.)-.5));
		sample_uv += band*bend/vec2(field_width,field_height);
	}
	vec4 scenery = texture(TEXTURE,sample_uv);
	vec3 c = scenery.rgb;
	float edge = smoothstep(.53,1.24,length(p/vec2(730.,395.)));
	c *= 1.-.48*edge;
	c += vec3(.16,.035,.006)*exp(-abs(p.y+101.)*.028);
	// Backlit sheets of fine ash skim the river and the foreground rocks.
	float wind = clock-.52*cos(clock*1.1)-.075*cos(clock*2.6);
	float near_bank = smoothstep(110.,235.,p.y);
	float x = p.x+shore-wind*mix(86.,178.,near_bank);
	float y = p.y-mix(-83.,222.,near_bank)+12.*sin(x*.009+clock);
	float dust = fbm(vec2(x*.006,y*.046+clock*.27));
	float veil = smoothstep(.32,.78,dust)*exp(-abs(y)*.027);
	c = mix(c,vec3(.97,.49,.25),veil*.35);
	COLOR = vec4(c,scenery.a);
}
