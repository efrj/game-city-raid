class_name World
extends Node3D
## Constrói o distrito 3D de uma fase a partir dos segmentos da simulação
## e converte coordenadas de jogo (z, playerX) em metros.

const SEG_M := 6.0          # metros por segmento (Sim.SEG = 200 unidades)
const HALF_W := 14.0        # meia-largura em metros quando width = 1
const Y_SCALE := 0.02       # metros por unidade de altura do segmento
const K_CURVE := 0.0052     # radianos de rumo por unidade de curva por segmento
const SIDEWALK := 5.0
const CURB_H := 0.28
const LIGHT_POOL := 16

var stage: Dictionary
var look: Dictionary
var night := false
var n := 0
var P := PackedVector3Array()
var A := PackedFloat32Array()
var Wd := PackedFloat32Array()   # meia-largura em metros por ponto

var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var lamps: Array = []         # posições das cabeças dos postes, em ordem de z
var lamp_z: PackedFloat32Array = PackedFloat32Array()
var lights: Array = []
var gates := {}               # índice do segmento -> {node, shield, mat, lights, beam, dead}
var rng := RandomNumberGenerator.new()

var _road_mat: ShaderMaterial


func build(stage_data: Dictionary, segments: Array, gate_idx: Array) -> void:
	stage = stage_data
	look = stage["look"]
	night = look["night"]
	rng.seed = int(stage["seed"]) * 7 + 11
	_build_frames(segments)
	_build_environment()
	_build_road(segments)
	_build_sides()
	_build_city(segments)
	_build_lamps()
	_build_gantries(gate_idx)
	for gi in gate_idx:
		_build_gate(gi)


# --- quadro da avenida ---------------------------------------------------------

func _build_frames(segments: Array) -> void:
	n = segments.size()
	P.resize(n + 1)
	A.resize(n + 1)
	Wd.resize(n + 1)
	var pos := Vector3.ZERO
	var a := 0.0
	for i in n + 1:
		var s: Dictionary = segments[min(i, n - 1)]
		pos.y = s["y"] * Y_SCALE
		P[i] = pos
		A[i] = a
		Wd[i] = s["width"] * HALF_W
		var c: float = s["curve"]
		var mid := a + c * K_CURVE * 0.5
		pos += Vector3(sin(mid), 0.0, -cos(mid)) * SEG_M
		a += c * K_CURVE


func _idx(z: float) -> Array:
	var f := z / Sim.SEG
	var i := clampi(int(floor(f)), 0, n - 1)
	return [i, clampf(f - i, 0.0, 1.0)]


func heading(z: float) -> float:
	var it := _idx(z)
	return lerpf(A[it[0]], A[it[0] + 1], it[1])


func center(z: float) -> Vector3:
	var it := _idx(z)
	var f := z / Sim.SEG
	var p := P[it[0]].lerp(P[it[0] + 1], it[1])
	# fora da avenida (antes do início ou depois do fim) continua em linha reta
	if f > n:
		var a := A[n]
		p += Vector3(sin(a), 0.0, -cos(a)) * (f - n) * SEG_M
	elif f < 0.0:
		p += Vector3(0, 0, -1) * f * SEG_M
	return p


func right_vec(z: float) -> Vector3:
	var a := heading(z)
	return Vector3(cos(a), 0.0, sin(a))


func half_width_m(z: float) -> float:
	var it := _idx(z)
	return lerpf(Wd[it[0]], Wd[it[0] + 1], it[1])


## Posição em metros para (z de jogo, x de jogo em unidades de playerX, altura em metros).
func pos_at(z: float, x: float, h: float = 0.0) -> Vector3:
	return center(z) + right_vec(z) * x * HALF_W + Vector3.UP * h


## Base alinhada à avenida (−Z aponta para a frente), com a inclinação do relevo.
func basis_at(z: float) -> Basis:
	var a := heading(z)
	var fwd := Vector3(sin(a), 0.0, -cos(a))
	var dy := center(z + Sim.SEG * 1.5).y - center(z - Sim.SEG * 1.5).y
	fwd = (fwd * SEG_M * 3.0 + Vector3.UP * dy).normalized()
	return Basis.looking_at(fwd, Vector3.UP)


