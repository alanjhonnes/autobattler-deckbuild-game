shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "forest_noise.gdshaderinc"
#include "frostveil_weather.gdshaderinc"

uniform float travel;
uniform float clock;
uniform float stage;
uniform bool roadside = false;
varying vec2 ground;
varying float height;
varying vec3 slope_normal;

void vertex(){
	ground = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	height = VERTEX.y;
	slope_normal = NORMAL;
}

// The broad current carries smaller curls that shear past each other.
// Fade before the wrap so each wisp crosses the travel seam intact.
float road_mist(vec2 p, float t){
	float wind = 84.*t+29.*sin(.91*t)+12.*sin(1.63*t);
	vec2 q = vec2(wrapped_x(p.x-wind),p.y-46.*sin(.65*t));
	float edge = 1.-smoothstep(.32,1.,length(q/vec2(570.,201.)));
	if(edge<=0.){ return 0.; }
	vec2 flow = q*vec2(.006,.013);
	float lift = noise_at(flow+vec2(-.31*t,.24*t))-.5;
	float eddy = noise_at(flow*1.74+vec2(.39*t,lift*2.-.32*t))-.5;
	flow += vec2(eddy*.77,lift*1.54+eddy*.61);
	float veil = fbm(flow*vec2(1.24,2.3)-vec2(.46*t,.09*t));
	float threads = noise_at(flow*vec2(2.3,7.)-vec2(1.53*t,0.));
	return edge*smoothstep(.29,.77,veil)*(.48+.52*threads);
}

float rut(float dist, float width){
	float d = abs(dist)/width;
	return -.143*(1.-smoothstep(.32,1.,d))+.091*(1.-smoothstep(.0,.64,abs(d-1.13)));
}

float spindrift(vec2 p, float time){
	// Keep the moving plume in one continuous coordinate system as it wraps.
	float x = wrapped_x(p.x-212.*time-43.*sin(time*1.4));
	float z = p.y-92.-295.*sin(time*.29)+22.*sin(.012*x+time*2.);
	vec2 q = vec2(x,z);
	float envelope = 1.-smoothstep(.19,1.,length(q/vec2(497.,137.)));
	if(envelope<=0.){ return 0.; }
	float cloud = fbm(q*vec2(.008,.032)+vec2(time*.51,time*.18));
	float streak = noise_at(q*vec2(.021,.16)+cloud*1.5);
	float spray = noise_at(q*vec2(.061,.29)-vec2(time*4.,0.));
	return envelope*(.43+.57*smoothstep(-.6,.76,sin(time*2.1)))*
		smoothstep(.22,.75,cloud)*(.19+.61*streak+.5*smoothstep(.73,.91,spray));
}

vec3 snow(vec2 p){
	// Skew wind-packed ridges across the pass. The dark side of each
	// ridge breaks into grit where loose powder has blown away.
	float gust = fbm(p*vec2(.008,.012));
	vec2 q = vec2(p.x,p.y+.265*p.x+gust*51.+22.*sin(p.x*.013));
	float dune = fbm(q*vec2(.008,.029));
	float crust = fbm(q*vec2(.052,.127));
	float grain = hash(floor(p*vec2(1.5,.52)));
	float slope = dune+.24*(crust-.5)+.06*(grain-.5);
	float drift = smoothstep(.25,.82,slope);
	vec3 c = mix(vec3(.272,.329,.41),vec3(.551,.62,.704),.52*drift+.48*gust);
	c += .126*(crust-.48)+.07*(grain-.5);
	c += vec3(.088,.098,.105)*smoothstep(.61,.85,slope);
	float grit = smoothstep(.62,.77,crust*.55+.45*(1.-dune));
	c *= 1.-grit*.43;
	float pack = fbm(p*vec2(.014,.017)+.63*dune);
	float chips = noise_at(p*vec2(.23,.14));
	c += .115*(pack-.46)+.065*(chips-.5);
	c += vec3(.147,.158,.17)*smoothstep(.56,.78,pack+.24*(crust-.5));
	c *= 1.-.23*smoothstep(.68,.88,chips+.35*(.5-pack));
	// Two wandering wheel grooves with broken, wind-filled edges.
	float center = 51.+26.*sin(.007*p.x)+14.*sin(.016*p.x)+6.*noise_at(vec2(.046*p.x,2.));
	float lane = p.y-center+5.*(chips-.5);
	float wear = noise_at(vec2(.014*p.x,step(0.,lane)*9.));
	float groove = rut(lane+114.,11.+6.*crust)+rut(lane-116.-6.*sin(.023*p.x),12.+6.*pack);
	c += groove*smoothstep(.12,.68,.58*wear+.42*(1.-pack)+.18*(grain-.5));
	float glint = smoothstep(.967,1.,grain)*smoothstep(.48,.82,crust);
	c += vec3(.48,.61,.67)*glint*(.65+.35*sin(p.x*.7+clock*2.));
	return c;
}

void fragment(){
	vec2 p = vec2(mod(ground.x+(roadside ? stage*1280. : travel),1280.),ground.y);
	vec3 c = snow(p);
	if(p.x>1160.){c = mix(c,snow(p-vec2(1280.,0.)),smoothstep(1160.,1280.,p.x));}
	c *= 1.-.22*smoothstep(392.,680.,abs(p.y));
	if(roadside){
		float crest = smoothstep(.0,12.,height);
		float shade = smoothstep(403.,492.,-p.y);
		c += crest*(.159-.174*shade+dot(normalize(slope_normal),vec3(-.17,.04,.096)));
	}
	float left = length(vec2(wrapped_x(p.x-166.),(p.y+390.)*.62));
	float right = length(vec2(wrapped_x(p.x-1115.),(p.y+390.)*.53));
	c += vec3(.52,.31,.096)*(exp(-left*.012)*flame(clock)+exp(-right*.026)*flame(clock+2.));
	float mist = road_mist(p-vec2(218.,-176.),clock*.83)
		+road_mist(p-vec2(776.,32.),clock+3.7)
		+road_mist(p-vec2(94.,295.),clock*1.23+6.4);
	float powder = spindrift(p,clock)+spindrift(p,clock*.83+11.7);
	c = mix(c,vec3(.88,.91,.95),min(.65,.43*mist+.82*powder));
	EMISSION = pow(max(c,vec3(0.)),vec3(2.2));
	ALBEDO = vec3(.45);
}

void light(){
	float d = max(dot(NORMAL,LIGHT),0.);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.32*d*d+.055*d);
}

