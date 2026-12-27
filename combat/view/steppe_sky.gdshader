shader_type spatial;
render_mode unshaded, fog_disabled;
#include "forest_noise.gdshaderinc"

uniform float field_width;
uniform float field_height;
uniform float drift;
uniform float clock;

// The lower lobes are wider and flatter than the sunlit tops.
float cloud_bank(vec2 p){
	float n = noise_at(vec2(p.x*.006,2.7));
	float towers = smoothstep(.32,.91,n);
	float ceiling = 104.-57.*towers-24.*noise_at(vec2(p.x*.019,6.));
	float d = p.y-ceiling;
	vec2 q = vec2(mod(p.x-815.+708.,1416.)-708.,p.y);
	d = max(d,61.-length((q-vec2(0.,74.))*vec2(.79,1.)));
	d = max(d,42.-length((q-vec2(-71.,85.))*vec2(.8,1.)));
	d = max(d,36.-length((q-vec2(85.,88.))*vec2(.69,1.)));
	float billow = 44.*(fbm(p*.036)-.5)+14.*(fbm(p*.12)-.5);
	return min(d+billow,101.-p.y+5.*towers+.26*billow);
}

// A small flock alternates wingbeats and gliding, behind the nearer hills.
float swallows(vec2 p){
	vec2 q = p-vec2(mod(1340.+clock*15.-drift,2048.)-310.,43.+9.*sin(clock*.35));
	float coverage = 0.;
	if(abs(q.x)<72. && abs(q.y)<39.){
		for(int i=0;i<5;i++){
			float n = float(i);
			vec2 b = q-vec2((n-2.)*26.,18.*sin(n*1.72)+4.*sin(clock*.79+n));
			float wing = abs(b.x)/(4.+mod(n,3.));
			float beat = sin(clock*6.+n*3.)*smoothstep(.1,.66,sin(clock*1.3+n));
			float line = b.y+sin(wing*2.23)*2.5-wing*beat*2.4;
			coverage = max(coverage,(1.-smoothstep(.35,1.4,abs(line)))*(1.-smoothstep(.82,1.12,wing)));
		}
	}
	return coverage;
}

vec3 sky_at(vec2 p){
	vec3 sky = mix(vec3(.08,.471,.935),vec3(.71,.919,1.),smoothstep(-26.,146.,p.y));
	float glare = exp(-length((p-vec2(1060.,-86.))*vec2(.0021,.004)));
	sky += vec3(.27,.18,.04)*glare;
	vec2 q = vec2(p.x+drift-6.*clock,p.y);
	float haze = fbm(q*vec2(.008,.085));
	sky = mix(sky,vec3(.91,.98,1.),smoothstep(.59,.84,haze)*.67);
	float d = cloud_bank(q);
	if(d > -2.){
		float fleck = fbm((q+vec2(clock,0.))*.045);
		float layer = q.y-40.*fleck;
		float bright = .89-smoothstep(15.,96.,layer)*.87;
		bright += .34*(1.-smoothstep(0.,12.,d));
		bright += .39*smoothstep(.49,.74,fleck);
		vec3 cloud = mix(vec3(.60,.77,.985),vec3(1.,1.,1.),min(1.,floor(bright*6.)/6.));
		sky = mix(sky,cloud,smoothstep(-2.,.7,d));
	}
	return sky;
}

float ridge(float x, float layer){
	float n = noise_at(vec2(x*.005,layer*7.));
	float peak = max(0.,1.-abs(mod(x-508.+740.,1480.)-740.)/154.);
	return 146.+layer*13.-32.*n-peak*(54.-layer*13.)-16.*noise_at(vec2(x*.027,layer))
		-4.*noise_at(vec2(x*.117,layer));
}

void fragment(){
	vec2 p = floor((UV-.5)*vec2(field_width,field_height)+vec2(640.,280.));
	vec3 c = sky_at(p);
	c = mix(c,vec3(.056,.17,.275),swallows(p)*.83);
	if(p.y>30.){
		for(int i=0;i<3;i++){
			float layer = float(i);
			float x = p.x+drift*(1.4+layer)+layer*277.;
			float top = ridge(x,layer);
			float depth = p.y-top;
			if(depth>=0.){
				vec2 crag = vec2(x+depth*.36,p.y+layer*67.);
				float folds = fbm(crag*vec2(.043,.033));
				float face = floor(4.*folds)*.25;
				vec3 blue = mix(vec3(.39,.644,.91),vec3(.22,.459,.686),layer*.46);
				c = mix(blue+vec3(.11,.087,.074)*face,vec3(.73,.85,.94),.64*smoothstep(1.,61.,depth));
			}
		}
	}
	if(p.y>115.){
		// Overlapping ridges of pasture. Thin hedgerows break up the distant fields.
		for(int i=0;i<4;i++){
			float n = float(i);
			float x = p.x+drift*(4.+n*.65)+n*281.;
			float height = 149.+n*16.+11.*sin(x*.012)+6.*sin(x*.021)+6.*noise_at(vec2(.037*x,n));
			float y = p.y-height;
			if(y>0.){
				float turf = fbm(vec2(x*.009,y*.094));
				float band = noise_at(vec2(x*.006+n,y*.027));
				float lit = smoothstep(.21,.7,turf*.6+band*.4-.008*y);
				vec3 slope = mix(vec3(.165,.42,.34),vec3(.745,.85,.29),lit);
				slope *= 1.-.19*smoothstep(.57,.78,noise_at(vec2(x*.19,y*.27)));
				c = mix(slope,vec3(.43,.7,.92),.63-.15*n);
			}
		}
	}
	ALBEDO = pow(c,vec3(2.2));
}
