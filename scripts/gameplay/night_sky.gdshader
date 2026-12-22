shader_type sky;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

uniform vec3 moon = vec3(0.);
void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(vec3(0.013, 0.020, 0.036), vec3(0.002, 0.004, 0.011), pow(up, 0.45));
	vec3 g = EYEDIR * 190.0;
	float star = hash(floor(g));
	float d = length(fract(g) - 0.5);
	float glint = smoothstep(0.9975, 1.0, star) * smoothstep(0.42, 0.05, d) * smoothstep(0.04, 0.3, up);
	col += vec3(0.75, 0.85, 1.0) * glint * 0.5;
	if (moon.y > 0.) {
		float r=length(EYEDIR-moon)/.095;
		vec3 q=EYEDIR*73.;
		float dust=sin(q.y+2.*sin(q.x))*sin(q.x+sin(4.*q.y));
		float rock=.76+.17*dust+.088*hash(floor(q*11.));
		rock*=mix(1.,.57,smoothstep(.12,.92,sin(q.y+.8*sin(q.z*3.))*cos(q.x*.74+dust*.42)));
		rock*=1.-.36*smoothstep(.65,1.,r);
		float orb=1.-smoothstep(.987,1.,r);
		col+=vec3(.62,.78,1.)*(.068*exp(-.88*r)+.135*exp(-3.*abs(1.-r))+orb*rock*.55);
	} else if (LIGHT0_ENABLED) {
		float m = dot(EYEDIR, LIGHT0_DIRECTION);
		col += vec3(0.7, 0.8, 1.0) * (smoothstep(0.99985, 0.9999, m) * 1.8 + pow(max(m, 0.0), 700.0) * 0.10 + pow(max(m, 0.0), 40.0) * 0.012);
	}
	COLOR = col;
}
