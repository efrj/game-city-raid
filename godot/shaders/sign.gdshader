shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Letreiros de neon animados. INSTANCE_CUSTOM: r = semente, g = padrão, b = matiz secundária.
uniform float energy = 3.0;
varying vec4 cd;
varying vec3 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() { cd = INSTANCE_CUSTOM; tint = COLOR.rgb; }

void fragment() {
	vec2 uv = UV;
	float seed = cd.r * 50.0;
	float pat = cd.g;
	vec3 c2 = mix(tint.gbr, vec3(1.0), 0.3);
	float frame = step(min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)), 0.035);
	float m = 0.0;
	vec3 col = tint;
	if (pat < 0.25) {
		// barras de "texto" que rolam
		vec2 g = vec2(uv.x * 6.0 - TIME * 0.6 + seed, uv.y * 5.0);
		vec2 id = floor(g);
		float on = step(0.35, hash(id + seed)) * step(0.15, fract(g.y)) * step(fract(g.y), 0.75);
		m = on * step(0.1, fract(g.x));
	} else if (pat < 0.5) {
		// anéis pulsando
		float d = length(uv - 0.5);
		m = smoothstep(0.03, 0.0, abs(fract(d * 4.0 - TIME * 0.7 + seed) - 0.5) - 0.18);
		col = mix(tint, c2, step(0.5, fract(d * 2.0 - TIME * 0.35)));
	} else if (pat < 0.75) {
		// equalizador
		float bx = floor(uv.x * 10.0);
		float hgt = 0.2 + 0.7 * abs(sin(TIME * (1.5 + hash(vec2(bx, seed)) * 3.0) + bx));
		m = step(uv.y, hgt) * step(0.2, fract(uv.x * 10.0)) * step(0.1, uv.y);
		col = mix(tint, c2, uv.y);
	} else {
		// seta / chevron
		float ch = abs(fract((uv.y * 3.0 + abs(uv.x - 0.5) * 3.0) - TIME * 0.8) - 0.5);
		m = smoothstep(0.2, 0.15, ch);
	}
	float flicker = step(0.03, hash(vec2(floor(TIME * 12.0), seed)));
	vec3 e = col * (m + frame) * energy * mix(0.4, 1.0, flicker);
	ALBEDO = e + tint * 0.04;
}
