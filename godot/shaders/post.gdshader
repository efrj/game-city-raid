shader_type canvas_item;
// Pós-processamento de tela: aberração cromática, vinheta, grão, clarão de dano e fade.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float aberration = 0.0015;
uniform float vignette = 0.35;
uniform float grain = 0.035;
uniform float damage = 0.0;
uniform float speed = 0.0;
uniform float fade = 0.0;
uniform vec3 fade_color : source_color = vec3(0.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float d = length(c);
	float ab = aberration * (1.0 + speed * 2.0 + damage * 6.0) * d * 2.0;
	vec3 col;
	col.r = texture(screen_tex, uv - c * ab).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv + c * ab).b;
	// desfoque radial leve com velocidade
	if (speed > 0.01) {
		vec3 acc = col;
		for (int i = 1; i < 6; i++) {
			acc += texture(screen_tex, uv - c * float(i) * 0.006 * speed * smoothstep(0.15, 0.6, d)).rgb;
		}
		col = acc / 6.0;
	}
	col *= 1.0 - vignette * smoothstep(0.35, 0.95, d * 1.25);
	col += (hash(uv * 1000.0 + fract(TIME) * 37.0) - 0.5) * grain;
	col = mix(col, vec3(1.0, 0.1, 0.05), damage * 0.35 * smoothstep(0.2, 0.8, d));
	col = mix(col, fade_color, fade);
	COLOR = vec4(col, 1.0);
}
