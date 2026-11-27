shader_type spatial;
render_mode cull_back;
// Fachadas procedurais. Cada instância de MultiMesh traz:
//   COLOR            cor da parede
//   INSTANCE_CUSTOM  r = semente, g = estilo (0..1), b = fração de janelas acesas, a = neon nas quinas

uniform vec3 win_a : source_color = vec3(1.0, 0.8, 0.6);
uniform vec3 win_b : source_color = vec3(0.6, 0.8, 1.0);
uniform vec3 neon_color : source_color = vec3(1.0, 0.2, 0.6);
uniform vec3 glass_tint : source_color = vec3(0.12, 0.16, 0.22);
uniform float win_energy = 3.0;
uniform float neon_energy = 4.0;
uniform float day = 1.0;

varying vec3 lp;
varying vec3 ln;
varying vec3 sz;
varying vec4 cd;
varying vec3 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	sz = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = (VERTEX + 0.5) * sz;
	ln = NORMAL;
	cd = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
}

void fragment() {
	float seed = cd.r * 97.0;
	float style = cd.g;
	vec3 wall = tint;
	if (abs(ln.y) > 0.5) {
		// telhado
		vec2 g = fract(lp.xz / 4.0);
		float seam = step(0.96, max(g.x, g.y));
		ALBEDO = wall * 0.45 * (1.0 - seam * 0.3);
		ROUGHNESS = 0.9;
		float beacon = step(0.5, fract(seed * 3.1)) * smoothstep(1.2, 0.0, length(lp.xz - sz.xz * 0.5));
		EMISSION = vec3(1.0, 0.1, 0.05) * beacon * (0.5 + 0.5 * sin(TIME * 3.0 + seed)) * 6.0 * (1.0 - day * 0.7);
	} else {
		vec2 f; float fw;
		if (abs(ln.x) > 0.5) { f = vec2(lp.z, lp.y); fw = sz.z; } else { f = vec2(lp.x, lp.y); fw = sz.x; }
		float face = abs(ln.x) > 0.5 ? sign(ln.x) : 2.0 * sign(ln.z);
		vec2 cell;
		float wx0; float wx1; float wy0; float wy1;
		if (style < 0.33) {        // janelas recortadas
			cell = vec2(1.9, 3.4); wx0 = 0.18; wx1 = 0.82; wy0 = 0.3; wy1 = 0.84;
		} else if (style < 0.7) {  // pele de vidro com faixas de laje
			cell = vec2(1.5, 3.6); wx0 = 0.05; wx1 = 0.95; wy0 = 0.18; wy1 = 0.97;
		} else {                   // brises verticais
			cell = vec2(1.1, 3.8); wx0 = 0.4; wx1 = 0.98; wy0 = 0.1; wy1 = 0.96;
		}
		vec2 q = f / cell;
		vec2 id = floor(q);
		vec2 u = fract(q);
		float win = step(wx0, u.x) * step(u.x, wx1) * step(wy0, u.y) * step(u.y, wy1);
		// pavimento térreo (vitrines)
		float ground = step(f.y, 4.5);
		win = mix(win, step(0.06, fract(f.x / 6.0)) * step(0.6, f.y) * step(f.y, 3.9), ground);
		// suaviza à distância para não cintilar
		float aa = clamp(1.0 - length(fwidth(q)) * 1.6, 0.0, 1.0);
		float cov = (wx1 - wx0) * (wy1 - wy0);
		win = mix(cov, win, aa);
		// margem nas quinas
		float edge = min(f.x, fw - f.x);
		win *= step(0.6, edge);
		float r = hash(id + vec2(seed, face * 13.0));
		float r2 = hash(id.yx + vec2(face, seed));
		float lit = step(1.0 - cd.b, r);
		lit = mix(cd.b, lit, aa);
		lit = max(lit, ground * 0.9);
		// algumas janelas piscam devagar
		lit *= 0.85 + 0.15 * sin(TIME * (0.5 + r2) + r * 30.0);
		vec3 office = mix(vec3(1.0, 0.82, 0.6), vec3(0.75, 0.88, 1.0), step(0.55, hash(id.yy + seed)));
		vec3 wc = mix(office, mix(win_a, win_b, step(0.5, r2)), step(0.82, r2));
		wc *= 0.25 + 0.75 * pow(hash(id * 1.7 + seed), 2.0);
		// frisos a cada 4 andares, base mais escura e variação vertical
		float ledge = smoothstep(0.12, 0.0, abs(fract(f.y / 14.4) - 0.02)) * step(5.0, f.y);
		float base_dark = mix(0.55, 1.0, smoothstep(0.0, 8.0, f.y));
		vec3 w2 = wall * base_dark * (0.9 + 0.2 * hash(vec2(floor(f.y / 14.4), seed)));
		w2 = mix(w2, wall * 1.35, ledge);
		win *= 1.0 - ledge;
		ALBEDO = mix(w2, glass_tint, win);
		ROUGHNESS = mix(0.82, 0.06, win);
		METALLIC = mix(0.0, 0.85, win);
		SPECULAR = mix(0.4, 0.9, win);
		vec3 e = wc * lit * win * win_energy;
		// neon nas quinas
		float n = cd.a * smoothstep(0.35, 0.05, edge);
		e += neon_color * n * neon_energy * (0.9 + 0.1 * sin(TIME * 8.0 + seed));
		// friso no topo
		e += neon_color * cd.a * smoothstep(0.5, 0.0, abs(f.y - sz.y + 0.8)) * neon_energy * 0.8;
		EMISSION = e;
	}
}
