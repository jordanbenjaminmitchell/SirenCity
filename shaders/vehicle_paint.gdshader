shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness_val : hint_range(0.05, 1.0) = 0.35;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.12;
uniform float rim_strength : hint_range(0.0, 0.8) = 0.24;
uniform vec4 rim_color : source_color = vec4(1.0, 0.97, 0.9, 1.0);
uniform float emission_strength : hint_range(0.0, 3.0) = 0.0;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(albedo_color.rgb, rim_color.rgb, fresnel * rim_strength);
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	SPECULAR = mix(0.5, 0.85, 1.0 - roughness_val);
	EMISSION = albedo_color.rgb * emission_strength;
}
