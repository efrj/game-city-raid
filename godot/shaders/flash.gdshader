shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// Sobreposição para piscar o alvo atingido.
instance uniform float flash = 0.0;
void fragment() {
	ALBEDO = vec3(1.0, 0.9, 0.8) * flash * 6.0;
	ALPHA = flash;
}
