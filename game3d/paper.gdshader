shader_type spatial;
// Notebook page: ruled blue lines, a red margin and an optional dotted pencil road.
// UVs are in world units (see IslandMesh).

uniform vec4 paper : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform vec4 line_color : source_color = vec4(0.55, 0.68, 0.98, 1.0);
uniform vec4 margin_color : source_color = vec4(0.95, 0.5, 0.55, 1.0);
uniform vec4 road_color : source_color = vec4(0.55, 0.5, 0.68, 1.0);
uniform float spacing = 0.2;
uniform float margin_x = -0.8;
uniform bool show_road = true;
uniform float light_scale = 0.3183;

varying vec2 page;

void vertex() {
	page = UV;
}

void fragment() {
	vec3 c = paper.rgb;
	float dl = abs(fract(page.y / spacing) - 0.5) * spacing;
	c = mix(c, line_color.rgb, (1.0 - smoothstep(0.006, 0.012, dl)) * 0.55);
	float dm = abs(page.x - margin_x);
	c = mix(c, margin_color.rgb, (1.0 - smoothstep(0.008, 0.016, dm)) * 0.7);
	if (show_road) {
		float rx = sin(page.y * 1.3) * 0.22;
		float dr = abs(page.x - rx);
		c = mix(c, c * vec3(0.93, 0.9, 0.84), 1.0 - smoothstep(0.13, 0.15, dr));
		float dash = step(0.45, fract(page.y * 2.6));
		c = mix(c, road_color.rgb, (1.0 - smoothstep(0.022, 0.032, dr)) * dash);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}

void light() {
	float lit = smoothstep(0.0, 0.07, dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * light_scale * lit;
}