func yaw_basis(z: float) -> Basis:
	return Basis(Vector3.UP, -heading(z))


# --- ambiente --------------------------------------------------------------------

func _build_environment() -> void:
	var pal: Dictionary = stage["pal"]
	var top := Stages.col(stage, "skyTop")
	var hor := Stages.col(stage, "skyHor")
	var sunc := Stages.col(stage, "sun")
	var haze := Color.html(look["haze"])

	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("top_color", top)
	sky_mat.set_shader_parameter("horizon_color", hor)
	sky_mat.set_shader_parameter("ground_color", hor.darkened(0.7))
	sky_mat.set_shader_parameter("sun_color", sunc)
	sky_mat.set_shader_parameter("sun_size", 0.05 if night else 0.035)
	sky_mat.set_shader_parameter("sun_energy", 6.0 if night else 22.0)
	sky_mat.set_shader_parameter("stars", 1.0 if stage["stars"] else 0.0)
	sky_mat.set_shader_parameter("clouds", 0.25 if night else 0.55)
	sky_mat.set_shader_parameter("cloud_color", hor.lerp(Color.WHITE, 0.15) if not night else hor.lightened(0.15))
	sky_mat.set_shader_parameter("city_glow", 0.6 if night else 0.0)
	sky_mat.set_shader_parameter("glow_color", Stages.col(stage, "edge"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55 if night else 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15 if night else 1.0
	env.ssr_enabled = true
	env.ssr_max_steps = 72
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 2.5
	env.ssr_depth_tolerance = 0.4
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.9 if night else 0.55
	env.glow_bloom = 0.08 if night else 0.03
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if not night else Environment.GLOW_BLEND_MODE_ADDITIVE
	for l in 7:
		env.set_glow_level(l, 1.0 if l in [1, 3, 4, 5] else 0.0)
	env.fog_enabled = true
	env.fog_light_color = hor.lerp(haze, 0.4).lerp(top, 0.3)
	env.fog_density = look["fog"] * 0.6
	env.fog_sky_affect = 0.12
	env.fog_aerial_perspective = 0.6
	env.fog_height = 0.0
	env.fog_height_density = 0.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = look["vfog"] * 0.35
	env.volumetric_fog_albedo = haze.lerp(Color.WHITE, 0.3)
	env.volumetric_fog_emission = haze * (0.03 if night else 0.0)
	env.volumetric_fog_length = 180.0
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	var az := deg_to_rad(look["sun_az"])
	var el := deg_to_rad(look["sun_el"])
	var to_sun := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	sun.basis = Basis.looking_at(-to_sun, Vector3.UP if absf(to_sun.y) < 0.99 else Vector3.FORWARD)
	sun.light_color = sunc.lerp(Color.WHITE, 0.25)
	sun.light_energy = 0.35 if night else (1.1 + look["sun_el"] / 60.0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 0.6
	sun.directional_shadow_max_distance = 260.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.light_volumetric_fog_energy = 1.4
	add_child(sun)


# --- avenida -----------------------------------------------------------------------

func _mi(mesh: Mesh, mat: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _build_road(segments: Array) -> void:
	var cols := 6
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	for i in n + 1:
		var a := A[i]
		var r := Vector3(cos(a), 0.0, sin(a))
		var w := Wd[i]
		var fin := 1.0 if segments[min(i, n - 1)]["finish"] else 0.0
		for c in cols + 1:
			var t := float(c) / cols * 2.0 - 1.0
			verts.append(P[i] + r * w * t)
			norms.append(Vector3.UP)
			uvs.append(Vector2(w * t, float(i)))
			uv2s.append(Vector2(w, 0.0))
			colors.append(Color(fin, 0, 0))
	for i in n:
		for c in cols:
			var a0 := i * (cols + 1) + c
			var b0 := a0 + cols + 1
			idx.append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
	var mesh := _array_mesh(verts, norms, uvs, idx, colors, uv2s)
	_road_mat = ShaderMaterial.new()
	_road_mat.shader = load("res://shaders/road.gdshader")
	_road_mat.set_shader_parameter("asphalt", Stages.col(stage, "roadA").darkened(0.15 if night else 0.0))
	_road_mat.set_shader_parameter("line_color", Stages.col(stage, "line"))
	_road_mat.set_shader_parameter("edge_color", Stages.col(stage, "edge"))
	_road_mat.set_shader_parameter("finish_color", Stages.col(stage, "sun"))
	_road_mat.set_shader_parameter("wet", look["wet"])
	_road_mat.set_shader_parameter("edge_energy", look["neon"] * 2.0)
	_mi(mesh, _road_mat, false)


func _array_mesh(verts, norms, uvs, idx, colors = null, uv2s = null) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	if colors != null:
		arr[Mesh.ARRAY_COLOR] = colors
	if uv2s != null:
		arr[Mesh.ARRAY_TEX_UV2] = uv2s
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Faixa contínua ao longo da avenida. profile = lista de [lateral_m, altura]
## relativos à borda (lateral cresce para fora). side = +1 direita, -1 esquerda.
func _side_strip(side: float, profile: Array, uv_scale := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := profile.size()
	var rows: Array = []
	for i in n + 1:
		var a := A[i]
		var r := Vector3(cos(a), 0.0, sin(a)) * side
		var row: Array = []
		for p in profile:
			row.append(P[i] + r * (Wd[i] + p[0]) + Vector3.UP * p[1])
		rows.append(row)
	for i in n:
		for j in k - 1:
			var a0: Vector3 = rows[i][j]
			var a1: Vector3 = rows[i][j + 1]
			var b0: Vector3 = rows[i + 1][j]
			var b1: Vector3 = rows[i + 1][j + 1]
			var u0 := float(i) * SEG_M * uv_scale
			var u1 := float(i + 1) * SEG_M * uv_scale
			var v0: float = profile[j][0] * uv_scale
			var v1: float = profile[j + 1][0] * uv_scale + (profile[j + 1][1] - profile[j][1]) * uv_scale
			var tri := [[a0, Vector2(v0, u0)], [b0, Vector2(v0, u1)], [a1, Vector2(v1, u0)], [a1, Vector2(v1, u0)], [b0, Vector2(v0, u1)], [b1, Vector2(v1, u1)]]
			if side < 0:
				tri = [tri[0], tri[2], tri[1], tri[3], tri[5], tri[4]]
			for t in tri:
				st.set_uv(t[1])
				st.add_vertex(t[0])
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _build_sides() -> void:
	var side_col := Stages.col(stage, "side")
	var walk := StandardMaterial3D.new()
	walk.albedo_color = side_col.darkened(0.25)
	walk.roughness = lerpf(0.85, 0.25, look["wet"])
	walk.albedo_texture = _noise_tex(0.08)
	walk.uv1_scale = Vector3(0.25, 0.25, 1)
	var ground := StandardMaterial3D.new()
	ground.albedo_color = side_col.darkened(0.6)
	ground.roughness = lerpf(0.95, 0.35, look["wet"])
	ground.albedo_texture = walk.albedo_texture
	ground.uv1_scale = Vector3(0.05, 0.05, 1)
	var neon := _glow_mat(Stages.col(stage, "edge"), 3.0 + look["neon"] * 3.0, false)
	for side in [-1.0, 1.0]:
		# meio-fio + calçada
		_mi(_side_strip(side, [[0.0, 0.0], [0.0, CURB_H], [0.35, CURB_H], [SIDEWALK, CURB_H + 0.05]]), walk, false)
		# chão das quadras
		_mi(_side_strip(side, [[SIDEWALK, CURB_H + 0.05], [SIDEWALK + 40.0, CURB_H + 0.1], [SIDEWALK + 260.0, -2.0]]), ground, false)
		# faixa de neon na guia
		_mi(_side_strip(side, [[-0.02, CURB_H + 0.02], [0.22, CURB_H + 0.02]]), neon, false)
		_mi(_side_strip(side, [[-0.03, 0.06], [-0.03, 0.14]]), neon, false)


func _noise_tex(freq: float) -> NoiseTexture2D:
	var nt := NoiseTexture2D.new()
	var fn := FastNoiseLite.new()
	fn.frequency = freq
	fn.fractal_octaves = 4
	nt.noise = fn
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	var g := Gradient.new()
	g.set_color(0, Color(0.7, 0.7, 0.7))
	g.set_color(1, Color(1.05, 1.05, 1.05))
	nt.color_ramp = g
	return nt


func _glow_mat(c: Color, energy: float, additive := true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if additive:
		m.shader = load("res://shaders/glow.gdshader")
		m.set_shader_parameter("color", c)
		m.set_shader_parameter("energy", energy)
	else:
		m.shader = _solid_glow_shader()
		m.set_shader_parameter("color", c)
		m.set_shader_parameter("energy", energy)
	return m


static var _solid_shader: Shader
static func _solid_glow_shader() -> Shader:
	if _solid_shader == null:
		_solid_shader = Shader.new()
		_solid_shader.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nuniform vec4 color : source_color = vec4(1.0);\nuniform float energy = 3.0;\nvoid fragment(){ ALBEDO = color.rgb * energy; }\n"
	return _solid_shader


# --- cidade --------------------------------------------------------------------------

func _build_city(segments: Array) -> void:
	var items: Array = []   # [Transform3D, Color, Color custom]
	var signs: Array = []
	var pal_a := Stages.col(stage, "buildA")
	var pal_b := Stages.col(stage, "buildB")
	var skyline: float = stage["skyline"]
	var lit_base := 0.32 if night else 0.12
	var neon_chance: float = clampf(look["neon"] * 0.28, 0.05, 0.5)
	var sign_cols := [Stages.col(stage, "edge"), Stages.col(stage, "win"), Stages.col(stage, "win2"), Color("#3de0ff"), Color("#ff3d8a")]
	for side in [-1.0, 1.0]:
		var cursor := -30.0
		while cursor < n + 40:
			var span_m := rng.randf_range(12.0, 28.0)
			var span := span_m / SEG_M
			var c := cursor + span * 0.5
			var i0 := clampi(int(cursor), 0, n)
			var i1 := clampi(int(cursor + span) + 1, 0, n)
			var wmax := 0.0
			for i in range(i0, i1 + 1):
				wmax = max(wmax, Wd[i])
			var seg: Dictionary = segments[clampi(int(c), 0, n - 1)]
			var bh: float = seg["bhR"] if side > 0 else seg["bhL"]
			var h := bh * 0.013 * rng.randf_range(0.75, 1.25)
			var depth := rng.randf_range(14.0, 30.0)
			var setback := rng.randf_range(0.5, 3.0)
			var lateral := wmax + SIDEWALK + setback + depth * 0.5
			var z := c * Sim.SEG
			var base = center(z) + right_vec(z) * side * lateral
			var yb := yaw_basis(z)
			var style := rng.randf()
			var tint := pal_a.lerp(pal_b, rng.randf())
			var roll := rng.randf()
			if roll < 0.18:
				tint = Color(0.55, 0.56, 0.58).lerp(pal_a, 0.25)      # concreto
			elif roll < 0.3:
				tint = Color(0.2, 0.22, 0.26).lerp(pal_b, 0.2)        # torre escura
			elif roll < 0.38:
				tint = Color(0.78, 0.74, 0.66).lerp(pal_a, 0.3)       # pedra clara
			tint = tint.lightened(rng.randf_range(0.0, 0.15)) if rng.randf() < 0.5 else tint.darkened(rng.randf_range(0.0, 0.25))
			if style > 0.33 and style < 0.7:
				tint = tint.darkened(0.25)
			var neon := 1.0 if rng.randf() < neon_chance else 0.0
			var lit := clampf(lit_base + rng.randf_range(-0.2, 0.25), 0.05, 0.95)
			items.append(_bx(base, yb, Vector3(span_m - rng.randf_range(0.6, 2.5), h, depth), tint, style, lit, neon))
			# torre recuada no topo
			if h > 45.0 and rng.randf() < 0.45:
				var h2 := h * rng.randf_range(0.25, 0.6)
				var top = base + Vector3.UP * h
				items.append(_bx(top, yb, Vector3(span_m * 0.6, h2, depth * 0.6), tint.lightened(0.05), rng.randf(), lit, neon))
				if rng.randf() < 0.5:
					items.append(_bx(top + Vector3.UP * h2, yb, Vector3(0.5, h2 * 0.5 + 8.0, 0.5), tint.darkened(0.3), 0.1, 0.0, 1.0))
			# letreiro voltado para a avenida
			if rng.randf() < 0.22 + look["neon"] * 0.18 and h > 14.0:
				var vertical := rng.randf() < 0.5
				var sw := rng.randf_range(3.0, 5.0) if vertical else rng.randf_range(8.0, min(14.0, span_m - 2.0))
				var sh := rng.randf_range(9.0, 16.0) if vertical else rng.randf_range(4.0, 6.5)
				var sy := rng.randf_range(7.0, max(8.0, min(h - sh - 2.0, 40.0)))
				var face = base - right_vec(z) * side * (depth * 0.5 + 0.35)
				var sb := yb * Basis(Vector3.UP, PI * 0.5 * side)
				var lat_off := rng.randf_range(-span_m * 0.25, span_m * 0.25)
				var forward := Vector3(sin(heading(z)), 0, -cos(heading(z)))
				var t := Transform3D(sb.scaled(Vector3(sw, sh, 1.0)), face + forward * lat_off + Vector3.UP * (sy + sh * 0.5))
				signs.append([t, sign_cols[rng.randi() % sign_cols.size()], Color(rng.randf(), rng.randf(), rng.randf(), 0)])
			# segunda fileira, mais alta
			if rng.randf() < 0.85:
				var d2 := rng.randf_range(18.0, 40.0)
				var lat2 := lateral + depth * 0.5 + rng.randf_range(6.0, 30.0) + d2 * 0.5
				var h3 := (1500.0 + rng.randf() * skyline) * 0.016 * rng.randf_range(0.8, 1.6)
				var b2 = center(z) + right_vec(z) * side * lat2
				items.append(_bx(b2, yb, Vector3(span_m * rng.randf_range(0.9, 1.6), h3, d2), pal_a.lerp(pal_b, rng.randf()).darkened(0.1), rng.randf(), lit, 1.0 if rng.randf() < neon_chance * 0.6 else 0.0))
			cursor += span
	# torres distantes que formam o horizonte
	var k := 0.0
	while k < n + 60:
		k += rng.randf_range(6.0, 16.0)
		for side in [-1.0, 1.0]:
			if rng.randf() < 0.55:
				continue
			var z := k * Sim.SEG
			var dist := rng.randf_range(140.0, 420.0)
			var hh := (2000.0 + rng.randf() * skyline * 1.6) * 0.02
			var fw := rng.randf_range(24.0, 60.0)
			var bb = center(z) + right_vec(z) * side * dist + Vector3.UP * rng.randf_range(-6.0, 0.0)
			items.append(_bx(bb, Basis(Vector3.UP, rng.randf() * TAU), Vector3(fw, hh, fw * rng.randf_range(0.6, 1.2)), pal_b.darkened(0.2), rng.randf(), lit_base, 1.0 if rng.randf() < neon_chance else 0.0))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0])
		mm.set_instance_color(i, items[i][1])
		mm.set_instance_custom_data(i, items[i][2])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/building.gdshader")
	mat.set_shader_parameter("win_a", Stages.col(stage, "win"))
	mat.set_shader_parameter("win_b", Stages.col(stage, "win2"))
	mat.set_shader_parameter("neon_color", Stages.col(stage, "edge"))
	mat.set_shader_parameter("glass_tint", Stages.col(stage, "skyTop").darkened(0.55) if night else Stages.col(stage, "skyTop").lerp(Color(0.2, 0.25, 0.3), 0.6))
	mat.set_shader_parameter("win_energy", 4.5 if night else 1.2)
	mat.set_shader_parameter("neon_energy", 2.0 + look["neon"] * 3.0)
	mat.set_shader_parameter("day", 0.0 if night else 1.0)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)

	if signs.size() > 0:
		var sm := MultiMesh.new()
		sm.transform_format = MultiMesh.TRANSFORM_3D
		sm.use_colors = true
		sm.use_custom_data = true
		var q := QuadMesh.new()
		sm.mesh = q
		sm.instance_count = signs.size()
		for i in signs.size():
			sm.set_instance_transform(i, signs[i][0])
			sm.set_instance_color(i, signs[i][1])
			sm.set_instance_custom_data(i, signs[i][2])
		var smat := ShaderMaterial.new()
		smat.shader = load("res://shaders/sign.gdshader")
		smat.set_shader_parameter("energy", (2.5 if night else 1.4) + look["neon"])
		var smi := MultiMeshInstance3D.new()
		smi.multimesh = sm
		smi.material_override = smat
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(smi)


func _bx(base: Vector3, b: Basis, size: Vector3, tint: Color, style: float, lit: float, neon: float) -> Array:
	var sink := 24.0
	var s := Vector3(size.x, size.y + sink, size.z)
	var t := Transform3D(b.scaled(s), base + Vector3.UP * (size.y - sink) * 0.5)
	return [t, tint, Color(rng.randf(), style, lit, neon)]


# --- postes e luzes -----------------------------------------------------------------

func _build_lamps() -> void:
	var poles: Array = []
	var heads: Array = []
	var step := 5
	var i := 2
	while i < n:
		for side in [-1.0, 1.0]:
			var z := (i + (0.0 if side > 0 else 2.5)) * Sim.SEG
			var w := half_width_m(z)
			var r = right_vec(z) * side
			var foot = center(z) + r * (w + 1.1) + Vector3.UP * CURB_H
			var yb := yaw_basis(z)
			poles.append(Transform3D(yb.scaled(Vector3(0.22, 9.0, 0.22)), foot + Vector3.UP * 4.5))
			var arm_mid = foot + Vector3.UP * 8.9 - r * 1.3
			poles.append(Transform3D(Basis.looking_at(r, Vector3.UP).scaled(Vector3(0.14, 0.14, 2.8)), arm_mid))
			var head = foot + Vector3.UP * 8.75 - r * 2.5
			heads.append(Transform3D(yb.scaled(Vector3(0.5, 0.12, 1.4)), head))
			lamps.append(head + Vector3.DOWN * 0.4)
			lamp_z.append(z)
		i += step
	# ordena por z
	var order := range(lamps.size())
	order.sort_custom(func(a, b): return lamp_z[a] < lamp_z[b])
	var l2: Array = []
	var z2 := PackedFloat32Array()
	for o in order:
		l2.append(lamps[o])
		z2.append(lamp_z[o])
	lamps = l2
	lamp_z = z2

	var pm := MultiMesh.new()
	pm.transform_format = MultiMesh.TRANSFORM_3D
	pm.mesh = BoxMesh.new()
	pm.instance_count = poles.size()
	for k in poles.size():
		pm.set_instance_transform(k, poles[k])
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.16, 0.17, 0.19)
	pmat.metallic = 0.8
	pmat.roughness = 0.35
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = pm
	pmi.material_override = pmat
	add_child(pmi)

	var hm := MultiMesh.new()
	hm.transform_format = MultiMesh.TRANSFORM_3D
	hm.mesh = BoxMesh.new()
	hm.instance_count = heads.size()
	for k in heads.size():
		hm.set_instance_transform(k, heads[k])
	var lamp_col := _lamp_color()
	var hmi := MultiMeshInstance3D.new()
	hmi.multimesh = hm
	hmi.material_override = _glow_mat(lamp_col, 6.0 if night else 1.5, false)
	hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hmi)

	var dusk: bool = night or look["sun_el"] < 12.0
	if dusk:
		for k in LIGHT_POOL:
			var l := OmniLight3D.new()
			l.light_color = lamp_col
			l.light_energy = 5.0 if night else 2.2
			l.omni_range = 26.0
			l.omni_attenuation = 1.3
			l.light_volumetric_fog_energy = 2.5 if night else 1.0
			l.light_specular = 1.0
			l.shadow_enabled = false
			l.visible = false
			add_child(l)
			lights.append(l)


func _lamp_color() -> Color:
	var w := Stages.col(stage, "win")
	if night:
		return w.lerp(Color(1.0, 0.85, 0.7), 0.35)
	return Color(1.0, 0.82, 0.6)


## Põe o conjunto de luzes reais nos postes mais próximos à frente da câmera.
func update_lights(cam_z: float) -> void:
	if lights.is_empty():
		return
	var start := lamp_z.bsearch(cam_z - Sim.SEG * 6)
	for k in lights.size():
		var j := start + k
		var l: OmniLight3D = lights[k]
		if j < lamps.size():
			l.visible = true
			l.position = lamps[j]
		else:
			l.visible = false


# --- pórticos sobre a avenida ----------------------------------------------------

func _build_gantries(gate_idx: Array) -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.2, 0.21, 0.24)
	metal.metallic = 0.7
	metal.roughness = 0.4
	var panel_mat := ShaderMaterial.new()
	panel_mat.shader = load("res://shaders/sign.gdshader")
	panel_mat.set_shader_parameter("energy", 3.0 if night else 1.6)
	var i := 90
	while i < n - 40:
		var near_gate := false
		for g in gate_idx:
			if abs(g - i) < 20:
				near_gate = true
		if not near_gate:
			var z := i * Sim.SEG
			var w := half_width_m(z) + 2.0
			var root := Node3D.new()
			root.transform = Transform3D(yaw_basis(z), center(z))
			add_child(root)
			for side in [-1.0, 1.0]:
				var post := MeshInstance3D.new()
				post.mesh = BoxMesh.new()
				post.material_override = metal
				post.transform = Transform3D(Basis().scaled(Vector3(0.7, 12.0, 0.7)), Vector3(side * w, 6.0, 0))
				root.add_child(post)
			var beam := MeshInstance3D.new()
			beam.mesh = BoxMesh.new()
			beam.material_override = metal
			beam.transform = Transform3D(Basis().scaled(Vector3(w * 2.0 + 0.7, 1.2, 1.0)), Vector3(0, 12.0, 0))
			root.add_child(beam)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = QuadMesh.new()
			var count := 3
			mm.instance_count = count
			for k in count:
				var x := (float(k) - (count - 1) * 0.5) * w * 0.62
				mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(w * 0.55, 2.6, 1)), Vector3(x, 10.0, 0.55)))
				var cc: Color = [Stages.col(stage, "edge"), Color("#3de0ff"), Stages.col(stage, "win")][k % 3]
				mm.set_instance_color(k, cc)
				mm.set_instance_custom_data(k, Color(rng.randf(), 0.8 if k == 1 else rng.randf() * 0.5, 0, 0))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = panel_mat
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)
		i += rng.randi_range(110, 170)


