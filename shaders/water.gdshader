shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.08, 0.56, 0.72);
uniform vec3 deep_color : source_color = vec3(0.03, 0.20, 0.42);
uniform float wave_speed = 1.2;

void vertex() {
	float w1 = sin(VERTEX.x * 0.45 + TIME * wave_speed) * 0.08;
	float w2 = cos(VERTEX.z * 0.52 - TIME * wave_speed * 0.85) * 0.07;
	VERTEX.y += w1 + w2;
}

void fragment() {
	float ripple = sin(UV.x * 48.0 + TIME * 1.8) * cos(UV.y * 48.0 - TIME * 1.4);
	vec3 col = mix(deep_color, shallow_color, 0.5 + 0.5 * ripple);
	ALBEDO = col;
	ROUGHNESS = 0.14;
	METALLIC = 0.18;
	ALPHA = 0.82;
}
