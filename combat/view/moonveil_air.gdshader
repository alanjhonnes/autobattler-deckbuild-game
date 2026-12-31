shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never;
#include "forest_noise.gdshaderinc"
#include "moonveil_illumination.gdshaderinc"

uniform float clock;
uniform float stage;
uniform bool near_mist;
varying vec2 frame;

void vertex(){
	frame = (MODELVIEW_MATRIX*vec4(VERTEX,1.)).xy*vec2(1.,-1.)+vec2(640.,280.);
}

// Feathered openings in the canopy cast differently sized shafts.
float shaft(float x, float center, float radius){
	return 1.-smoothstep(.18,1.,abs(x-center)/radius);
}

void fragment(){
	vec2 p = frame;
	float moon = moonveil_moon(stage*9.);
	float y = p.y-45.;
	float x = p.x-moon+.68*y;
	float fade = 1.-smoothstep(150.,176.,p.y);
	float rays = 0.;
	if(!near_mist){
		float aperture = x/(1.+.0015*y)+2.6*sin(clock*.56+x*.026);
		float beams = .83*shaft(aperture,-83.,24.)+.51*shaft(aperture,-49.,6.)
			+shaft(aperture,24.,15.)+.54*shaft(aperture,43.,5.)
			+.69*shaft(aperture,97.,26.)+.35*shaft(aperture,-178.,34.);
		float fine = noise_at(vec2(aperture*.14,clock*.14));
		rays = beams*(.23+.15*fine)*smoothstep(5.,94.,p.y)*fade;
	}
	// Separate flowing banks slide past each other and the trunks.
	float u = p.x+stage*(near_mist ? 363. : 173.)-clock*(near_mist ? 17. : 9.);
	float height = near_mist ? 158. : 136.;
	float warp = noise_at(vec2(u*.007,clock*.094));
	float dy = p.y-height+32.*(warp-.5);
	float mist = 0.;
	if(abs(dy)<65.){
		vec2 q = vec2(u*.012,dy*.063+clock*.066);
		float wisp = fbm(q+vec2(warp,1.65*noise_at(q*.53+clock*.065)));
		float bank = 1.-smoothstep(0.,near_mist ? 28. : 54.,abs(dy));
		mist = bank*fade*smoothstep(.28,.75,wisp)*(near_mist ? .31 : .37);
	}
	float glow = exp(-abs(x)*.005);
	vec3 fog = mix(vec3(.055,.214,.39),vec3(.19,.47,.78),glow);
	vec3 silver = vec3(.42,.71,1.);
	ALPHA = min(.75,mist+rays);
	ALBEDO = mix(fog,silver,rays/max(.001,mist+rays));
}