# --- barricadas -----------------------------------------------------------------

func _build_gate(gi: int) -> void:
	var z := gi * Sim.SEG
	var w := half_width_m(z)
	var root := Node3D.new()
	root.transform = Transform3D(yaw_basis(z), center(z))
	add_child(root)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.13, 0.13, 0.15)
	metal.metallic = 0.85
	metal.roughness = 0.3
	var hazard := StandardMaterial3D.new()
	hazard.albedo_texture = _hazard_tex()
	hazard.uv1_scale = Vector3(w * 0.5, 1, 1)
	hazard.roughness = 0.45
	hazard.metallic = 0.3
	var hp_lights: Array = []
	var pylons: Array = []
	var maxhp: int = stage["gateHp"]
	for side in [-1.0, 1.0]:
		var py := Node3D.new()
		py.position = Vector3(side * (w + 1.6), 0, 0)
		root.add_child(py)
		pylons.append(py)
		var body := MeshInstance3D.new()
		body.mesh = BoxMesh.new()
		body.material_override = metal
		body.transform = Transform3D(Basis().scaled(Vector3(2.6, 13.0, 2.6)), Vector3(0, 6.5, 0))
		py.add_child(body)
		var cap := MeshInstance3D.new()
		cap.mesh = BoxMesh.new()
		cap.material_override = hazard
		cap.transform = Transform3D(Basis().scaled(Vector3(3.0, 1.2, 3.0)), Vector3(0, 13.4, 0))
		py.add_child(cap)
		for k in maxhp:
			var led := MeshInstance3D.new()
			led.mesh = BoxMesh.new()
			led.transform = Transform3D(Basis().scaled(Vector3(1.6, 0.6, 0.1)), Vector3(-side * 0.0, 1.6 + k * (10.0 / maxhp), 1.33))
			led.material_override = _glow_mat(Color(1.0, 0.18, 0.08), 6.0, false)
			led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			py.add_child(led)
			hp_lights.append(led)
	var beam := Node3D.new()
	root.add_child(beam)
	for y in [1.1, 9.0]:
		var bar := MeshInstance3D.new()
		bar.mesh = BoxMesh.new()
		bar.material_override = hazard
		bar.transform = Transform3D(Basis().scaled(Vector3(w * 2.0 + 1.0, 1.4 if y < 2 else 1.0, 0.9)), Vector3(0, y, 0))
		beam.add_child(bar)
	var shield := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w * 2.0 + 0.4, 9.6)
	shield.mesh = q
	shield.position = Vector3(0, 5.0, 0)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/shield.gdshader")
	smat.set_shader_parameter("color", Color(1.0, 0.28, 0.08))
	smat.set_shader_parameter("energy", 2.5)
	shield.material_override = smat
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shield)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.3, 0.1)
	glow.light_energy = 4.0
	glow.omni_range = 30.0
	glow.position = Vector3(0, 5, 3)
	glow.light_volumetric_fog_energy = 3.0
	root.add_child(glow)
	gates[gi] = {"node": root, "shield": shield, "mat": smat, "lights": hp_lights, "beam": beam, "glow": glow, "dead": false, "pylons": pylons, "max": maxhp}


