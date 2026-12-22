shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Issued uniform and kit. Zone mask: r helmet, g carrier and pouches, b boots, a upper body.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D weave_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D zone_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 cloth_color : source_color = vec3(0.6);
uniform vec3 trouser_color : source_color = vec3(0.6);
uniform vec3 kit_color : source_color = vec3(0.1, 0.16, 0.1);
uniform vec3 helmet_color : source_color = vec3(0.75);
uniform vec3 boot_color : source_color = vec3(0.05);
uniform vec3 stripe_color : source_color = vec3(0.45, 0.015, 0.02);
uniform float hit_side = 0.0;
uniform float stripes = 0.0;
uniform float hide_helmet = 0.0;
uniform float hide_kit = 0.0;

varying vec3 rest;
varying float v_cloth;
varying float v_height;
varying float glove;

void vertex() {
	rest = CUSTOM0.xyz;
	glove = CUSTOM0.w;
	v_height = COLOR.g;
	v_cloth = COLOR.b;
}

float band(float x, float width) {
	float aa = fwidth(x) + 0.002;
	float f = fract(x);
	return smoothstep(0.0, aa, f) - smoothstep(width, width + aa, f);
}

uniform sampler2D unit_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float operator_id = 0.0;

vec3 insignia(vec3 base, vec2 uv, bool tape) {
	if (max(abs(uv.x - 0.5), abs(uv.y - 0.5)) >= 0.5) {
		return base;
	}
	uv.y = tape ? 0.5 + 0.125 * (operator_id + uv.y) : 0.5 * uv.y;
	vec4 thread = texture(unit_tex, uv);
	return mix(base, thread.rgb * 0.78, thread.a);
}

