shader_type canvas_item;

instance uniform float extra_height = 0.;

// Work in the original painting's coordinates, independent of the window.
float patch(vec2 p, vec2 center, vec2 radius) {
	return 1.0 - smoothstep(0.6, 1.0, length((p-center)/radius));
}

vec3 night_sky(vec2 p, vec3 sky) {
	// Let the painted stars twinkle independently, away from the moon.
	vec2 moon = p-vec2(1032.,153.);
	float halo = exp(-dot(moon,moon)/24000.);
	float pulse = .5+.5*sin(TIME*.82);
	float stars = smoothstep(.44,.83,sky.b)*(1.-smoothstep(55.,100.,p.y))
		*smoothstep(130.,180.,length(moon));
	float phase = dot(floor(p/5.),vec2(1.3,2.7));
	sky += vec3(.56,.81,1.)*(stars*.36*sin(phase+TIME*1.9)+halo*(.04+.08*pulse));

	// Fold two curtains of light behind the clouds and the keep.
	if (p.y < 165. && p.x > 470.) {
		float x = floor(p.x*.5)*2.;
		float fold = sin(x*.012+TIME*.23)+.32*sin(x*.032-TIME*.38);
		float edge = 65.+fold*22.+18.*sin(x*.007-TIME*.29);
		float rays = .76+.16*sin(x*.07+fold*2.)+.08*sin(x*.21+TIME*.6);
		float mask = smoothstep(470.,665.,x)*smoothstep(.09,.23,sky.b)
			*(1.-smoothstep(.34,.56,sky.b))*smoothstep(105.,225.,length(moon));
		float rise = edge-p.y;
		float veil = smoothstep(-6.,6.,rise)*(1.-smoothstep(5.,78.,rise));
		float fringe = 1.-smoothstep(0.,24.,abs(rise+15.+fold*9.));
		sky += mask*rays*(vec3(.012,.175,.145)*veil+vec3(.073,.045,.14)*fringe);
	}

	// A short, tapering trail crosses the open sky once every 17 seconds.
	float flight = mod(TIME+13.,17.);
	if (flight < 1.35) {
		vec2 head = vec2(895.,6.)+vec2(-240.,76.)*flight;
		vec2 delta = floor(p/2.)*2.-head;
		float tail = smoothstep(-3.,1.,delta.x)*(1.-smoothstep(0.,107.,delta.x));
		float streak = 1.-smoothstep(.4,2.4,abs(delta.y+delta.x*76./240.));
		float fade = smoothstep(0.,.25,flight)*(1.-smoothstep(.85,1.35,flight));
		sky += vec3(.68,.87,1.)*fade*(tail*streak+.55*exp(-dot(delta,delta)/28.));
	}
	return sky;
}

float window_light(vec2 p, vec2 center, float phase) {
	vec2 d = (p-center)/vec2(23.,18.);
	float pulse = .55+.27*sin(TIME*1.7+phase)+.18*sin(TIME*3.4-phase);
	return exp(-dot(d,d))*pulse;
}

float chimney_smoke(vec2 p, vec2 chimney, float phase) {
	float height = chimney.y-p.y;
	float drift = height*(.32+.14*sin(TIME*.64+phase));
	float curl = sin(height*.21-TIME*1.7+phase);
	float width = 2.+height*.19;
	float plume = 1.-smoothstep(.0,width,abs(p.x-chimney.x-drift-curl*width*.47));
	return plume*smoothstep(0.,5.,height)*(1.-smoothstep(7.,48.,height))*(.75+.25*curl);
}

void fragment() {
	// Absorb extra height between the moon and the bridge on taller screens.
	vec2 uv = UV;
	uv.y += extra_height*(uv.y-smoothstep(.18,.8,uv.y));
	vec2 p = uv * vec2(1586., 992.);
	vec2 offset = vec2(0.);
	if (p.y < 230.) {
		// Slow, staggered cloud banks. Keep the lunar disc and skyline fixed.
		offset.x = 15.*sin(TIME*.16)*patch(p, vec2(759.,121.),vec2(260.,56.))
			+ 9.*sin(TIME*.22+.5)*patch(p,vec2(868.,186.),vec2(158.,31.))
			+ 11.*sin(TIME*.17+1.)*patch(p,vec2(1302.,128.),vec2(98.,42.));
	}
	float cloth = smoothstep(1462.,1568.,p.x)*smoothstep(334.,471.,p.y)
		*(1.-smoothstep(489.,523.,p.y));
	float wave = TIME*2.5 - p.x*.053 - p.y*.024;
	offset += cloth*vec2(4.*cos(wave),6.*sin(wave)+2.*sin(wave*1.7));

	vec4 base = texture(TEXTURE,uv+offset*TEXTURE_PIXEL_SIZE);
	if (p.y < 350.) {
		base.rgb = night_sky(p,base.rgb);
	}
	if (p.y > 190. && p.y < 540.) {
		// Fan the beams out from the moon and let the nearer treetops occlude them.
		float angle = (p.x-1032.)/(p.y-110.);
		float shaft = .5+.5*sin(angle*16.+sin(TIME*.42)+.5*sin(angle*35.+TIME*.28));
		float haze = patch(p,vec2(1000.,330.),vec2(340.,137.))*smoothstep(.08,.30,base.b);
		base.rgb += vec3(.042,.085,.11)*haze*shaft*shaft;
	}
	float windows = 0.;
	if (p.x > 1310. && p.y < 265.) {
		windows = window_light(p,vec2(1423.,145.),1.)+window_light(p,vec2(1382.,202.),4.);
	} else if (p.y > 300. && p.y < 480. && p.x > 800. && p.x < 1260.) {
		vec2 pixel = floor(p*.5)*2.;
		float smoke = chimney_smoke(pixel,vec2(1111.,399.),.4)
			+chimney_smoke(pixel,vec2(1185.,392.),3.2)
			+chimney_smoke(pixel,vec2(996.,345.),1.8);
		base.rgb = mix(base.rgb,vec3(.63,.78,.9),smoke*.38);
		windows = window_light(p,vec2(1149.,398.),2.)+window_light(p,vec2(1178.,420.),5.)
			+window_light(p,vec2(1119.,420.),.5)+window_light(p,vec2(1000.,352.),3.);
	}
	base.rgb += vec3(.29,.145,.035)*windows;
	if (p.y > 362. && p.y < 518. && p.x > 900. && p.x < 1210.) {
		// Only the silver reflections pick up the passing ripples.
		float row = floor(p.y/3.);
		float ripple = sin(row*4.7+TIME*2.3+p.x*.056);
		float water = smoothstep(.29,.62,base.r)*smoothstep(.1,.23,base.b-base.r);
		float glint = smoothstep(.92,1.,sin(p.x*.11+row*2.-TIME*1.6));
		base.rgb += vec3(.16,.19,.22)*water*(ripple+glint);
	}
	float flicker = .5*sin(TIME*5.)+.32*sin(TIME*8.7)+.18*sin(TIME*14.);
	vec2 d = (p-vec2(1377.,454.))/92.;
	float light = exp(-dot(d,d)*1.6);
	base.rgb += vec3(1.,.54,.13)*((.09+.19*flicker)*light+.065*flicker*patch(p,vec2(1240.,805.),vec2(310.,55.)));
	float mist = patch(p,vec2(845.,480.),vec2(260.,80.)) + patch(p,vec2(1240.,330.),vec2(170.,45.));
	base.rgb += vec3(.035,.073,.10)*mist*(.5+.5*sin(.024*p.x+.048*p.y-TIME*.39));
	COLOR = vec4(base.rgb,COLOR.a);
}
