shader_type spatial;
render_mode unshaded, cull_front;
// Ink outline (inverted hull). Used as a next pass on toon materials.

uniform vec4 color : source_color = vec4(0.11, 0.09, 0.24, 1.0);
uniform float width = 0.02;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
