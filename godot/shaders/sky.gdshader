shader_type sky;
// Céu procedural: degradê, faixa de brilho no horizonte, sol/lua, estrelas e nuvens.

uniform vec3 top_color : source_color = vec3(0.1, 0.15, 0.3);
uniform vec3 horizon_color : source_color = vec3(0.9, 0.5, 0.3);
uniform vec3 ground_color : source_color = vec3(0.05, 0.05, 0.06);
uniform vec3 sun_color : source_color = vec3(1.0, 0.85, 0.7);
uniform float sun_size = 0.03;
uniform float sun_energy = 18.0;
uniform float stars = 0.0;
uniform float clouds = 0.5;
uniform vec3 cloud_color : source_color = vec3(1.0, 0.8, 0.7);
uniform float city_glow = 0.0;
uniform vec3 glow_color : source_color = vec3(1.0, 0.3, 0.6);
uniform float exposure = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.42));
	col = mix(col, ground_color, smoothstep(0.0, -0.08, h));
	// faixa quente do horizonte
	col += horizon_color * 0.35 * exp(-abs(h) * 22.0);
	col += glow_color * city_glow * exp(-max(h, 0.0) * 14.0) * step(-0.05, h);

	vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(0.0, 0.2, -1.0));
	float sd = dot(d, sun_dir);
	float disc = smoothstep(cos(sun_size), cos(sun_size * 0.85), sd);
	float halo = pow(max(sd, 0.0), 120.0) * 1.2 + pow(max(sd, 0.0), 10.0) * 0.25;

	if (h > 0.0) {
		// estrelas
		if (stars > 0.0) {
			vec2 sp = d.xz / (d.y + 0.25) * 90.0;
			vec2 cell = floor(sp);
			float r = hash(cell);
			float tw = 0.6 + 0.4 * sin(TIME * (2.0 + r * 5.0) + r * 40.0);
			float star = step(0.985, r) * smoothstep(0.32, 0.0, length(fract(sp) - 0.5)) * tw;
			col += vec3(0.8, 0.9, 1.0) * star * stars * smoothstep(0.02, 0.25, h) * 3.0;
		}
		// nuvens
		if (clouds > 0.0) {
			vec2 cp = d.xz / (d.y + 0.08) * 1.4 + vec2(TIME * 0.006, TIME * 0.002);
			float c = fbm(cp);
			c = smoothstep(0.5 - clouds * 0.25, 0.85, c);
			float lit = 0.55 + 0.45 * pow(max(sd, 0.0), 4.0);
			vec3 cc = mix(cloud_color * 0.35, cloud_color, lit) + sun_color * halo * 0.6;
			col = mix(col, cc, c * smoothstep(0.0, 0.2, h) * 0.85);
			disc *= 1.0 - c * 0.85;
		}
	}
	col += sun_color * (disc * sun_energy + halo * 1.6);
	COLOR = col * exposure;
}