func _hazard_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.5])
	g.colors = PackedColorArray([Color(1.0, 0.72, 0.05), Color(0.06, 0.06, 0.07)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0.5, 0.5)
	t.repeat = GradientTexture2D.REPEAT
	t.width = 64
	t.height = 64
	return t


func update_gate(gi: int, hp: int, flash: float) -> void:
	var g: Dictionary = gates.get(gi, {})
	if g.is_empty() or g["dead"]:
		return
	var mx: int = g["max"]
	var mat: ShaderMaterial = g["mat"]
	mat.set_shader_parameter("hit", clampf(flash / 0.08, 0.0, 1.0))
	mat.set_shader_parameter("damage", 1.0 - float(hp) / mx)
	var leds: Array = g["lights"]
	var per := leds.size() / 2
	for k in leds.size():
		(leds[k] as MeshInstance3D).visible = (k % per) < hp
	(g["glow"] as OmniLight3D).light_energy = 3.0 + flash * 60.0


func destroy_gate(gi: int) -> void:
	var g: Dictionary = gates.get(gi, {})
	if g.is_empty() or g["dead"]:
		return
	g["dead"] = true
	(g["shield"] as Node3D).visible = false
	for l in g["lights"]:
		(l as Node3D).visible = false
	var beam: Node3D = g["beam"]
	var tw := create_tween().set_parallel(true)
	for bar in beam.get_children():
		var b := bar as Node3D
		var target := b.position + Vector3(rng.randf_range(-4, 4), -b.position.y + 0.5, rng.randf_range(6, 14))
		tw.tween_property(b, "position", target, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(b, "rotation", Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.25, 0.25)), 0.9)
	var glow: OmniLight3D = g["glow"]
	tw.tween_property(glow, "light_energy", 0.0, 1.2)
