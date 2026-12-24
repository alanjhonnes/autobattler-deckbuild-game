shader_type canvas_item;
uniform float clock;
uniform float field_width = 1280.;
uniform float shore;
uniform float field_height = 500.;
#include "forest_noise.gdshaderinc"

vec3 luminous(vec3 sample_color){
	float hot=max(sample_color.g,sample_color.r);
	return sample_color*smoothstep(.52,.96,hot);
}

void fragment(){
	vec2 p=vec2(UV.x*1280.,(UV.y-.5)*field_height+250.);
	vec3 c=texture(TEXTURE,UV).rgb;
	float edge=abs(p.x-640.)/640.;
	p.x=(UV.x-.5)*field_width+640.;
	float blur=(1.-smoothstep(36.,149.,p.y))*.72+smoothstep(448.,500.,p.y)*.86;
	vec2 d=TEXTURE_PIXEL_SIZE*blur;
	vec3 soft=texture(TEXTURE,UV+d).rgb+texture(TEXTURE,UV-d).rgb;
	d.x=-d.x;
	soft+=texture(TEXTURE,UV+d).rgb+texture(TEXTURE,UV-d).rgb;
	c=mix(c,soft*.25,.57);
	// Scatter light from the actual visible cap rims, veins and spell
	// reflections. This pass runs before sprites and targeting marks.
	vec3 bloom=vec3(0.);
	for(int i=0;i<4;i++){
		vec2 ray=vec2(cos(float(i)*.7854),sin(float(i)*.7854))*TEXTURE_PIXEL_SIZE;
		float spread=2.1+float(i)*.63;
		bloom+=luminous(texture(TEXTURE,UV+ray*spread).rgb);
		bloom+=luminous(texture(TEXTURE,UV-ray*spread).rgb);
	}
	c+=bloom*.079*max(vec3(.0),1.-c);
	// Mist stays low between the great trunks. Keep the deepest shadows
	// and the luminous caps clear of the veil.
	float mist=fbm(vec2((p.x+shore+clock*5.)*.006,p.y*.046));
	float veil=exp(-abs(p.y-196.+mist*47.)*.029)*(.043+.48*mist*mist);
	float opening=smoothstep(.06,.36,c.b);
	c=mix(c,vec3(.27,.57,.69),veil*opening*(1.-edge*.65));
	float x=p.x+p.y*.53+shore+sin(clock*.4)*3.;
	float rays=pow(noise_at(vec2(x*.014,2.)),3.)+.28*noise_at(vec2(x*.062,1.));
	float pool=exp(-abs(p.x+p.y*.53-736.)*.004);
	float beam=exp(-abs(p.x+p.y*.53-724.)*.036);
	float shaft=(.206*rays+.016)*(pool+.61*beam)*(1.-smoothstep(35.,315.,p.y));
	c+=vec3(.58,.88,1.)*(shaft+.084*beam*(1.-smoothstep(25.,303.,p.y)))*(.38+.74*opening);
	float edge_darkening=smoothstep(.47,1.14,length((UV-.5)*vec2(1.68,1.36)));
	c*=1.-.44*edge_darkening*(1.-smoothstep(.42,.92,max(c.g,c.r)));
	COLOR=vec4(c,texture(TEXTURE,UV).a);
}
