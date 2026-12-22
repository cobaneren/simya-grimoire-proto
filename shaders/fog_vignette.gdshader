shader_type canvas_item;

// Subtle drifting cyan-teal layered mist + soft radial screen-space vignette.

uniform float fog_opacity = 0.11;
uniform float vignette_strength = 0.56;
uniform vec3 fog_color : source_color = vec3(0.18, 0.46, 0.52);

float hash(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered * vec2(1.0, 0.92));

	// Two drifting layers of soft cyan mist concentrated slightly toward outer edges
	float m1 = noise(uv * 4.5 + vec2(TIME * 0.035, TIME * 0.014));
	float m2 = noise(uv * 7.2 + vec2(-TIME * 0.028, TIME * 0.02));
	float mist = smoothstep(0.35, 0.85, m1 * 0.6 + m2 * 0.4);
	float edge_mask = smoothstep(0.15, 0.68, dist);
	float fog_alpha = mist * edge_mask * fog_opacity;

	// Soft radial dark navy vignette framing the play area
	float vig = smoothstep(0.34, 0.78, dist) * vignette_strength;
	vec3 vig_col = vec3(0.02, 0.03, 0.05);

	vec3 col = mix(fog_color, vig_col, clamp(vig / max(0.001, vig + fog_alpha), 0.0, 1.0));
	float alpha = clamp(fog_alpha + vig * 0.82, 0.0, 0.82);

	COLOR = vec4(col, alpha);
}
