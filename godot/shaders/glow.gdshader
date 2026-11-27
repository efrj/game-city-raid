shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// Material emissivo genérico (traçantes, chamas, hologramas).
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 4.0;
uniform float fresnel = 0.0;
uniform float pulse = 0.0;

void fragment() {
	float f = mix(1.0, pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0), fresnel);
	float p = 1.0 + pulse * sin(TIME * 8.0);
	ALBEDO = color.rgb * energy * p;
	ALPHA = color.a * f;
}
