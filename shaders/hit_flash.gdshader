shader_type canvas_item;

// Rapid emissive white hit-flash + subtle top-left directional rim highlight
// for crisp silhouette readability in swarms.

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.90, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.55, 0.78, 0.88, 0.28);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.24;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.01) {
		discard;
	}

	// Sample slightly bottom-right to detect top-left facing silhouette edge
	vec2 px = TEXTURE_PIXEL_SIZE * 2.4;
	float a_prev = texture(TEXTURE, UV - px).a;
	float rim = clamp(tex.a - a_prev, 0.0, 1.0) * rim_strength;

	vec3 col = tex.rgb * tint_color.rgb;
	col += rim_color.rgb * rim;
	col = mix(col, flash_color.rgb, flash_amount);

	COLOR = vec4(col, tex.a * tint_color.a);
}
