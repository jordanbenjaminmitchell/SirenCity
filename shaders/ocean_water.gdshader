shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.06, 0.56, 0.78, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.22, 0.84, 0.94, 1.0);
uniform vec4 foam_color : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform float wave_speed : hint_range(0.1, 4.0) = 1.4;
uniform float wave_height : hint_range(0.0, 0.5) = 0.14;

varying float v_wave;
varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	float t = TIME * wave_speed;
	float w1 = sin(VERTEX.x * 0.42 + t) * cos(VERTEX.z * 0.28 + t * 0.8);
	float w2 = sin((VERTEX.x - VERTEX.z) * 0.65 - t * 1.25) * 0.45;
	v_wave = w1 + w2;
	VERTEX.y += v_wave * wave_height;
}

void fragment() {
	float t = TIME * wave_speed;
	float shore = clamp(v_uv.x * 2.2, 0.0, 1.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.08, 0.75, shore));
	// Animated shoreline foam ripple + sunlit wave crest sparkles
	float foam_band = 1.0 - smoothstep(0.02, 0.18 + 0.03 * sin(v_uv.y * 28.0 + t * 2.0), v_uv.x);
	float ripple = smoothstep(0.68, 0.92, sin(v_uv.x * 42.0 - t * 2.4 + sin(v_uv.y * 18.0)));
	float crest = smoothstep(0.65, 1.15, v_wave);
	float foam = clamp(foam_band * 0.85 + foam_band * ripple * 0.4 + crest * 0.28, 0.0, 1.0);
	ALBEDO = mix(col, foam_color.rgb, foam);
	ROUGHNESS = mix(0.20, 0.55, foam);
	SPECULAR = 0.65;
	METALLIC = 0.05;
}
