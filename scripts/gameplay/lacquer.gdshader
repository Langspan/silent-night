shader_type spatial;
render_mode cull_disabled;
uniform bool glass=false;
varying vec3 local;
void vertex(){
	local = VERTEX;
}
void fragment(){
	vec3 p = local * 1000.;
	float grain = sin(p.x*.76 + 1.6*sin(p.y*.08) + p.z*.5);
	float marks = sin(dot(floor(p*1.5),vec3(81.1,7.3,9.7)));
	float fleck = smoothstep(.92,1.,marks)*smoothstep(.93,1.,grain);
	float gold=step(.32,COLOR.r)*step(.18,COLOR.g)*(1.-step(.16,COLOR.b));
	vec3 paint = mix(COLOR.rgb,vec3(.33,.134,.068),fleck*.8);
	ALBEDO = paint*(.94+.048*grain+.052*marks);
	ROUGHNESS = .58-.29*gold+.055*grain;
	if (glass) {
		ROUGHNESS=.19+.026*grain;
		CLEARCOAT=.76;
		CLEARCOAT_ROUGHNESS=.14;
		float fresnel=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
		ALBEDO+=vec3(.086,.059,.045)*fresnel;
	}
	METALLIC = .56*gold;
	EMISSION = paint*vec3(.044,.033,.028);
	RIM=.13+.18*gold;
	RIM_TINT=.37;
}
