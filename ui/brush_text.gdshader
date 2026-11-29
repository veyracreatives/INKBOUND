shader_type canvas_item;
// Turns crisp text (rendered white into a texture) into hand-painted brush lettering:
// ragged dry-brush edges, streaks along the stroke and uneven ink density.

uniform vec4 ink : source_color = vec4(0.165, 0.137, 0.314, 1.0);
uniform float rough = 0.42;
uniform float streaks = 0.2;
uniform float seed = 0.0;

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

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 q = UV / px;
	vec2 uv = UV + (vec2(vnoise(q * 0.035 + seed), vnoise(q * 0.035 + seed + 17.0)) - 0.5) * px * 7.0;
	float a = 0.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			a += texture(TEXTURE, uv + vec2(float(i), float(j)) * px * 1.8).a;
		}
	}
	a /= 9.0;
	float n = vnoise(q * vec2(0.09, 0.22) + seed) * 0.6 + vnoise(q * 0.5) * 0.4;
	float edge = 0.5 + (n - 0.5) * rough;
	float m = smoothstep(edge - 0.05, edge + 0.05, a);
	float s = vnoise(vec2(q.x * 0.012, q.y * 0.35) + seed * 3.0);
	m *= 1.0 - streaks * (1.0 - smoothstep(0.2, 0.42, s));
	float dens = 0.82 + 0.3 * vnoise(q * 0.06 + 5.0);
	COLOR = vec4(ink.rgb * dens, m * ink.a * COLOR.a);
}
