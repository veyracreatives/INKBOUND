shader_type spatial;
// Soft cartoon shading for the characters: a smooth light-to-shadow ramp with tinted
// shadows, a warm glow where light turns to shadow (like light passing through jelly), a
// soft gloss with a crisp sparkle, a rim light, and bodies a little darker at the bottom.

uniform vec4 albedo : source_color = vec4(0.23, 0.48, 0.94, 1.0);
uniform vec4 shade : source_color = vec4(0.36, 0.3, 0.6, 1.0);
uniform float glow = 0.0;
uniform float gloss = 0.5;
uniform float rim_amount = 0.3;
// Darken toward the bottom of the mesh (0 = off) over this height (mesh units).
uniform float bottom_dark = 0.0;
uniform float height = 1.3;
uniform float light_scale = 0.24;

varying float vy;

void vertex() {
	vy = VERTEX.y;
}

void fragment() {
	float ground = mix(1.0 - bottom_dark, 1.0, smoothstep(0.0, height * 0.7, vy));
	ALBEDO = albedo.rgb * ground;
	ROUGHNESS = 1.0;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = vec3(1.0, 0.97, 1.0) * smoothstep(0.55, 0.95, rim) * rim_amount * 0.6 + albedo.rgb * glow;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndl + 0.4) / 1.4, 0.0, 1.0);
	float ramp = smoothstep(0.08, 0.85, wrap);
	vec3 tint = mix(shade.rgb * 0.55, vec3(1.0), ramp);
	// A warm band where the light falls off.
	float band = smoothstep(0.05, 0.35, wrap) * (1.0 - smoothstep(0.35, 0.7, wrap));
	vec3 warm = ALBEDO * vec3(1.0, 0.75, 0.6) * band * 0.35;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * light_scale * (tint + warm);
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	float soft = pow(nh, 24.0) * 0.35;
	float sparkle = smoothstep(0.985, 0.995, nh);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * light_scale * (soft + sparkle) * gloss * smoothstep(0.0, 0.2, ndl);
}
