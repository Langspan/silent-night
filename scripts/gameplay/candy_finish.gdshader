shader_type spatial;
// Baked-on enamel over steel: candy-cane spiral, bright worn edges, handling grime.

uniform vec3 base_color : source_color = vec3(0.80, 0.78, 0.74);
uniform vec3 stripe_color : source_color = vec3(0.46, 0.015, 0.02);
uniform vec3 metal_color : source_color = vec3(0.20, 0.20, 0.21);
uniform float stripe_amount = 1.0;
uniform float pitch = 0.105;
uniform float axis_y = 0.055;
uniform float wear = 0.62;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 local;
varying float edge;

void vertex() {
	local = VERTEX;
	edge = COLOR.r;
}

void fragment() {
	float n1 = texture(grain, local.zy * 7.0 + local.x * 3.0).g;
	float n2 = texture(grain, local.zx * 23.0 + local.y * 11.0).g;
	float n3 = texture(grain, local.zy * 1.7).g;
	float turn = atan(local.y - axis_y, local.x) / 6.2831853;
	float phase = fract(local.z / pitch + turn);
	float aa = fwidth(local.z / pitch) + 0.004;
	float broad = smoothstep(0.0, aa, phase) - smoothstep(0.42, 0.42 + aa, phase);
	float thin = smoothstep(0.66, 0.66 + aa, phase) - smoothstep(0.73, 0.73 + aa, phase);
	float red = clamp(broad + thin, 0.0, 1.0) * stripe_amount;
	vec3 paint = mix(base_color, stripe_color, red);
	paint *= 0.80 + 0.32 * n3;
	float chip = smoothstep(1.02 - wear * 0.55, 1.10 - wear * 0.55, edge * 0.72 + n1 * 0.55);
	chip = max(chip, smoothstep(0.80, 0.84, n2 * 0.6 + n1 * 0.52) * 0.8);
	float grime = smoothstep(0.45, 0.8, n1 * 0.5 + n3 * 0.5) * 0.35;
	ALBEDO = mix(mix(paint, vec3(0.035, 0.03, 0.028), grime), metal_color, chip);
	METALLIC = chip * 0.9;
	ROUGHNESS = mix(0.40 + 0.22 * n2 + grime * 0.4, 0.30 + 0.15 * n2, chip);
	SPECULAR = 0.5;
	CLEARCOAT = 0.25 * (1.0 - chip);
	CLEARCOAT_ROUGHNESS = 0.35;
}
