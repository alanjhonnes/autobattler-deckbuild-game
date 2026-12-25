shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
uniform float clock;
#include "forest_noise.gdshaderinc"
// Values match the Surface enum used when the forest mesh is built.
const int TRUNK=-4;
const int MOSS=-3;
const int LEAF=-2;
const int ROCK=-1;
const int WOOD=0;
const int CAP=1;
const int GILLS=2;
const int STEM=3;
varying vec3 local;
varying vec3 facing;

void vertex(){
	local=VERTEX;
	facing=NORMAL;
	VERTEX.x+=UV.y*(sin(clock*1.46+VERTEX.x*.034)+.42*sin(clock*2.+VERTEX.y*.16));
}

// The longitudinal coordinates follow each bend in a root, including the
// horizontal branches. Recessed fibres catch less of the skylight.
vec3 timber(vec2 uv, float grain){
	float warp=fbm(uv*vec2(.049,.021));
	float ridge=uv.x*.106+warp*2.9+.34*sin(uv.y*.077+uv.x*.047);
	float fibre=noise_at(vec2(ridge,uv.y*.021));
	float cut=smoothstep(.27,.5,fibre);
	float lip=smoothstep(.5,.71,fibre)*(1.-smoothstep(.75,.94,fibre));
	vec3 color=mix(vec3(.116,.087,.16),vec3(.38,.29,.252),cut);
	color+=vec3(.20,.19,.15)*lip;
	return color*(.34+.62*warp+.33*grain+.21*noise_at(vec2(ridge*4.,uv.y*.09)));
}

vec3 woodland(vec2 p,vec3 n,int kind,float grain,vec3 color,vec2 uv){
	float top=n.y;
	float key=max(0.,dot(n,vec3(.52,.78,-.35)));
	float edge=pow(max(0.,1.-abs(dot(n,vec3(0.,.25,.968)))),3.);
	float tuft=fbm(p*vec2(.085,.127));
	bool trunk=kind==TRUNK;
	if(trunk || kind==WOOD){
		color=timber(uv,grain)*color*2.6;
		color+=vec3(.042,.142,.21)*edge;
	}else if(kind==ROCK){
		color*=.42+.36*grain+.4*tuft;
	}
	vec3 sky=vec3(.39,.56,.77)+key*vec3(.72,.97,.96)+edge*vec3(.21,.44,.54);
	color*=sky;
	if(kind!=LEAF){
		// Moss spreads from upper faces into damp crevices in the bark.
		float coat=kind==MOSS ? 1. : smoothstep(.52,.661,.53*tuft+.14*grain+.37*top);
		float tips=smoothstep(.47,.78,tuft*.74+.51*grain);
		vec3 moss=mix(vec3(.026,.114,.098),vec3(.39,.56,.129),tips);
		color=mix(color,moss*sky*(.45+.89*tuft),coat);
	}else{
		color*=.66+.27*grain+.29*tuft;
	}
	float volume=noise_at(local.xy*.013);
	color*=.64+.64*volume;
	if(trunk){
		// Seams of luminous sap follow distorted fissures in the bark.
		float vein=fbm(uv*vec2(.041,.011)+.18*tuft);
		float crack=abs(vein-.53);
		float sap=smoothstep(.44,.76,volume)*(1.-smoothstep(64.,190.,local.y));
		float lit=(1.-smoothstep(.001,.038,crack))+.43*exp(-crack*14.);
		color+=vec3(.016,.7,.86)*lit*sap*(.9+.14*sin(clock*1.05+uv.y*.039));
	}
	float haze=smoothstep(312.,780.,-local.z);
	vec3 fog=mix(vec3(.063,.14,.265),vec3(.19,.39,.47),1.-smoothstep(0.,173.,local.y));
	color=mix(color,fog,min(.94,haze*(1.10+.23*volume)));
	return max(color,vec3(.0));
}

// Radial cap coordinates are independent of the tilt or size of a mushroom.
vec3 fungus(vec3 tint,vec2 uv,int kind,float pulse){
	float r=length(uv);
	float a=atan(uv.y,uv.x+.0001);
	float ribs=.5+.5*sin(a*32.+sin(a*7.)+r*1.7);
	vec3 hot=mix(tint,vec3(.91,1.,.94),.76);
	if(kind==STEM){
		return mix(tint*.34,hot,uv.y)*(.74+.33*uv.y);
	}
	if(kind==GILLS){
		return mix(tint*.74,hot,.29+.71*ribs)*pulse;
	}
	float rim=smoothstep(.84,.99,r);
	float rays=pow(ribs,3.)*smoothstep(.37,.92,r);
	vec2 spots=uv*4.1;
	float id=hash(floor(spots));
	float spot=(1.-smoothstep(.13,.31,length(fract(spots)-.5)))*step(.58,id);
	vec3 cap=tint*(.19+.79*r+.19*rays);
	cap+=vec3(.095,.14,.21)*(1.-smoothstep(.04,.53,r));
	return mix(cap,hot,max(rim,spot))*(.89+.21*pulse);
}

void fragment(){
	vec2 p=local.xy+local.z*.17;
	float grain=noise_at(p*.49);
	int kind=int(round(UV.x));
	vec3 c;
	if(kind>=CAP){
		float pulse=1.+.13*sin(clock*1.46+local.x*.019);
		vec3 tint=sqrt(COLOR.rgb);
		c=fungus(tint,UV2,kind,pulse);
		ALBEDO=vec3(.035);
	}else{
		c=woodland(p,normalize(facing),kind,grain,sqrt(COLOR.rgb),UV2);
		ALBEDO=vec3(.058)+sqrt(COLOR.rgb)*(.15+.22*grain);
	}
	EMISSION=pow(c,vec3(2.2));
}

void light(){
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*(.053+.34*abs(dot(NORMAL,LIGHT)));
}
