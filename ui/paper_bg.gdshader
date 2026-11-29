shader_type canvas_item;
// Sketchbook paper for the menu: warm cream paper with grain, soft lavender watercolour
// clouds at the top, a peach glow behind the book and a faint centre fold.

uniform vec2 size = vec2(720.0, 1280.0);
uniform vec4 paper : source_color = vec4(0.98, 0.945, 0.875, 1.0);
uniform vec4 wash_a : source_color = vec4(0.80, 0.74, 0.93, 1.0);
uniform vec4 wash_b : source_color = vec4(1.0, 0.85, 0.7, 1.0);
uniform float drift = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = UV * size;
	vec3 col = paper.rgb;
	// Soft lavender watercolour clouds tucked into the top corners, darker at their rims.
	float shape = abs(UV.x - 0.5) * 1.4 + (0.3 - UV.y) * 2.2 - 0.75 + (fbm(p * 0.006 + vec2(drift * 0.015, 3.0)) - 0.5) * 0.6;
	float cloud = smoothstep(0.25, 0.32, shape);
	float rim = smoothstep(0.25, 0.28, shape) - smoothstep(0.28, 0.36, shape);
	col = mix(col, wash_a.rgb, cloud * 0.38);
	col = mix(col, wash_a.rgb * 0.85, rim * 0.22);
	// A soft warm glow behind the book.
	vec2 g = (UV - vec2(0.5, 0.42)) * vec2(1.0, 1.7);
	col = mix(col, wash_b.rgb, exp(-dot(g, g) * 7.0) * 0.28);
	// A faint wash in the bottom corners.
	float low = abs(UV.x - 0.5) * 1.3 + (UV.y - 0.75) * 2.4 - 0.75 + (fbm(p * 0.006 + vec2(8.0, 1.0)) - 0.5) * 0.5;
	col = mix(col, wash_a.rgb, smoothstep(0.2, 0.32, low) * 0.22);
	// Paper grain and fibres.
	col *= 0.975 + 0.05 * fbm(p * 0.3);
	col *= 1.0 - 0.025 * vnoise(p * vec2(0.9, 2.4));
	// Centre fold of the sketchbook and a gentle vignette.
	float fold = (UV.x - 0.5) * size.x / 22.0;
	col *= 1.0 - 0.07 * exp(-fold * fold);
	vec2 v = (UV - 0.5) * vec2(1.25, 1.0);
	col *= 1.0 - 0.1 * dot(v, v);
	COLOR = vec4(col, 1.0);
}
