float flame(float t){
	return 1.+.052*sin(t*6.)+.033*sin(t*13.1)+.041*sin(3.4*t+sin(t*5.));
}

float wrapped_x(float x){
	return mod(x+640.,1280.)-640.;
}
