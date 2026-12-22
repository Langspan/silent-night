shader_type canvas_item;
// Everything between the eye and the world: night vision tube, flash blindness, wounds, grain.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float goggles = 0.0;
uniform float flash = 0.0;
uniform float hurt = 0.0;
uniform float fade = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = (uv - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec3 col = texture(screen, uv).rgb;
	float n = hash(floor(FRAGCOORD.xy / 1.5) + fract(TIME) * 91.7) - 0.5;
	if (goggles > 0.01) {
		vec2 px = SCREEN_PIXEL_SIZE * 1.4;
		vec3 soft = col * 0.5;
		soft += texture(screen, uv + vec2(px.x, 0.0)).rgb * 0.125;
		soft += texture(screen, uv - vec2(px.x, 0.0)).rgb * 0.125;
		soft += texture(screen, uv + vec2(0.0, px.y)).rgb * 0.125;
		soft += texture(screen, uv - vec2(0.0, px.y)).rgb * 0.125;
		float l = dot(soft, vec3(0.36, 0.46, 0.18));
		l = pow(l, 0.82) + n * 0.045;
		vec3 tube = mix(vec3(0.0, 0.035, 0.012), vec3(0.62, 1.0, 0.66), clamp(l, 0.0, 1.0));
		float r = length(vec2(max(abs(c.x) - 0.22, 0.0), c.y));
		tube *= 1.0 - smoothstep(0.44, 0.56, r) * 0.97;
		col = mix(col, tube, goggles);
	}
	col *= 1.0 - dot(c, c) * 0.16;
	float ring = smoothstep(0.25, 0.95, length(c));
	col = mix(col, vec3(0.16, 0.0, 0.0), ring * hurt * 0.85);
	col = mix(col, vec3(0.95, 0.97, 1.0), clamp(flash, 0.0, 1.0));
	COLOR = vec4(mix(col, vec3(0.0), fade), 1.0);
}
