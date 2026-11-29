shader_type canvas_item;
// Gooey watercolour ink: rounded boxes (the buttons), dripping blobs and loose drops are
// merged with a smooth union. The edges are ragged like a wide brush stroke, the fill is
// painted (streaks, granulation, darker pigment pooled at the edges) and a soft wet sheen
// keeps it looking like fresh ink.

uniform int box_count = 0;
uniform vec4 boxes[10];
uniform vec4 box_colors[10];
uniform int drop_count = 0;
uniform vec4 drops[8];
uniform float brush = 1.0;

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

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

float sd_round_box(vec2 p, vec2 c, vec2 h, float r) {
	vec2 q = abs(p - c) - h + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float sd_capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float hh = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * hh) - r;
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

void fragment() {
	vec2 p = pos + vec2(sin(pos.y * 0.045 + TIME * 2.1), cos(pos.x * 0.04 + TIME * 1.7)) * 2.0;
	float d = 1e5;
	vec3 col = vec3(0.0);
	float wsum = 0.0;
	for (int i = 0; i < 10; i++) {
		if (i >= box_count) {
			break;
		}
		vec4 b = boxes[i];
		float di = sd_round_box(p, b.xy, b.zw, min(b.z, b.w) * 0.8);
		// Brush stroke: ragged top/bottom edges streaked along the stroke, rougher ends.
		float along = (p.x - b.x) / max(b.z, 1.0);
		float rag = vnoise(vec2(p.x * 0.03, p.y * 0.11)) * 0.65 + vnoise(vec2(p.x * 0.11, p.y * 0.3)) * 0.35;
		di += (rag - 0.5) * 16.0 * brush * (0.6 + 0.6 * smoothstep(0.6, 1.0, abs(along)));
		for (int k = 0; k < 2; k++) {
			float fk = float(k);
			float sx = (k == 0 ? -0.45 : 0.32) * b.z;
			float ph = TIME * (1.1 + 0.3 * fk) + float(i) * 1.7 + fk * 2.3;
			float len = 8.0 + 22.0 * (0.5 + 0.5 * sin(ph));
			vec2 top = vec2(b.x + sx, b.y + b.w - 10.0);
			di = smin(di, sd_capsule(p, top, top + vec2(0.0, len), 7.0 + 2.0 * sin(ph * 0.7)), 10.0);
		}
		d = smin(d, di, 26.0);
		float w = exp(-0.06 * max(di, -50.0));
		col += box_colors[i].rgb * w;
		wsum += w;
	}
	for (int j = 0; j < 8; j++) {
		if (j >= drop_count) {
			break;
		}
		vec4 dp = drops[j];
		float dj = length(p - dp.xy) - dp.z;
		d = smin(d, dj, 22.0);
		float w2 = exp(-0.06 * max(dj, -50.0));
		col += box_colors[int(dp.w)].rgb * w2;
		wsum += w2;
	}
	col /= max(wsum, 1e-5);

	// Painted fill: streaks along the stroke, pigment granulation, darker pooled edges.
	float streak = vnoise(vec2(p.x * 0.008, p.y * 0.07));
	col *= 0.9 + 0.22 * streak;
	col *= 0.93 + 0.12 * vnoise(p * 0.35);
	col = mix(col, col * 0.72, smoothstep(-18.0, -1.0, d) * 0.55);
	// Wet sheen (soft, not glossy plastic).
	float h = sqrt(clamp(-d / 26.0, 0.0, 1.0));
	vec2 g = vec2(dFdx(h), dFdy(h));
	vec3 n = normalize(vec3(-g * 10.0, 1.0));
	vec3 L = normalize(vec3(-0.45, -0.7, 0.6));
	vec3 R = reflect(-L, n);
	float spec = pow(clamp(R.z, 0.0, 1.0), 24.0);
	vec3 shaded = col * (0.9 + 0.12 * clamp(dot(n, L), 0.0, 1.0)) + vec3(spec) * 0.22;
	// Thin dark pigment line where the paint dried at the edge.
	shaded = mix(shaded, col * 0.5, smoothstep(-4.0, -1.5, d) * 0.7);
	COLOR = vec4(shaded, clamp(0.5 - d, 0.0, 1.0));
}
