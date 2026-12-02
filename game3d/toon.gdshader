shader_type spatial;
// Cartoon shading: two-tone light, a crisp gloss highlight and a soft rim light.

uniform vec4 albedo : source_color = vec4(0.23, 0.48, 0.94, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float rim_amount = 0.22;
uniform float gloss = 0.5;
uniform float gloss_size = 0.975;
uniform float light_scale = 0.2;
// Parts that glow by themselves (flames, bolts, stars).
uniform float glow = 0.0;

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = rim_color.rgb * smoothstep(0.6, 0.9, rim) * rim_amount + albedo.rgb * glow;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, 0.07, ndl) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * light_scale * lit;
	vec3 h = normalize(LIGHT + VIEW);
	float spec = smoothstep(gloss_size, gloss_size + 0.015, dot(NORMAL, h)) * lit;
	SPECULAR_LIGHT += LIGHT_COLOR * light_scale * spec * gloss;
}
