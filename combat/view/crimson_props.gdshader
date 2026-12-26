shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled;
#include "forest_noise.gdshaderinc"
uniform float clock;
varying vec2 local_pos;

void vertex(){
	local_pos = VERTEX.xy;
	if(UV.x>0.){
		float phase = UV.x*10.-clock*5.+UV.y;
		VERTEX.y += UV.x*(6.*sin(phase)+3.*sin(phase*1.7)-11.+6.*sin(clock*1.2));
		VERTEX.z += 4.*UV.x*cos(phase);
		COLOR.rgb *= .89+.42*cos(phase);
	}
}

void fragment(){
	// Negative UV.x marks discarded gear, positive marks the cloth.
	// Local coordinates keep the soot fixed as the scenery scrolls.
	vec3 pigment = COLOR.rgb;
	if(UV.x!=0.){
		vec2 p = floor(local_pos);
		float soot = noise_at(p*.109)*.7+hash(p)*.3;
		pigment *= .42+.63*smoothstep(.24,.72,soot);
	}
	EMISSION = pigment;
	ALBEDO = pigment*(UV.x!=0. ? .19 : .65);
}

void light(){
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*.26;
}
