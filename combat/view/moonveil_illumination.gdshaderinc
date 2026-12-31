// Moonveil's far ridge travels 44 design units per stage, the sky travels 9.
float moonveil_moon(float drift){
	return 941.-210.*sin(drift/210.);
}

float lantern_flame(float t){
	return 1.+.054*sin(t*8.8)+.032*sin(t*14.7)+.046*sin(t*3.1+sin(t*5.));
}
