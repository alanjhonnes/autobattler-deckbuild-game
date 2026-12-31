shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "forest_noise.gdshaderinc"
#include "frostveil_weather.gdshaderinc"

uniform float clock;
uniform float stage;
varying vec3 local;
varying vec3 world;
varying float kind;
varying vec2 frame;

void vertex(){
	kind = UV2.x;
	local = VERTEX;
	if(kind == 7.){
		float tail = smoothstep(1208.,1264.,VERTEX.x);
		VERTEX.y += tail*(6.*sin(VERTEX.x*.108-clock*4.2)+3.*sin(clock*3.));
		VERTEX.z += tail*4.*cos(VERTEX.x*.084-clock*4.2);
	}else if(kind == 8.){
		VERTEX.x += max(0.,VERTEX.y)*.14*sin(clock*2.6+VERTEX.x*.09);
	}
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	frame = (MODELVIEW_MATRIX*vec4(VERTEX,1.)).xy*vec2(1.,-1.)+vec2(640.,280.);
}

void fragment(){
	vec3 n = normalize(cross(dFdy(world),dFdx(world)));
	if(dot(n,vec3(0.,.3,.954))<0.){ n = -n; }
	vec2 p = vec2(local.x+.36*local.z,local.y-.29*local.z);
	float grain = noise_at(floor(p)*.47);
	float face = max(0.,dot(n,normalize(vec3(-.68,.8,.27))));
	vec3 c = COLOR.rgb*(.57+.59*face+.25*(grain-.5));
	if(kind == 0. || kind == 9.){
		vec2 q = vec2(p.x+.38*p.y,p.y-.31*p.x);
		float fissure = fbm(q*vec2(.097,.018)+noise_at(q*.033)*1.16);
		float strata = noise_at(q*vec2(.042,.29));
		float joint = noise_at(q*vec2(.03,.014)+fissure*.54);
		float seam = smoothstep(.006,.065,abs(joint-.43));
		float shelf = smoothstep(.45,.59,fissure*.57+joint*.43);
		c *= (.21+.79*fissure+.23*strata+.32*shelf)*(.55+.45*seam);
		c += vec3(.13,.156,.193)*smoothstep(.68,.89,strata)*smoothstep(.4,.7,fissure);
		if(kind == 0. && local.z < -490.){
			// Recessed seams cut across the long vertical fractures.
			float fault = noise_at(q*vec2(.018,.074)+vec2(.4*fissure,.16*joint));
			float split = abs(fault-.48);
			float crack = 1.-smoothstep(.008,.053,split);
			c *= 1.-.55*crack*smoothstep(.18,.55,joint);
			c *= .36+.64*smoothstep(0.,25.,UV2.y);
			c += vec3(.13,.165,.19)*smoothstep(.60,.87,fissure)*smoothstep(.45,.69,joint);
		}
		float snow = smoothstep(.51,.86,n.y+.61*(fissure-.52)+.32*(strata-.5));
		if(kind == 0. && local.z < -490.){
			float pockets = smoothstep(.38,.7,n.y+.55*(strata-.5)+.33*(grain-.5));
			snow = max(snow,pockets*smoothstep(.27,.54,joint)*.86);
		}
		if(kind == 9.){
			// Steep gullies run downhill away from the exposed summit.
			float spine = world.z < -1375. ? 1010. : 1170.;
			float offset = local.x-spine+.26*frame.y;
			float valley = abs(offset+7.*noise_at(floor(vec2(frame.y,local.x))*.03));
			vec2 slope = vec2(valley-frame.y*.55,frame.y);
			float rib = fbm(slope*vec2(.058,.014)+noise_at(slope*.042)*.72);
			float ice = fbm(slope*vec2(.247,.096)+rib*2.3);
			float cap = 1.-smoothstep(55.,163.,frame.y);
			face = .32+.56*smoothstep(.27,.73,rib);
			c = vec3(.095,.134,.186)+.19*ice;
			snow = smoothstep(.483,.66,.48*rib+.48*ice+.094*cap+.11*(grain-.5)-.06*smoothstep(140.,230.,frame.y));
		}
		c = mix(c,vec3(.72,.8,.91)*(.54+.5*face+.18*(grain-.5)),snow);
		c += vec3(.24,.29,.36)*smoothstep(.74,.87,fissure)*face;
	}else if(kind == 1.){
		float soft = smoothstep(.1,.83,n.y);
		c = COLOR.rgb*(.49+.19*face+.17*soft+.17*noise_at(p*.13)+.11*(grain-.5));
		if(world.z < -490.){
			float windpack = fbm(p*vec2(.135,.061));
			c = mix(vec3(.185,.232,.31),vec3(.71,.778,.877),smoothstep(-.28,1.,n.y));
			c *= .64+.21*windpack+.17*face+.1*grain;
			c += vec3(.105,.137,.16)*smoothstep(.66,.81,windpack)*soft;
		}
	}else if(kind == 2.){
		c *= .65+.42*face;
		c += .39*pow(abs(n.x),6.);
	}else if(kind == 3.){
		c *= .58+.75*noise_at(p*vec2(.53,.116));
	}else if(kind == 4. && grain < .23){
		discard;
	}
	float mist = smoothstep(88.,248.,frame.y+17.*sin(world.x*.017+clock*.37));
	float fog = smoothstep(770.,1580.,-world.z);
	float wisp = noise_at(vec2((world.x+stage*80.-clock*9.)*.012,frame.y*.069));
	c = mix(c,vec3(.34,.425,.535),fog*(.19+.33*mist)+.12*mist*wisp);
	vec2 delta = vec2(wrapped_x(world.x+stage*1280.-166.),frame.y-119.);
	vec2 second = vec2(wrapped_x(world.x+stage*1280.-1115.),frame.y-231.);
	float warm = exp(-length(delta)*.014)*flame(clock)+exp(-length(second)*.029)*flame(clock+2.);
	c += vec3(.52,.268,.075)*warm*(.58+.32*grain)*(1.-fog);
	if(kind==5.){ c *= .43; }
	if(kind == 6.){ c = vec3(1.48,1.,.54)*flame(clock+step(600.,local.x)*2.); }
	ALBEDO = pow(max(c,vec3(0.)),vec3(2.2));
}