void fragment() {
	vec4 zone = texture(zone_tex, UV);
	if ((hide_helmet > 0.5 && zone.r > 0.5) || (hide_kit > 0.5 && zone.g > 0.5)) {
		discard;
	}
	vec3 orm = texture(orm_tex, UV).rgb;
	float luma = dot(texture(albedo_tex, UV).rgb, vec3(0.299, 0.587, 0.114));
	float n = texture(grain, UV * 9.0).g;
	float upper = smoothstep(0.5, 0.75, zone.a);
	float form = mix(0.72, 1.16, clamp(orm.r * 0.7 + luma * 0.55, 0.0, 1.0)) * (0.86 + 0.26 * n);
	vec3 col = mix(trouser_color, cloth_color, upper);
	float knee = smoothstep(0.045, 0.03, abs(rest.y - 0.50)) * step(rest.z, 0.02) * (1.0 - upper);
	col = mix(col, stripe_color, stripes * knee * band((rest.y + rest.x) * 22.0, 0.5));
	col = mix(col, kit_color, zone.g);
	// Project sewn insignia in the standing pose so they follow the skinned fabric.
	if (stripes > 0.5) {
		vec2 offset = vec2(abs(rest.x) - 0.188, rest.y - 1.408);
		float along = dot(offset, vec2(0.64, -0.768));
		float outside = dot(offset, vec2(0.768, 0.64));
		if (outside > 0.018 && abs(rest.x) > 0.195) {
			float edge = abs(along - 0.145);
			vec3 webbing = vec3(0.008, 0.048, 0.028);
			webbing = mix(webbing, stripe_color, step(0.063, edge));
			webbing = mix(webbing, vec3(0.84, 0.53, 0.16), step(0.077, edge));
			col = mix(col, webbing, 1.0 - smoothstep(0.08, 0.084, edge));
			vec2 badge = vec2(-sign(rest.x) * (rest.z + 0.009), along - 0.145) / vec2(0.134, 0.146) + 0.5;
			col = insignia(col, badge, false);
		}
		if (abs(rest.x) < 0.145 && zone.g > 0.45 && operator_id >= 0.0) {
			float height = rest.z < 0.0 ? 1.329 : 1.355;
			vec2 tape = vec2(sign(rest.z) * rest.x / 0.202, (height - rest.y) / 0.054) + 0.5;
			col = insignia(col, tape, true);
			if (rest.z < 0.0) {
				float chevron = rest.y - abs(rest.x) * 0.45;
				float braid = 1.0 - smoothstep(0.008, 0.011, abs(chevron - 1.22));
				float bar = 1.0 - smoothstep(0.008, 0.011, abs(chevron - 1.192));
				col = mix(col, vec3(0.67, 0.46, 0.17), braid * step(abs(rest.x), 0.083));
				col = mix(col, stripe_color, bar * step(abs(rest.x), 0.083));
			}
		}
	}
	if (stripes > 0.5) {
		float cuff = abs(rest.x)*0.64 - (rest.y-1.408)*0.768;
		float wrap = smoothstep(0.528,0.532,cuff)*(1.0-smoothstep(0.591,0.595,cuff))*step(0.39,abs(rest.x));
		float thread = band(cuff*67.0 + rest.z*4.0,0.26);
		col = mix(col,mix(vec3(0.014,0.065,0.036),vec3(0.68,0.39,0.11),thread),wrap);
	}
	float ribbon = 1.0 - smoothstep(0.015, 0.017, abs(rest.y - 1.715));
	vec3 helmet = mix(helmet_color, vec3(0.007, 0.04, 0.022), stripes * ribbon);
	float crown = band(atan(rest.x, rest.z + 0.02) * 2.2 + rest.y * 19.0, 0.42);
	vec3 marking = operator_id < 0.5 ? stripe_color : (operator_id < 1.5 ? vec3(0.008,0.072,0.038) : vec3(0.39,0.16,0.021));
	helmet = mix(helmet, marking, stripes * crown * smoothstep(1.735, 1.745, rest.y));
	float trim = 1.0 - smoothstep(0.0012, 0.0024, abs(abs(rest.y - 1.715) - 0.012));
	helmet = mix(helmet, vec3(0.83, 0.58, 0.19), trim * stripes);
	float chip = smoothstep(0.70, 0.76, n) * zone.r;
	helmet = mix(helmet, vec3(0.07), chip * 0.8);
	float dust = smoothstep(1.738,1.81,rest.y)*smoothstep(0.38,0.66,n);
	helmet = mix(helmet,vec3(0.86,0.89,0.92),dust*stripes*0.82);
	col = mix(col, helmet, zone.r);
	col = mix(col, boot_color, zone.b);
	if (hide_helmet>0.5) {
		float cuff = abs(rest.x)*0.64 - (rest.y-1.408)*0.768;
		float bandage = step(.225,abs(rest.x))*(1.-smoothstep(.034,.037,abs(cuff-.214)));
		vec3 tape=mix(vec3(.66,.47,.21),vec3(.19,.019,.012),band(rest.y*31.+rest.z*14.,.48));
		col=mix(col,tape,bandage);
		float seam=abs(rest.y-1.247+.28*abs(rest.x));
		col=mix(col,vec3(.35,.08,.035),(1.-smoothstep(.009,.012,seam))*step(abs(rest.x),.17));
	}
	// Worn tan work gloves separate a bare palm from a black weapon.
	float hand = smoothstep(0.12, 0.74, glove) * hide_helmet;
	col = mix(col, vec3(0.30, 0.20, 0.12) * (0.78 + 0.25*n), hand);
	float dirt = (1.0 - smoothstep(0.03, 0.34, v_height)) * 0.55 * smoothstep(0.3, 0.7, n);
	col = mix(col * form, vec3(0.09, 0.075, 0.06), dirt);
	vec3 big = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	vec3 fine = texture(weave_tex, UV * 26.0).xyz * 2.0 - 1.0;
	NORMAL_MAP = normalize(vec3(big.xy + fine.xy * 0.4 * v_cloth, big.z)) * 0.5 + 0.5;
	if (abs(hit_side)>0.5) {
		float stain = length(vec2(rest.x-0.135*hit_side,(rest.y-1.34)*0.72));
		col = mix(col, vec3(0.088,0.009,0.005),1.0-smoothstep(0.012,0.044,stain-0.049*n));
	}
	ALBEDO = col;
	// Cool indirect skylight on shadowed fabric, strongest on pale leather.
	EMISSION = col * vec3(0.052, 0.064, 0.082) * (0.8 + hand) * hide_helmet;
	METALLIC = clamp(orm.b, 0.0, 0.4) * (1.0 - v_cloth);
	ROUGHNESS = clamp(orm.g * mix(0.92, 1.05, n), 0.36, 0.97);
	SPECULAR = 0.3;
	AO = clamp(orm.r, 0.3, 1.0);
	AO_LIGHT_AFFECT = 0.5;
}
