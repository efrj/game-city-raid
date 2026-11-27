shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Campo de energia da barricada.

uniform vec3 color : source_color = vec3(1.0, 0.25, 0.1);
uniform float energy = 2.0;
uniform float hit = 0.0;
uniform float damage = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = UV * vec2(12.0, 3.0);
	// grade hexagonal aproximada
	vec2 r = vec2(1.0, 1.732);
	vec2 h = r * 0.5;
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	vec2 cid = uv - gv;
	float hex = smoothstep(0.42, 0.5, max(abs(gv.x) * 0.866 + abs(gv.y) * 0.5, abs(gv.y)));
	float scan = 0.5 + 0.5 * sin(UV.y * 40.0 - TIME * 6.0);
	float rim = smoothstep(0.85, 1.0, abs(UV.x * 2.0 - 1.0)) + smoothstep(0.1, 0.0, UV.y) + smoothstep(0.9, 1.0, UV.y);
	float broken = step(hash(cid), damage * 0.75);
	float flick = 0.85 + 0.15 * sin(TIME * 30.0 + hash(cid) * 6.0);
	float a2 = (hex * 0.9 + 0.12 + scan * 0.08 + rim * 0.6) * (1.0 - broken * 0.85) * flick;
	vec3 c = mix(color, vec3(1.0), hit);
	ALBEDO = c * energy * (1.0 + hit * 3.0);
	ALPHA = clamp(a2 * (0.35 + hit), 0.0, 1.0);
}
