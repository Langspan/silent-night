shader_type spatial;
// Re-dyes a camouflage garment: folds, seams and rubber stay, the pattern fades to a trace.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 dye : source_color = vec3(0.7);
uniform float pattern = 0.4;

instance uniform float support_arm = 0.0;
varying vec3 cuff;
instance uniform float rappel = 0.0;

void fragment() {
	vec3 src = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float l = dot(src, vec3(0.3, 0.59, 0.11));
	float shade = mix(1.0, clamp(l * 4.6, 0.35, 1.5), pattern);
	ALBEDO = dye * shade * mix(0.55, 1.0, orm.r);
	if (support_arm > 0.5) {
		if (rappel > .5 && cuff.y > .073) discard;
		float edge = abs(cuff.y - 0.047);
		float turn = atan(cuff.x, cuff.z) * 1.27324;
		float seam = abs(fract(turn + cuff.y * 8.0) - 0.5);
		float trim = 1.0 - smoothstep(0.001, 0.0016, abs(edge - 0.015));
		float star = pow(abs(cuff.y - 0.047) * 94.0, 0.55) + pow(seam * 5.2, 0.55);
		vec3 webbing = mix(vec3(0.008, 0.047, 0.026), vec3(0.29, 0.01, 0.012), step(0.012, edge));
		webbing = mix(webbing, vec3(0.85, 0.54, 0.16), max(trim, 1.0 - smoothstep(0.90, 1.10, star)));
		ALBEDO = mix(ALBEDO, webbing * shade, 1.0 - smoothstep(0.019, 0.020, edge));
	}
	ROUGHNESS = clamp(orm.g, 0.4, 0.98);
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	AO = orm.r;
	SPECULAR = 0.3;
}

void vertex(){
	cuff = vec3(0.);
	if (support_arm > .5) {
		vec3 delta = VERTEX - vec3(-.083,-.008,-.172);
		vec3 rest = normalize(vec3(-.305,-.213,.448));
		vec3 across = normalize(cross(rest,vec3(0,1,0)));
		cuff = vec3(dot(delta,across),dot(delta,rest),dot(delta,cross(rest,across)));
	}
}
