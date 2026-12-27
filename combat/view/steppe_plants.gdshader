shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#include "steppe_weather.gdshaderinc"

uniform float clock;
varying vec3 local;
varying float world_x;
varying float gust;
const int HILL = 0;
const int GROVE = 1;
const int BARK = 2;
const int CROWN = 3;
const int BLADE = 4;
const int FLOWER = 5;
const int STONE = 6;
const int SPIKE = 7;
const int SHADOW = 8;

void vertex(){
	local = VERTEX;
	world_x = (MODEL_MATRIX*vec4(VERTEX,1.)).x;
	// Whole waves across the meadow keep the breeze continuous as it wraps.
	float x = VERTEX.x*TAU/1280.;
	float phase = 3.*x-VERTEX.z*.006-clock*2.1;
	float strength = .84+.26*sin(x-clock*.81+VERTEX.z*.003);
	gust = .16+strength*(.38+.32*sin(phase)+.14*sin(2.*phase+x+clock*.41));
	float bend = UV.y*(gust+.14*sin(11.*x-clock*3.6));
	VERTEX.x += bend;
	VERTEX.y -= bend*.24;
}

vec3 leaves(vec2 q, vec2 p){
	float tufts = fbm(p*.097);
	float grain = noise_at(p*.41);
	float breakup = .65*(tufts-.5)+.51*(grain-.5);
	float d = length(q)-breakup;
	if(d>1.){ discard; }
	float sun = dot(q,vec2(.42,.81))+.6*breakup;
	float fleck = grain+.36*(tufts-.5);
	float shade = sun*.9+.36*tufts+.55*fleck;
	vec3 c = mix(vec3(.059,.203,.166),vec3(.18,.384,.12),smoothstep(-.21,.38,shade));
	c = mix(c,vec3(.38,.61,.112),smoothstep(.41,.74,shade));
	c = mix(c,vec3(.69,.807,.142),smoothstep(.77,1.08,shade));
	c += vec3(.26,.19,.045)*smoothstep(.53,.76,fleck)*smoothstep(.63,1.14,shade);
	c += vec3(.16,.154,.086)*smoothstep(.73,.98,d)*max(0.,sun);
	return c*(.84+.29*floor(fleck*4.)*.25);
}

vec3 bark(vec2 q){
	float grain = fbm(q*vec2(5.,.052));
	float light = smoothstep(-.1,.9,q.x+grain*.52);
	float moss = smoothstep(.54,.77,grain)*smoothstep(.0,.65,q.x);
	vec3 timber = mix(vec3(.165,.155,.169),vec3(.465,.324,.191),light)*(.64+.75*grain);
	return mix(timber,vec3(.37,.45,.16),moss*.8);
}

void fragment(){
	vec2 p = floor(local.xy);
	int kind = int(round(UV.x));
	vec3 c = COLOR.rgb;
	if(kind==HILL){
		float n = fbm(p*vec2(.04,.14));
		float dotting = noise_at(p*vec2(.28,.43));
		c *= .78+.31*n+.12*dotting;
		float sun = smoothstep(.23,.74,noise_at(vec2(world_x*.006-clock*.1,p.y*.028)));
		c *= mix(vec3(.78,.87,.98),vec3(1.09,1.06,1.),sun);
		if(local.z> -640.){
			float shade = length(vec2(mod(p.x-71.+1024.,2048.)-1024.,p.y-1.)*vec2(.009,.055));
			c *= mix(vec3(.32,.47,.68),vec3(1.),smoothstep(.25,1.16,shade+.35*n));
		}
	}else if(kind==GROVE){
		float grain = noise_at(p*.36);
		if(length(UV2)>.7+.5*grain){ discard; }
		c *= .81+.23*grain+.17*UV2.y;
	}else if(kind==BARK){
		c *= bark(UV2);
	}else if(kind==CROWN){
		// Sway the canopy outline without sliding the pixel grain under it.
		vec2 tuft = UV2 + vec2(-.09,.022)*(gust-.5);
		c = c*leaves(tuft,p)*.94+vec3(.056,.084,.074);
	}else if(kind==BLADE){
		c *= .88+.29*gust;
		if(local.z> -550.){ c *= cloud_light(local.xz,clock); }
	}else if(kind==FLOWER){
		float angle = atan(UV2.y,UV2.x+.0001);
		float d = length(UV2);
		if(d>.79+.192*cos(angle*6.)){ discard; }
		c *= .95+.14*UV2.y;
		if(d<.34){ c = vec3(1.,.663,.113); }
	}else if(kind==STONE){
		float moss = fbm(p*.08);
		float cover = smoothstep(.49,.69,moss+.14-.009*local.y);
		c = mix(c,vec3(.39,.47,.17),cover*.68);
		c *= (.84+.25*noise_at(p*.46))*cloud_light(local.xz,clock);
	}else if(kind==SPIKE){
		float row = UV2.y*3.1;
		vec2 petal = vec2(UV2.x+.24*sin(row*3.14),fract(row)-.5);
		float width = .69-.26*UV2.y;
		if(length(petal)>width){ discard; }
		c *= .88+.21*UV2.y+.18*petal.y+.14*UV2.x;
		if(petal.y>.28){ c = mix(c,vec3(.91,.89,1.),.62); }
	}else if(kind==SHADOW){
		float n = noise_at(local.xz*.24);
		if(length(UV2)>.74+.32*n){ discard; }
		c *= (.8+.35*n)*cloud_light(local.xz,clock);
	}
	EMISSION = pow(max(c,vec3(0.)),vec3(2.2));
	ALBEDO = vec3(.15);
}

void light(){
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*.17;
}
