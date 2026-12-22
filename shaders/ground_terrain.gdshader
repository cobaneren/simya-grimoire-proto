shader_type canvas_item;

// Seamless non-repetitive dark-fantasy terrain shader.
// Uses rotated multi-scale sampling + procedural fBm noise splatting to eliminate
// visible tile seams while blending mossy earth, damp charcoal undergrowth, and weathered stone.

uniform sampler2D base_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 arena_half_size = vec2(900.0, 550.0);
uniform float world_scale = 0.0022;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += amp * noise(p);
		p = rot * p * 2.02;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 world_pos = (UV - vec2(0.5)) * (arena_half_size * 2.0);
	vec2 uv_a = world_pos * world_scale;

	// Rotated, shifted second sample prevents visible repeating grid patterns
	mat2 r = mat2(vec2(0.82, -0.57), vec2(0.57, 0.82));
	vec2 uv_b = (r * world_pos) * (world_scale * 0.73) + vec2(0.37, 0.61);

	float n_blend = smoothstep(0.32, 0.68, fbm(world_pos * 0.0028 + vec2(3.1, -1.7)));
	float n_stone = smoothstep(0.56, 0.78, fbm(world_pos * 0.0038 + vec2(-5.4, 2.3)));
	float n_moss = smoothstep(0.42, 0.72, fbm(world_pos * 0.0052 + vec2(8.2, 6.4)));

	vec3 col_a = texture(base_tex, uv_a).rgb;
	vec3 col_b = texture(base_tex, uv_b).rgb;
	vec3 base = mix(col_a, col_b, n_blend);

	// Desaturate slightly and grade toward cool slate greens, charcoals & damp earth browns
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	vec3 graded = mix(vec3(luma), base, 0.72);
	graded *= vec3(0.82, 0.88, 0.86);

	// Blend subtle weathered stone patches and dark mossy undergrowth
	vec3 stone_col = vec3(0.16, 0.18, 0.20) * (0.78 + 0.44 * fbm(world_pos * 0.015));
	vec3 moss_col = vec3(0.08, 0.12, 0.10) * (0.85 + 0.3 * n_moss);

	vec3 final_col = mix(graded, moss_col, n_moss * 0.28);
	final_col = mix(final_col, stone_col, n_stone * 0.36);

	// Subtle ritual center clearing ring hint
	float r_dist = length(world_pos);
	float ring = smoothstep(106.0, 96.0, r_dist) * smoothstep(82.0, 92.0, r_dist);
	final_col = mix(final_col, vec3(0.20, 0.26, 0.28), ring * 0.28);

	// Soft edge darkening inside arena border
	vec2 edge_d = abs(world_pos) / arena_half_size;
	float edge_f = max(edge_d.x, edge_d.y);
	float border_dark = smoothstep(0.82, 1.0, edge_f);
	final_col *= (1.0 - border_dark * 0.48);

	COLOR = vec4(final_col, 1.0);
}
