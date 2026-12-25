shader_type spatial;
render_mode unshaded, fog_disabled;

uniform float clock;
uniform float field_height = 500.;
uniform float drift;
uniform float field_width = 1280.;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float cloud(vec2 p) {
	vec2 a = floor(p);
	vec2 b = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),
		mix(hash(a+vec2(0,1)),hash(a+vec2(1,1)),b.x),b.y);
}

float wisps(vec2 p) {
	return cloud(p)*.56 + cloud(p*2.14)*.27 + cloud(p*5.17)*.12 + cloud(p*12.)*.05;
}

float ridge(float x) {
	float i = floor(x);
	return mix(hash(vec2(i,4.)),hash(vec2(i+1.,4.)),fract(x));
}

vec3 moonlight(vec3 sky, vec2 p) {
	vec2 q = p-vec2(643.,48.);
	float d = length(q);
	sky += vec3(.11,.26,.32)*exp(-d*.012) + vec3(.31,.38,.36)*exp(-abs(d-23.)*.14);
	// High cloud veils cross the lunar surface separately from the slow cloud bank.
	float craters = wisps(q*.111+14.);
	float maria = smoothstep(.42,.66,craters+q.x*.0023);
	vec3 disk = mix(vec3(1.,1.,.91),vec3(.67,.89,.92),maria*.77);
	disk += vec3(.21,.14,.07)*smoothstep(19.,24.,d);
	sky = mix(sky,disk,1.-smoothstep(22.,23.,d));
	return sky;
}

vec3 peaks(vec2 p, vec3 sky) {
	for (int i=0; i<3; i++) {
		float layer = float(i);
		float x = p.x+237.1*layer+drift*(.37+.22*layer);
		float h = 133.+28.*layer - min(abs(p.x-640.)*.12,44.) + 52.*exp(-abs(p.x-640.)*.013);
		float top = h-69.*ridge(x*.008)-22.*ridge(x*.031)-7.*ridge(x*.132)-3.*ridge(x*.28);
		if (p.y > top) {
			float depth = p.y-top;
			// Broken rock faces catch moonlight along the inward-facing ridges.
			float side = sign(p.x-640.);
			float stone = x+depth*side*.42+5.*ridge(depth*.067+x*.11);
			float slope = .56*ridge(stone*.039)+.31*ridge(stone*.076)+.13*ridge(stone*.31);
			float rim = smoothstep(.42,.58,slope)*exp(-depth*.06);
			vec3 rock = mix(vec3(.18,.29,.45),vec3(.048,.11,.22),layer*.41);
			rock += vec3(.19,.26,.3)*rim;
			rock += vec3(.048,.071,.08)*slope;
			rock += vec3(.21,.26,.31)*smoothstep(61.,169.,p.y)*(1.1-layer*.17);
			sky = rock + vec3(.065,.11,.13)*exp(-abs(p.x-643.)*.007);
		}
	}
	return sky;
}

void fragment() {
	vec2 p = floor(vec2((UV.x-.5)*field_width+640.,(UV.y-.5)*field_height+250.));
	vec3 c = mix(vec3(.04,.067,.19),vec3(.16,.37,.56),smoothstep(-6.,99.,p.y));
	c += vec3(.39,.37,.31)*smoothstep(61.,157.,p.y);
	vec2 sky = p*vec2(.005,.023) + vec2(clock*.012,0.);
	float veil = wisps(sky);
	c += vec3(.08,.21,.28)*veil*veil;
	float wave = p.y+21.*sin(p.x*.012+clock*.08)+12.*sin(p.x*.019-clock*.11);
	float curtain = exp(-abs(wave-35.)*.038)*(.30+veil)*smoothstep(60.,295.,abs(p.x-630.));
	c += vec3(.018,.27,.19)*curtain*(.45+.55*ridge(p.x*.056+clock*.125));
	vec2 star = floor(p);
	float sparkle = .56+.4*sin(hash(star.yx)*119.+clock*1.44);
	c += step(.9982,hash(star))*sparkle*(1.-smoothstep(34.,125.,p.y));
	vec2 cell = floor(p/62.);
	vec2 center = 10.+42.*vec2(hash(cell+12.3),hash(cell.yx-7.45));
	vec2 offset = abs(mod(p,62.)-center);
	float ray = exp(-.36*length(offset))*.35+exp(-max(offset.x,offset.y)*.43-min(offset.x,offset.y)*2.);
	c += vec3(.65,.85,1.)*ray*(.72+.27*sin(clock*2.1+center.x));
	c = moonlight(c,p);
	float low = wisps(vec2((p.x+clock*6.)*.009,p.y*.078+veil*1.5));
	float edge = smoothstep(.56,.65,low);
	c = mix(c,vec3(.52,.78,.84),edge*.29);
	c = mix(c,vec3(.21,.42,.59),smoothstep(.635,.81,low)*.51);
	c = peaks(p,c);
	c += vec3(.17,.27,.27)*exp(-abs(p.x-643.)*.006)*smoothstep(73.,147.,p.y);
	ALBEDO = pow(max(c,vec3(0.)), vec3(2.2));
}
