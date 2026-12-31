shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled;

#include "forest_noise.gdshaderinc"

uniform float clock;
uniform float stage;
uniform float travel_speed;
uniform float opacity;
varying vec2 screen_pos;

void vertex(){
	screen_pos = (MODELVIEW_MATRIX*vec4(VERTEX,1.)).xy*vec2(1.,-1.)+vec2(640.,280.);
}

void fragment(){
	float near_factor = travel_speed/640.;
	float wind = clock*(8.+near_factor*19.);
	float x = screen_pos.x+stage*travel_speed-wind;
	float y = UV.y*2.-1.;
	float warp = noise_at(vec2(x*.007,travel_speed+clock*.072))-.5;
	vec2 q = vec2(x*.013,y*2.45+warp*1.7+travel_speed);
	float curl = noise_at(q+vec2(clock*.14,-clock*.17));
	float wisps = fbm(q*vec2(1.1,1.6)+vec2(.65,1.5)*curl);
	float band = 1.-smoothstep(.02,.94,abs(y+warp+.41*(curl-.5)));
	float pocket = noise_at(vec2(x*.0045,travel_speed-clock*.043));
	band *= mix(.13,1.,smoothstep(.16,.71,pocket));
	float fade = (1.-smoothstep(.77,1.,abs(y)))*(1.-smoothstep(212.,233.,screen_pos.y));
	ALPHA = opacity*fade*band*smoothstep(.28,.73,wisps);
	ALBEDO = mix(vec3(.128,.19,.29),vec3(.406,.51,.65),curl);
}
