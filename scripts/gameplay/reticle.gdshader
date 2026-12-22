shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Holographic sight: a thin ring with four ticks and a centre dot.

uniform float power = 1.6;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float w = fwidth(r) * 0.9 + 0.012;
	float ring = 1.0 - smoothstep(0.02, 0.02 + w, abs(r - 0.72));
	float dot_mark = 1.0 - smoothstep(0.045, 0.045 + w, r);
	float tick = step(0.72, r) * step(r, 0.96) * (1.0 - smoothstep(0.02, 0.02 + w, min(abs(p.x), abs(p.y))));
	float a = clamp(ring + dot_mark + tick, 0.0, 1.0);
	float rim = 1.0 - smoothstep(0.045 + w, 0.045 + 2.0*w, abs(r - 0.72));
	ALBEDO = vec3(1.0, 0.09, 0.05) * a * power;
	ALPHA = max(a, rim * 0.65);
}
