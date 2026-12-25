shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
uniform float clock;
uniform float travel;
#include "forest_noise.gdshaderinc"
varying vec2 world;

void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

// Distance to a broken joint, stone elevation and direction of its bevel.
vec3 paving(vec2 p){
	vec2 cell=floor(p), uv=fract(p);
	float first=8., second=8., height=0., face=0.;
	for(int y=-1;y<=1;y++){
		for(int x=-1;x<=1;x++){
			vec2 offset=vec2(float(x),float(y));
			float id=hash(cell+offset);
			vec2 center=offset+.16+.68*vec2(id,hash(cell+offset+14.7));
			vec2 delta=center-uv;
			float d=dot(delta,delta);
			if(d<first){
				second=first;
				first=d;
				face=delta.y+.36*delta.x;
				height=id;
			}else{
				second=min(second,d);
			}
		}
	}
	return vec3(sqrt(second)-sqrt(first),height,face);
}

vec4 path_color(vec2 p){
	float z=p.y;
	float soil=fbm(p*vec2(.024,.014));
	float grit=noise_at(p*vec2(.39,.21));
	float edge=abs(mod(p.x,1280.)-640.)/640.;
	float bank=smoothstep(130.,517.,abs(z+17.+sin(p.x*.021)*37.)+soil*36.);
	float clumps=fbm(p*vec2(.057,.027));
	float moss=smoothstep(.49,.68,soil*.51+edge*.13+bank*.26+clumps*.28+grit*.062);
	vec3 earth=mix(vec3(.14,.105,.118),vec3(.46,.345,.254),soil);
	vec3 stone=paving(p*vec2(.032,.017)+.33*soil+.14*clumps+.031*grit);
	float joint=stone.x-.1*grit;
	float slab=smoothstep(.51,.77,soil*.37+.46*stone.y+.18*(1.-bank)+.071*clumps);
	float rim=1.-smoothstep(.04,.18,joint);
	vec3 rock=mix(vec3(.145,.146,.186),vec3(.33,.34,.36),.13*soil+.48*stone.y+.31*grit);
	rock*=.63+.37*smoothstep(.0,.055,joint)+rim*stone.z*.66;
	earth=mix(earth,rock,slab);
	vec3 greens=mix(vec3(.044,.113,.073),vec3(.21,.38,.105),clumps);
	vec3 c=mix(earth,greens*(.56+.81*grit),moss);
	c*=.69+.34*soil+.33*grit;
	// Canopy shadows break into cool pools of moonlight on damp stones.
	float leaves=fbm(p*vec2(.012,.007)+vec2(sin(clock*.61)*.061,0.));
	float moon=smoothstep(.39,.70,leaves)*(.93+.07*sin(clock*.75));
	c*=vec3(.52,.64,.84)+vec3(.67,.85,.89)*moon;
	c+=vec3(.037,.096,.15)*moon*(.23+.77*slab);
	c+=vec3(.08,.14,.17)*moon*slab*rim*max(0.,stone.z);
	vec2 scatter=p*vec2(.038,.031);
	float leaf=hash(floor(scatter));
	vec2 uv_leaf=fract(scatter)-.5;
	uv_leaf.y+=uv_leaf.x*sin(leaf*2400.)*.71;
	if(leaf>.73 && length(uv_leaf*vec2(.75,1.52))<.19){
		c+=mix(vec3(.49,.29,.053),vec3(.1,.24,.019),grit)*(.51+moon);
	}
	c*=1.-.39*edge*edge;
	c*=1.-.50*bank;
	// Leave enough moss and leaf litter visible to ground the distant roots.
	float mist=smoothstep(446.,922.,-z+soil*41.);
	c=mix(c,vec3(.17,.355,.445),mist);
	return vec4(c,grit);
}

void fragment(){
	vec2 p=vec2(mod(world.x+travel,1280.),world.y);
	vec4 ground=path_color(p);
	// Crossfade the noise at the boundary as the repeating path crosses the camera.
	if(p.x>1200.){
		ground=mix(ground,path_color(p-vec2(1280.,0.)),smoothstep(1200.,1280.,p.x));
	}
	EMISSION=pow(ground.rgb,vec3(2.2));
	ALBEDO=vec3(.17+.20*ground.a);
}

void light(){
	float d=max(dot(NORMAL,LIGHT),0.);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*(.31*d*d+.05*d);
}
