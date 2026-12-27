#include "forest_noise.gdshaderinc"

// Cast the same moving cloud shadow on the grass and the soil. The crossfade
// closes the 1280-unit travel loop even as the clouds move across the path.
vec3 cloud_light(vec2 ground, float seconds){
	float x = mod(ground.x-seconds*22.,1280.);
	vec2 p = vec2(x*.0034,ground.y*.002+seconds*.011);
	float shade = mix(noise_at(p),noise_at(p-vec2(4.352,0.)),smoothstep(946.,1280.,x));
	return mix(vec3(.75,.85,.95),vec3(1.045,1.04,1.),smoothstep(.26,.68,shade));
}
