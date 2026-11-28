shader_type canvas_item;
// Makes the crisp Blender renders read more like a watercolour painting on paper:
// a slight hand wobble, soft pigment bleed, darker pooled edges where colours meet,
// patchy washes and paper grain.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform float wobble = 1.2;      // pixels of hand-drawn wobble
uniform float bleed = 1.6;       // pixels of pigment bleed
uniform float edge_dark = 0.22;  // how much edges darken where colours meet
uniform float wash = 0.12;       // patchiness of the colour wash
uniform float grain = 0.045;     // paper grain
uniform float paper = 0.07;      // lift towards the paper colour
uniform vec3 paper_color : source_color = vec3(1.0, 0.98, 0.93);

varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv = UV + (texture(noise, UV * 5.0).rg - 0.5) * px * wobble * 2.0;
	vec4 c = texture(TEXTURE, uv);
	vec2 o = px * bleed;
	vec4 b = (texture(TEXTURE, uv + vec2(o.x, 0.0)) + texture(TEXTURE, uv - vec2(o.x, 0.0))
		+ texture(TEXTURE, uv + vec2(0.0, o.y)) + texture(TEXTURE, uv - vec2(0.0, o.y))) * 0.25;
	vec3 col = mix(c.rgb, b.rgb / max(b.a, 0.001), 0.45 * b.a);
	float edge = smoothstep(0.04, 0.3, length(c.rgb - b.rgb / max(b.a, 0.001)));
	col *= 1.0 - edge_dark * edge * c.a;
	float n = texture(noise, UV * 1.7).r;
	float g = texture(noise, UV * 23.0).g;
	col *= 1.0 + (n - 0.5) * wash * 2.0 + (g - 0.5) * grain * 2.0;
	col = mix(col, paper_color, paper);
	COLOR = vec4(col, c.a) * modulate;
}
