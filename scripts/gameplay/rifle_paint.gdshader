shader_type spatial;
// Hand-sprayed candy-cane enamel over a real rifle texture. Worn edges show the steel below.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 zone = vec2(-1.0, 1.0);
uniform float pitch = 0.13;
uniform float axis_y = 0.055;
uniform vec3 white_paint : source_color = vec3(0.79, 0.77, 0.72);
uniform vec3 red_paint : source_color = vec3(0.47, 0.018, 0.022);

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 steel = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float n1 = texture(grain, local.zy * 7.0 + local.x * 3.0).g;
	float n2 = texture(grain, local.zx * 19.0 + local.y * 11.0).g;
	float turn = atan(local.y - axis_y, local.x) / 6.2831853;
	float phase = fract(local.z / pitch + turn);
	float aa = fwidth(local.z / pitch) + 0.012;
	float broad = smoothstep(0.0, aa, phase) - smoothstep(0.42, 0.42 + aa, phase);
	float thin = smoothstep(0.66, 0.66 + aa, phase) - smoothstep(0.73, 0.73 + aa, phase);
	vec3 paint = mix(white_paint, red_paint, clamp(broad + thin, 0.0, 1.0));
	float cover = smoothstep(zone.x, zone.x + 0.004, local.z) * (1.0 - smoothstep(zone.y - 0.004, zone.y, local.z));
	// The pistol grip, trigger and sights stay bare.
	cover *= max(smoothstep(0.006, 0.012, local.y), step(local.z, -0.02));
	float bright = max(steel.r, max(steel.g, steel.b));
	float worn = 0.8 * smoothstep(0.16, 0.42, bright) + 0.8 * smoothstep(0.05, 0.16, steel.r - steel.b);
	worn = max(worn, smoothstep(0.78, 0.84, n1 * 0.55 + n2 * 0.5));
	float keep = cover * (1.0 - clamp(worn, 0.0, 1.0) * 0.85);
	paint *= (0.74 + 0.34 * n1) * mix(0.45, 1.0, orm.r);
	ALBEDO = mix(steel, paint, keep);
	METALLIC = mix(orm.b * 0.85, 0.0, keep);
	vec3 bump = texture(normal_tex, UV).xyz;
	// Detail too fine for the screen becomes roughness, so lantern light does not break into sparks.
	vec3 across = dFdx(bump);
	vec3 down = dFdy(bump);
	float busy = min(0.35, 6.0 * (dot(across, across) + dot(down, down)));
	float rough = mix(clamp(orm.g, 0.40, 1.0), 0.46 + 0.2 * n2, keep);
	ROUGHNESS = sqrt(clamp(rough * rough + busy, 0.0, 1.0));
	NORMAL_MAP = bump;
	AO = orm.r;
	SPECULAR = 0.5;
}
