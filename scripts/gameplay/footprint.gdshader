shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
void fragment() {
	vec2 p = UV - vec2(.5);
	float foot = length(vec2(abs(p.x)-.127, p.y)*vec2(1.38,1.));
	ALBEDO=vec3(.004,.007,.015);
	ALPHA=.44*(1.-smoothstep(.0,.49,length(p)))+.43*(1.-smoothstep(.055,.22,foot));
}
