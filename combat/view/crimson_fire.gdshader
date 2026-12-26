shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;
#include "forest_noise.gdshaderinc"
uniform float clock;
uniform float seed;

void fragment(){
	// Local coordinates in design pixels, measured up from the charred beams.
	vec2 p = floor(vec2(UV.x,1.-UV.y)*vec2(206.,192.))-vec2(71.,20.);
	float t = clock+seed;
	float h = max(0.,p.y);
	float drift = h*(.23+.075*sin(t*1.3-h*.05));
	vec2 air = vec2(p.x-drift,h-clock*34.)*.036+seed;
	float billow = fbm(air);
	float axis = p.x-drift+(billow-.5)*(18.+.34*h);
	float density = 1.-smoothstep(.12,1.,abs(axis)/(12.+.29*h));
	float smoke = density*smoothstep(.21,.7,billow)*smoothstep(5.,35.,h)*(1.-smoothstep(76.,163.,h));
	float noise = fbm(vec2(p.x-h*.16,h-clock*61.)*vec2(.104,.05)+seed);
	float fuel = 1.-abs(p.x-h*.19)/30.-h/51.+(noise-.49)*1.54+.09*sin(t*8.);
	float flame = smoothstep(-.06,.06,fuel)*smoothstep(-3.,5.,p.y);
	float glow = exp(-length((p-vec2(4.,13.))*vec2(.048,.039)))*(.69+.31*noise);
	vec3 soot = mix(vec3(.19,.09,.14),vec3(.43,.21,.21),billow);
	vec3 fire = mix(vec3(1.,.24,.015),vec3(1.,.93,.43),smoothstep(.04,.67,fuel));
	float veil = smoke*.94+glow;
	vec3 c = (soot*smoke*.94+vec3(1.,.34,.06)*glow)/max(veil,.001);
	ALBEDO = pow(mix(c,fire,flame),vec3(2.2));
	ALPHA = mix(min(veil,1.),1.,flame)*smoothstep(-19.,-4.,p.y);
}
