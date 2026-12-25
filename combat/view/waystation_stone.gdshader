shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
uniform float clock;
varying vec3 local;

void vertex() {
	local = VERTEX;
	VERTEX.x += UV.x * (sin(clock*1.82+UV.y*.04)+.46*sin(clock*2.62+UV.y*.26));
}

float speckle(vec2 key) {
	vec3 v = fract(vec3(key.xyx)*vec3(.1031,.103,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

// Preserve the painted night palette. Magic catches the faces of the masonry,
// reeds and brass without changing the brightness of the distant shore.
void fragment() {
	vec2 p = floor(local.xy+local.z*.32);
	float grain = .08*speckle(p)+.18*speckle(floor(p*vec2(.2,.5)));
	float fade = 1.-smoothstep(215.,325.,local.z);
	EMISSION = COLOR.rgb * (.86+grain)*(.55+.45*fade);
	float haze = smoothstep(425.,690.,-local.z);
	EMISSION = mix(EMISSION,vec3(.034,.082,.15),.24*haze);
	ALBEDO = vec3(.10) + .21 * sqrt(COLOR.rgb);
	ROUGHNESS = .78;
}

void light() {
	float facing = abs(dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (.06 + .28*facing);
}
