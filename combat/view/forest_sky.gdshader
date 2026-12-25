shader_type spatial;
render_mode unshaded, fog_disabled;
uniform float clock;
uniform float drift;
uniform float field_height = 500.;
uniform float field_width = 1280.;
#include "forest_noise.gdshaderinc"

void fragment(){
	vec2 p=vec2((UV.x-.5)*field_width+640.,((UV.y-.5)*field_height+250.)*1.26);
	float x=p.x+drift;
	float y=p.y;
	float cloud=fbm(vec2(x*.006-clock*.024,y*.023));
	float mist=smoothstep(18.,158.,y+cloud*41.);
	vec3 c=mix(vec3(.09,.17,.32),vec3(.34,.71,.80),.8*mist+.32*cloud);
	// Silhouettes at successively closer depths, fading into the same low
	// luminous haze as the far end of the path.
	for(int i=0;i<3;i++){
		float k=float(i);
		float u=(p.x+drift*(.25+.375*k))*(1.+.1*k)+k*87.+sin(y*.021+k)*13.;
		float span=81.+k*41.;
		float cell=floor(u/span);
		float v=mod(u,span)-span*.5;
		float bend=hash(vec2(cell,k));
		float d=abs(v+(bend-.5)*y*.54+sin(y*.031+cell)*4.);
		float width=span*(.055+.13*bend)+39.*pow(max(0.,(y-75.)/90.),2.);
		float bark=1.-smoothstep(width,width+3.,d);
		float limbs=abs(d+sin(v*.07)*5.-(77.+bend*45.-y)*.72);
		bark=max(bark,1.-smoothstep(1.,7.,limbs));
		vec3 trunk=vec3(.026,.08,.175)+.055*noise_at(vec2(u*.21,y*.009));
		c=mix(c,trunk,bark*(.28+.19*k));
		c=mix(c,vec3(.25,.53,.62),smoothstep(68.,178.,y+cloud*32.)*.43);
	}
	c+=vec3(.12,.21,.24)*exp(-abs(p.x+y*.43-736.)*.006)*(.41+cloud);
	c=mix(c,vec3(.17,.355,.445),smoothstep(95.,144.,y));
	ALBEDO=pow(c,vec3(2.2));
}
