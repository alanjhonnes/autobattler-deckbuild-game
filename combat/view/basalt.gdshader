shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "forest_noise.gdshaderinc"
uniform float travel;
uniform float clock;
varying vec2 world;

void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

vec3 basalt(vec2 p){
	float grit = fbm(p*vec2(.039,.023));
	vec2 grid = p/vec2(82.,114.)+.16*grit;
	float first = 9.;
	float second = 9.;
	float value = 0.;
	for(int i=-1;i<=1;i++){
		for(int j=-1;j<=1;j++){
			vec2 cell = floor(grid)+vec2(float(i),float(j));
			float seed = hash(cell);
			vec2 delta = cell+.12+.76*vec2(seed,hash(cell+6.))-grid;
			float d = dot(delta,delta);
			second = min(second,max(first,d));
			if(d<first){
				first = d;
				value = seed;
			}
		}
	}
	float gap = second-first;
	float bank = smoothstep(285.,571.,abs(p.y));
	float joint = 1.-smoothstep(.005,.047,gap);
	vec3 c = vec3(.235,.18,.215)*(.51+.48*grit+.37*value);
	c += vec3(.085,.045,.028)*noise_at(p*.005);
	c *= 1.-joint*.57-.34*bank;
	c += vec3(.115,.063,.052)*smoothstep(.02,.05,gap)*(1.-smoothstep(.05,.12,gap))*grit;
	float molten = smoothstep(.38,.79,noise_at(p*.008)+.12*sin(clock*1.6+value));
	c += vec3(1.,.246,.024)*bank*(molten*(joint+.37*exp(-gap*6.))+.29*grit);
	c += vec3(.55,.125,.024)*exp(-(p.y+560.)*.017);
	return c;
}

void fragment(){
	vec2 p = floor(vec2(mod(world.x+travel,1280.),world.y));
	vec3 c = basalt(p);
	if(p.x>1190.){
		c = mix(c,basalt(p-vec2(1280.,0.)),smoothstep(1190.,1280.,p.x));
	}
	EMISSION = pow(c,vec3(2.2));
	ALBEDO = vec3(.24);
}

void light(){
	float d = max(dot(NORMAL,LIGHT),0.);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.31*d*d+.05*d);
}
