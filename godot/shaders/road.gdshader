shader_type spatial;
// Asfalto: UV.x = metros a partir do eixo, UV.y = índice do segmento, UV2.x = meia-largura em metros.
// COLOR.r = 1 depois da última barricada (linha de chegada).

uniform vec3 asphalt : source_color = vec3(0.12, 0.13, 0.15);
uniform vec3 line_color : source_color = vec3(0.95, 0.92, 0.85);
uniform vec3 edge_color : source_color = vec3(1.0, 0.3, 0.6);
uniform vec3 finish_color : source_color = vec3(1.0, 0.8, 0.4);
uniform float wet = 0.5;
uniform float edge_energy = 2.0;

varying float half_w;
varying float fin;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	half_w = UV2.x;
	fin = COLOR.r;
}

void fragment() {
	float x = UV.x;
	float s = UV.y;
	vec2 wp = vec2(x, s * 6.0);
	float grain = noise(wp * 3.0) * 0.5 + noise(wp * 11.0) * 0.3 + noise(wp * 0.35) * 0.6;
	vec3 col = asphalt * (0.75 + grain * 0.35);
	// faixas de rodagem desgastadas
	float lanes = smoothstep(2.4, 0.0, abs(abs(x) - half_w * 0.45));
	col *= 1.0 - lanes * 0.12;
	float aa = fwidth(x) * 1.2;
	// linha central tracejada (4 segmentos cheios, 4 vazios)
	float dash = step(0.5, fract(s / 8.0));
	float center = smoothstep(0.16 + aa, 0.12, abs(x)) * mix(dash, 1.0, fin);
	// faixas de pista
	float lane_dash = step(0.6, fract(s / 3.0));
	float lane = smoothstep(0.1 + aa, 0.07, abs(abs(x) - half_w * 0.5)) * lane_dash;
	// linhas de borda
	float edge = smoothstep(0.14 + aa, 0.1, abs(abs(x) - (half_w - 0.6)));
	float paint = max(max(center, lane), edge);
	vec3 pc = mix(line_color, finish_color, fin * center);
	col = mix(col, pc * 0.85, paint);
	// poças: manchas de baixa rugosidade
	float puddle = smoothstep(0.45, 0.7, noise(wp * 0.12 + 3.0) * 0.7 + noise(wp * 0.5) * 0.3);
	float w = clamp(wet * (0.55 + puddle * 0.9), 0.0, 1.0);
	ALBEDO = col * (1.0 - w * 0.45);
	ROUGHNESS = mix(0.85, 0.04, w) + paint * 0.15 * (1.0 - w);
	SPECULAR = 0.5 + w * 0.3;
	METALLIC = 0.0;
	// pequena perturbação na normal para os reflexos ondularem
	float nx = noise(wp * 2.0 + TIME * 0.0) - 0.5;
	float nz = noise(wp * 2.0 + 17.0) - 0.5;
	NORMAL_MAP = normalize(vec3(0.5 + nx * 0.25 * (1.0 - w * 0.6), 0.5 + nz * 0.25 * (1.0 - w * 0.6), 1.0));
	// brilho da guia refletido perto da borda
	float glow = exp(-max(half_w - abs(x), 0.0) * 1.3) * 0.25;
	EMISSION = edge_color * glow * edge_energy * 0.25 + finish_color * center * fin * 1.5;
}
