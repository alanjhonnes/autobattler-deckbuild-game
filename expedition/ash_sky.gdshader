shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://combat/view/forest_noise.gdshaderinc"

uniform float clock;
uniform float drift;
uniform float field_height;
uniform float field_width;

// Each fragment of lava follows a ballistic arc, then cools as it falls.
vec3 ejecta(vec2 p, float age, float cycle){
	vec3 light = vec3(0.);
	for(int i=0;i<36;i++){
		vec2 seed = vec2(float(i)+1.,cycle);
		float t = age-.65*hash(seed);
		if(t<0. || t>1.75){ continue; }
		vec2 velocity = vec2(151.*(hash(seed+4.)-.5),59.+87.*hash(seed+9.));
		vec2 pos = vec2(23.*(hash(seed+13.)-.5),0.)+velocity*t+vec2(9.,-91.)*t*t;
		vec2 streak = (velocity+vec2(18.,-182.)*t)*.045;
		vec2 delta = p-pos;
		delta += streak*clamp(-dot(delta,streak)/max(.01,dot(streak,streak)),0.,1.);
		float d = length(delta);
		float hot = 1.-smoothstep(.55,1.75,t);
		light += vec3(1.,.28+.52*hot,.09)*hot*(1.-smoothstep(.45,1.55,d)+.38*exp(-d*.48));
	}
	return light;
}

void fragment() {
	vec2 p = floor((UV-.5)*vec2(field_width,field_height)+vec2(640.,280.));
	float x = p.x+drift;
	float y = p.y;
	float wind = clock-.52*cos(clock*1.1)-.075*cos(clock*2.6);
	float ash = fbm(vec2(x-wind*8.,y)*vec2(.006,.025));
	float heat = smoothstep(-50.,130.,y+90.*ash);
	vec3 c = mix(vec3(.18,.105,.21),vec3(1.,.46,.16),heat);
	c += vec3(.45,.44,.19)*exp(-length(vec2(x-365.,y-86.))*.012);
	c *= 1.-.55*smoothstep(.5,.73,ash);

	// Wind shears the rising plume to the right of the crater.
	float dx = x-694.;
	float h = 55.-y;
	// One burst per cycle, with a different delay and spray each time.
	float cycle = floor(clock/17.);
	float age = mod(clock,17.)-4.5-3.*hash(vec2(cycle,0.));
	float flare = smoothstep(-.65,.1,age)*(1.-smoothstep(.5,2.3,age));
	float smoke = smoothstep(0.,.9,age)*(1.-smoothstep(1.4,4.6,age));
	float cloud = fbm(vec2(dx-wind*15.,y+clock*8.)*.032);
	float plume = abs(dx-h*(1.75+.16*sin(clock*1.1-h*.033)))-h*1.28-15.-80.*(cloud-.45);
	plume -= smoke*(17.+26.*cloud);
	c = mix(c,vec3(.22,.105,.16)+.16*cloud,(1.-smoothstep(-6.,10.,plume))*smoothstep(-8.,8.,h));
	float glow = length(vec2(dx*.56,h));
	c += vec3(1.4,.38,.055)*exp(-glow*.055);
	c += vec3(1.25,.46,.09)*flare*exp(-glow*.027);
	if(age>0. && age<2.4 && abs(dx)<180. && h<75. && h> -85.){
		float jet = flare*(36.+42.*(cloud-.5))-h;
		float core = abs(dx-h*.16)+12.*(cloud-.5);
		c += vec3(1.,.65,.22)*flare*smoothstep(0.,15.,jet)*(1.-smoothstep(2.,16.,core));
		c += ejecta(vec2(dx,h),age,cycle);
	}

	float rock = fbm(vec2(x*.042,y*.03));
	float slope = max(0.,abs(dx)-23.);
	float crest = 52.+.58*slope/(1.+slope*.002)+(rock-.5)*min(34.,7.+slope*.26);
	if(y>crest){
		float seam = abs(fract((dx+10.*rock)/(y-29.)*2.1)-.5);
		c = vec3(.24,.105,.17)+vec3(.46,.13,.04)*(rock+.38*seam);
		float stream = abs(fract((dx+17.*rock)/(y-30.)*.87)-.5);
		c += vec3(1.,.28,.025)*(exp(-stream*32.)+.7*exp(-(y-crest)*.23))
			*(1.-smoothstep(32.,155.,abs(dx)))*(.85+.23*sin(y*.32-clock*3.)+.82*flare);
	}
	for(int i=0;i<3;i++){
		float n = float(i);
		float u = p.x+drift*(2.+n)+n*537.;
		float ridge = 138.+n*24.-(65.-n*15.)*fbm(vec2(u*.009,n))
			-28.*pow(abs(sin(u*.012)),12.)*noise_at(vec2(u*.035,n));
		if(y>ridge){
			c = mix(vec3(.68,.235,.19),vec3(.195,.087,.14),n*.5);
			c += vec3(.23,.057,.015)*(rock+exp((ridge-y)*.1));
		}
	}
	// Stretched, moving crust breaks up the river into ribbons of lava.
	if(y>166.){
		float crust = fbm(vec2((p.x+drift*5.-clock*12.)*.019,y*.31));
		float flow = crust+.19*sin(y*.45+sin(x*.018)*2.);
		c = mix(vec3(.265,.09,.12),vec3(1.,.265,.02),smoothstep(.29,.47,flow));
		c += vec3(.3,.51,.14)*smoothstep(.55,.89,flow);
	}
	ALBEDO = pow(c,vec3(2.2));
}
