shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "forest_noise.gdshaderinc"
#include "moonveil_illumination.gdshaderinc"

uniform int row;
uniform float clock;
varying vec3 pos;
varying vec3 face;
varying float kind;

void vertex(){
	pos = VERTEX;
	face = NORMAL;
	kind = UV2.x;
	float wind = sin(clock*1.42+VERTEX.x*.021)+.45*sin(clock*2.6+VERTEX.y*.09);
	float weight = row < 2 ? smoothstep(90.,240.,VERTEX.y) : UV2.y;
	VERTEX.x += weight*wind*1.4;
}

void fragment(){
	if(row < 2){
		vec2 p = UV*vec2(1280.,560.);
		float haze = smoothstep(102.,201.,p.y+21.*noise_at(p*.033+vec2(clock*.22,0.)));
		vec3 pine = row == 0 ? vec3(.019,.073,.173) : vec3(.003,.023,.062);
		float needle = noise_at(floor(p)*vec2(.33,.68));
		if(COLOR.r < .56+.19*needle){ discard; }
		pine *= COLOR.r*(.67+.65*needle);
		vec3 mist = vec3(.048,.19,.34)*(.56+.62*noise_at(p*.019+clock*.033));
		ALBEDO = mix(pine,mist,haze*.88);
	}else{
		vec3 n = normalize(face);
		vec2 p = floor(vec2(pos.x+pos.z*.22,pos.y-pos.z*.31));
		float grain = noise_at(p*.34);
		float sun = max(0.,dot(n,normalize(vec3(.72,.87,-.35))));
		float edge = pow(1.-abs(dot(n,vec3(0.,.3,.954))),3.);
		vec3 c = COLOR.rgb*(.56+sun*.86+grain*.26);
		c += vec3(.09,.21,.32)*edge*(.24+sun);
		if(kind < .5){
			float bark = fbm(UV*vec2(.29,.048)+noise_at(UV*.061)*1.6);
			c *= .38+bark;
			c += vec3(.09,.18,.27)*smoothstep(.4,.8,sun)*bark;
			float moss = fbm(p*.056)*.49+grain*.19+bark*.32+n.y*.25;
			c = mix(c,vec3(.095,.23,.14)*(.65+grain),smoothstep(.58,.79,moss));
			c += vec3(.12,.23,.26)*smoothstep(.59,.83,bark)*edge;
		}else if(kind < 1.5){
			// Break the outline into overlapping sprays, with light on the upper leaves.
			vec2 q = vec2(pos.x,pos.y)+floor(pos.z)*.67;
			float clusters = noise_at(q*.115);
			float leaf = noise_at(q*vec2(.3,.49)+clusters*2.);
			float r = length(UV);
			if(r > .45+.44*clusters+.23*leaf){ discard; }
			float lit = smoothstep(.22,.88,leaf+.23*UV.y+.13*clusters);
			c = COLOR.rgb*(.31+.42*clusters+.57*lit);
			c += vec3(.14,.26,.34)*lit*lit*(.35+.65*r);
		}else if(kind < 2.5){
			c += vec3(.15,.22,.23)*smoothstep(.69,.93,grain);
		}
		if(kind > 2.5 && kind < 3.5){ c *= .65; }
		if(kind > 5.5 && kind < 6.5){
			c = COLOR.rgb*(.54+.35*grain)+vec3(.02,.05,.095);
		}
		if((kind > .5 && kind < 1.5) || (kind > 5.5 && kind < 6.5)){
			c *= .66+.5*smoothstep(.22,.78,noise_at(pos.xy*.043));
			c += vec3(.12,.22,.21)*smoothstep(.76,.98,grain);
		}
		if(row == 3){
			vec3 to_lamp = vec3(158.,104.,-489.)-pos;
			float intensity = lantern_flame(clock);
			c += vec3(1.04,.52,.092)*intensity*exp(-length(to_lamp)*.0097)*(.49+max(0.,dot(n,normalize(to_lamp))));
			c *= .55+.45*smoothstep(0.,34.,pos.y);
			if(kind > 4.5 && kind < 5.5){ c = vec3(1.6,1.1,.54)*intensity; }
			if(kind > 7.5){
				c = COLOR.rgb*(.39+.56*sun+.21*grain)+vec3(.13,.16,.19)*smoothstep(.65,.95,sun);
			}else if(kind > 6.5){
				c = COLOR.rgb*(.58+.25*pos.y+.12*grain);
			}
		}
		if(row == 2){
			float fog = (1.-smoothstep(0.,100.,pos.y))*(.33+.23*sin(pos.x*.017+clock*.34));
			float distance_fog = smoothstep(700.,970.,-pos.z);
			c = mix(c,vec3(.11,.29,.42),fog);
			c = mix(c,vec3(.069,.18,.31),.8*distance_fog);
			c += vec3(.045,.11,.17)*distance_fog*(1.-smoothstep(-64.,44.,pos.y));
		}
		ALBEDO = pow(max(c,vec3(0.)),vec3(2.2));
	}
}
