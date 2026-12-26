shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform float clock;

void vertex(){
	if(UV.y>0.){
		float gust = .57*sin(clock*1.1)+.195*sin(clock*2.6);
		float phase = UV.x*8.-clock*6.+UV.y*.01;
		float fold = sin(phase)+.34*sin(phase*2.2+clock);
		VERTEX.y += UV.x*(4.*fold-6.+6.*gust);
		VERTEX.z += UV.x*3.*cos(phase);
		COLOR.rgb *= .8+.33*cos(phase);
	}
}

void fragment(){
	ALBEDO = COLOR.rgb;
}
