shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, sss_mode_skin;
// Skin with pores, stubble, cold flush and grime. A knitted balaclava can cover all but the eyes.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D pore_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float balaclava = 0.0;
uniform float operator_id = -1.0;
uniform float flush = 0.3;
uniform float stubble = 0.5;
uniform float grime = 0.4;
uniform vec3 knit_color : source_color = vec3(0.03, 0.032, 0.036);

varying vec3 rest;

void vertex() {
	rest = CUSTOM0.xyz;
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	vec4 mask = texture(orm_tex, UV);
	float n = texture(grain, UV * 5.0).g;
	float nose = exp(-pow(rest.x / 0.018, 2.0) - pow((rest.y - 1.625) / 0.02, 2.0));
	float cheek = exp(-pow((abs(rest.x) - 0.042) / 0.02, 2.0) - pow((rest.y - 1.62) / 0.022, 2.0));
	col = mix(col, col * vec3(1.12, 0.74, 0.70), clamp((nose + cheek) * flush * 1.3, 0.0, 0.8));
	col = mix(col, vec3(dot(col, vec3(0.33))) * 0.55, mask.b * stubble * 0.6);
	col = mix(col, vec3(0.06, 0.05, 0.04), smoothstep(0.52, 0.8, n) * grime * 0.7);
	// A short finger smear beneath each eye, broken up at the edges by the skin grain.
	float soot = abs(rest.y - 1.635 - (abs(rest.x) - 0.034) * 0.22 + (n - 0.5) * 0.009);
	float smudge = (1.0 - smoothstep(0.002, 0.009, soot)) * (1.0 - smoothstep(0.014, 0.026, abs(abs(rest.x) - 0.041)));
	col *= 1.0 - smudge * (1.0 - balaclava) * step(0.035, rest.z) * 0.78;
	if (operator_id >= 0.0) {
		float cheek_side = operator_id == 2.0 ? -rest.x : rest.x;
		float scar = abs(cheek_side - 0.045 + (rest.y - 1.627) * 0.46 + (n - 0.5)*0.002);
		float line = (1.0-smoothstep(0.0006,0.0021,scar))*(1.0-smoothstep(0.011,0.023,abs(rest.y-1.628)));
		float freckles = smoothstep(0.66,0.76,n)*cheek;
		if (operator_id == 0.0) {
			col *= 1.0 - freckles * 0.54;
			col = mix(col, vec3(0.32,0.062,0.035),line*0.86);
		} else if (operator_id == 1.0) {
			col *= vec3(0.67,0.51,0.39);
			col *= 0.54 + smoothstep(1.566,1.611,rest.y+0.013*n)*0.46;
		} else {
			col = mix(col,vec3(0.71,0.41,0.30),line*0.85);
			col *= vec3(0.88,0.83,0.8);
		}
	}
	vec3 big = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	vec3 fine = texture(pore_tex, UV * 22.0).xyz * 2.0 - 1.0;
	float rough = clamp(mask.g + 0.03 - nose * 0.12, 0.36, 0.9);
	float skin = mask.a;
	float slit = smoothstep(0.020, 0.016, abs(rest.y - 1.662)) * step(0.0, rest.z);
	float mask_on = balaclava * (1.0 - slit);
	float knit = 0.5 + 0.5 * sin(rest.y * 2600.0) * sin((rest.x + rest.z) * 2100.0);
	ALBEDO = mix(col, knit_color * (0.6 + 0.8 * knit), mask_on);
	NORMAL_MAP = normalize(vec3(big.xy * 0.95 + fine.xy * 0.2 * skin, big.z)) * 0.5 + 0.5;
	ROUGHNESS = mix(rough, 0.95, mask_on);
	SPECULAR = mix(0.36, 0.15, mask_on);
	AO = mask.r;
	AO_LIGHT_AFFECT = 0.6;
	SSS_STRENGTH = 0.25 * skin * (1.0 - mask_on);
}
