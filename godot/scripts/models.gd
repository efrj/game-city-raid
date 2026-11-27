class_name Models
## Modelos 3D montados em código. Todos olham para −Z (a frente da avenida).
## Cada modelo guarda nós que animam em metadados: "spin" (rotores), "blink" (luzes).

static var _mats := {}


static func mat(key: String, color: Color, metallic := 0.5, rough := 0.4, emission := 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


static func glow(key: String, color: Color, energy := 5.0, additive := false) -> ShaderMaterial:
	var k := "g_" + key
	if _mats.has(k):
		return _mats[k]
	var m := ShaderMaterial.new()
	if additive:
		m.shader = load("res://shaders/glow.gdshader")
		m.set_shader_parameter("fresnel", 0.0)
	else:
		m.shader = World._solid_glow_shader()
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("energy", energy)
	_mats[k] = m
	return m


static func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, rot: Vector3, m: Material, seg := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node3D, r: float, pos: Vector3, scale: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	mi.mesh = s
	mi.material_override = m
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


## Polígono (no plano XZ) extrudado em Y. Bom para asas, lemes e placas.
static func _slab(parent: Node3D, pts: PackedVector2Array, thick: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(pts)
	var h := thick * 0.5
	for k in range(0, tri.size(), 3):
		var a := pts[tri[k]]
		var b := pts[tri[k + 1]]
		var c := pts[tri[k + 2]]
		# topo e base com orientação consistente
		var top := [Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), Vector3(c.x, h, c.y)]
		var n = (top[1] - top[0]).cross(top[2] - top[0])
		if n.y < 0:
			top = [top[0], top[2], top[1]]
		for v in top:
			st.add_vertex(v)
		var bot := [Vector3(top[0].x, -h, top[0].z), Vector3(top[2].x, -h, top[2].z), Vector3(top[1].x, -h, top[1].z)]
		for v in bot:
			st.add_vertex(v)
	var cw := 0.0
	for i in pts.size():
		var p0 := pts[i]
		var p1 := pts[(i + 1) % pts.size()]
		cw += (p1.x - p0.x) * (p1.y + p0.y)
	for i in pts.size():
		var p0 := pts[i]
		var p1 := pts[(i + 1) % pts.size()]
		var q := [Vector3(p0.x, h, p0.y), Vector3(p1.x, h, p1.y), Vector3(p1.x, -h, p1.y), Vector3(p0.x, -h, p0.y)]
		if cw > 0:
			st.add_vertex(q[0]); st.add_vertex(q[1]); st.add_vertex(q[2])
			st.add_vertex(q[0]); st.add_vertex(q[2]); st.add_vertex(q[3])
		else:
			st.add_vertex(q[0]); st.add_vertex(q[2]); st.add_vertex(q[1])
			st.add_vertex(q[0]); st.add_vertex(q[3]); st.add_vertex(q[2])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


# --- jogador ----------------------------------------------------------------------

static func player_jet() -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var hull := mat("hull", Color(0.82, 0.85, 0.9), 0.75, 0.28)
	var dark := mat("hull_dark", Color(0.12, 0.13, 0.16), 0.7, 0.35)
	var accent := glow("accent", Color(0.2, 0.9, 1.0), 6.0)
	var glass := mat("canopy", Color(0.05, 0.12, 0.2), 0.9, 0.05)
	glass.emission_enabled = true
	glass.emission = Color(0.1, 0.5, 0.8)
	glass.emission_energy_multiplier = 0.6

	# fuselagem
	_cyl(body, 0.5, 0.62, 5.2, Vector3(0, 0, 0.4), Vector3(PI / 2, 0, 0), hull, 20)
	_cyl(body, 0.0, 0.5, 2.6, Vector3(0, 0, -3.5), Vector3(-PI / 2, 0, 0), hull, 20)
	_sphere(body, 0.5, Vector3(0, 0.42, -1.6), Vector3(0.75, 0.6, 2.0), glass)
	# entradas de ar laterais
	for s in [-1.0, 1.0]:
		_box(body, Vector3(0.45, 0.55, 2.4), Vector3(s * 0.62, -0.08, 0.6), dark)
	# asas em delta
	var wing := PackedVector2Array([Vector2(0.3, -1.4), Vector2(2.45, 1.6), Vector2(2.45, 2.2), Vector2(0.3, 2.0)])
	for s in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for p in wing:
			pts.append(Vector2(p.x * s, p.y))
		_slab(body, pts, 0.14, Vector3(0, -0.12, 0), hull)
		# filete de luz na borda de ataque
		_box(body, Vector3(0.06, 0.06, 3.6), Vector3(s * 1.375, -0.04, 0.1), accent, Vector3(0, s * 0.622, 0))
		# canards
		var can := PackedVector2Array([Vector2(0.4 * s, -2.6), Vector2(1.2 * s, -2.0), Vector2(1.2 * s, -1.75), Vector2(0.4 * s, -1.9)])
		_slab(body, can, 0.08, Vector3(0, 0.05, 0), hull)
		# lemes inclinados
		var fin := PackedVector2Array([Vector2(0, 0.8), Vector2(1.5, 2.3), Vector2(1.5, 2.9), Vector2(0, 2.8)])
		var f := _slab(body, fin, 0.1, Vector3(s * 0.45, 0.35, 0), hull, Vector3(0, 0, PI / 2 + s * 0.35))
		f.scale = Vector3(1, 1, 1)
		# luzes de navegação
		var nav := glow("nav_r" if s < 0 else "nav_g", Color(1, 0.1, 0.1) if s < 0 else Color(0.1, 1, 0.3), 10.0)
		_sphere(body, 0.09, Vector3(s * 2.45, -0.1, 1.9), Vector3.ONE, nav)
	# motores
	var flames: Array = []
	for s in [-0.36, 0.36]:
		_cyl(body, 0.36, 0.42, 1.0, Vector3(s, 0, 3.2), Vector3(PI / 2, 0, 0), dark)
		_cyl(body, 0.28, 0.28, 0.06, Vector3(s, 0, 3.72), Vector3(PI / 2, 0, 0), glow("nozzle", Color(1.0, 0.55, 0.2), 8.0))
		var fl := _cyl(body, 0.27, 0.02, 2.4, Vector3(s, 0, 4.9), Vector3(-PI / 2, 0, 0), glow("flame", Color(0.4, 0.7, 1.0, 0.9), 5.0, true))
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var core := _cyl(body, 0.16, 0.01, 1.4, Vector3(s, 0, 4.4), Vector3(-PI / 2, 0, 0), glow("flame_core", Color(1.0, 0.85, 0.7, 1.0), 6.0, true))
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flames.append(fl)
		flames.append(core)
	# faixa de luz dorsal
	_box(body, Vector3(0.08, 0.04, 2.8), Vector3(0, 0.6, 1.0), accent)
	root.set_meta("flames", flames)
	root.set_meta("body", body)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.3)
	l.light_energy = 2.0
	l.omni_range = 9.0
	l.position = Vector3(0, -0.5, 5.0)
	l.shadow_enabled = false
	root.add_child(l)
	root.set_meta("engine_light", l)
	return root


# --- inimigos -----------------------------------------------------------------

static func heli(armor_col: Color) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var hull := mat("heli_hull", Color(0.18, 0.2, 0.22), 0.6, 0.45)
	var stripe := mat("heli_stripe", armor_col, 0.3, 0.5)
	var glass := mat("heli_glass", Color(0.05, 0.08, 0.1), 0.9, 0.05)
	_sphere(body, 1.0, Vector3(0, 0, 0), Vector3(1.1, 1.0, 1.8), hull)
	_sphere(body, 0.8, Vector3(0, 0.15, -1.1), Vector3(1.05, 0.85, 1.0), glass)
	_cyl(body, 0.18, 0.4, 4.4, Vector3(0, 0.25, 3.2), Vector3(PI / 2, 0, 0), hull)
	_box(body, Vector3(0.08, 1.3, 0.9), Vector3(0, 0.8, 5.2), stripe)
	_box(body, Vector3(1.6, 0.06, 0.6), Vector3(0, 0.3, 5.0), hull)
	_box(body, Vector3(2.3, 0.1, 0.3), Vector3(0, -0.2, 0.2), stripe)
	for s in [-1.0, 1.0]:
		_box(body, Vector3(0.1, 0.1, 3.0), Vector3(s * 0.9, -1.2, 0), hull)
		_box(body, Vector3(0.08, 0.6, 0.08), Vector3(s * 0.9, -0.9, -0.8), hull)
		_box(body, Vector3(0.08, 0.6, 0.08), Vector3(s * 0.9, -0.9, 0.8), hull)
		# casulos de foguetes
		_cyl(body, 0.2, 0.2, 1.2, Vector3(s * 1.3, -0.25, 0.1), Vector3(PI / 2, 0, 0), hull)
	var rotor := Node3D.new()
	rotor.position = Vector3(0, 1.15, 0.1)
	body.add_child(rotor)
	for k in 2:
		_box(rotor, Vector3(0.28, 0.04, 6.2), Vector3.ZERO, mat("blade", Color(0.08, 0.08, 0.09), 0.3, 0.6), Vector3(0, k * PI / 2.0, 0))
	var disc := _cyl(rotor, 3.1, 3.1, 0.02, Vector3.ZERO, Vector3.ZERO, glow("rotor_blur", Color(0.6, 0.7, 0.8, 0.07), 1.0, true), 32)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tail := Node3D.new()
	tail.position = Vector3(0.12, 0.8, 5.3)
	body.add_child(tail)
	_box(tail, Vector3(0.04, 1.4, 0.18), Vector3.ZERO, mat("blade", Color(0.08, 0.08, 0.09)))
	_box(tail, Vector3(0.04, 0.18, 1.4), Vector3.ZERO, mat("blade", Color(0.08, 0.08, 0.09)))
	# farol de busca e luzes
	var beam := _cyl(body, 0.15, 2.6, 9.0, Vector3(0, -4.6, -2.6), Vector3(0.45, 0, 0), glow("searchlight", Color(0.9, 0.95, 1.0, 0.05), 1.0, true), 20)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var red := _sphere(body, 0.12, Vector3(0, -0.95, 0.3), Vector3.ONE, glow("beacon", Color(1, 0.08, 0.05), 14.0))
	root.set_meta("spin", [[rotor, Vector3.UP, 26.0], [tail, Vector3.RIGHT, 40.0]])
	root.set_meta("blink", [red])
	root.set_meta("body", body)
	return root


static func car(armored: bool, accent: Color) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var paint := mat("car_armor" if armored else "car_paint", Color(0.16, 0.17, 0.15) if armored else Color(0.55, 0.08, 0.1), 0.7 if armored else 0.6, 0.45 if armored else 0.22)
	var dark := mat("car_dark", Color(0.05, 0.05, 0.06), 0.4, 0.5)
	var glass := mat("car_glass", Color(0.02, 0.03, 0.05), 0.9, 0.04)
	var tire := mat("tire", Color(0.03, 0.03, 0.03), 0.0, 0.8)
	_box(body, Vector3(3.0, 1.1, 5.4), Vector3(0, 0.95, 0), paint)
	_box(body, Vector3(2.6, 0.9, 3.0), Vector3(0, 1.9, 0.3), paint)
	_box(body, Vector3(2.62, 0.6, 2.6), Vector3(0, 1.95, 0.25), glass)
	_box(body, Vector3(3.1, 0.3, 5.5), Vector3(0, 0.45, 0), dark)
	for sx in [-1.0, 1.0]:
		for sz in [-1.7, 1.7]:
			_cyl(body, 0.55, 0.55, 0.5, Vector3(sx * 1.35, 0.55, sz), Vector3(0, 0, PI / 2), tire, 14)
	# luz de freio traseira (o jogador vê a traseira)
	_box(body, Vector3(2.8, 0.18, 0.06), Vector3(0, 1.3, 2.72), glow("taillight", Color(1, 0.05, 0.08), 9.0))
	_box(body, Vector3(2.4, 0.12, 0.06), Vector3(0, 1.1, -2.72), glow("headlight", Color(1, 0.95, 0.85), 8.0))
	# neon embaixo
	var under := _box(body, Vector3(2.8, 0.05, 5.0), Vector3(0, 0.12, 0), glow("underglow_" + accent.to_html(), accent, 4.0))
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bar: MeshInstance3D = null
	if armored:
		_box(body, Vector3(3.3, 0.5, 1.2), Vector3(0, 0.8, -2.8), dark)
		for k in 3:
			_box(body, Vector3(3.15, 0.08, 0.5), Vector3(0, 1.4 + k * 0.01, -1.5 + k * 1.4), dark)
		bar = _box(body, Vector3(1.6, 0.16, 0.3), Vector3(0, 2.42, 0.4), glow("lightbar", Color(1.0, 0.5, 0.05), 10.0))
		_cyl(body, 0.12, 0.12, 1.6, Vector3(0, 2.6, -0.4), Vector3(PI / 2, 0, 0), dark)
	root.set_meta("blink", [bar] if bar else [])
	root.set_meta("body", body)
	return root


static func drone(c: Color) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var shell := mat("drone_shell", Color(0.85, 0.87, 0.9), 0.6, 0.25)
	var dark := mat("drone_dark", Color(0.06, 0.06, 0.08), 0.6, 0.4)
	_sphere(body, 0.55, Vector3.ZERO, Vector3(1.2, 0.55, 1.2), shell)
	_sphere(body, 0.22, Vector3(0, -0.05, -0.55), Vector3.ONE, glow("drone_eye", Color(1, 0.1, 0.2), 12.0))
	var spins: Array = []
	for k in 4:
		var a := PI / 4 + k * PI / 2
		var off := Vector3(cos(a), 0, sin(a)) * 1.25
		_box(body, Vector3(0.14, 0.1, 1.5), off * 0.5, dark, Vector3(0, -a + PI / 2, 0))
		var ring := _cyl(body, 0.62, 0.62, 0.08, off + Vector3(0, 0.05, 0), Vector3.ZERO, glow("drone_ring_" + c.to_html(), c, 6.0), 24)
		ring.scale = Vector3(1, 1, 1)
		var inner := _cyl(body, 0.55, 0.55, 0.09, off + Vector3(0, 0.05, 0), Vector3.ZERO, dark, 24)
		inner.scale = Vector3(1, 1.2, 1)
		var prop := Node3D.new()
		prop.position = off + Vector3(0, 0.14, 0)
		body.add_child(prop)
		_box(prop, Vector3(1.0, 0.02, 0.1), Vector3.ZERO, shell)
		spins.append([prop, Vector3.UP, 50.0 * (1 if k % 2 else -1)])
	root.set_meta("spin", spins)
	root.set_meta("body", body)
	return root


static func enemy_jet() -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	# vem de frente: o nariz aponta para +Z (na direção do jogador)
	body.rotation.y = PI
	var hull := mat("ej_hull", Color(0.15, 0.15, 0.17), 0.8, 0.3)
	var red := glow("ej_red", Color(1.0, 0.1, 0.15), 8.0)
	_cyl(body, 0.42, 0.5, 4.2, Vector3(0, 0, 0.3), Vector3(PI / 2, 0, 0), hull)
	_cyl(body, 0.0, 0.42, 2.0, Vector3(0, 0, -2.8), Vector3(-PI / 2, 0, 0), hull)
	_sphere(body, 0.4, Vector3(0, 0.3, -1.3), Vector3(0.7, 0.55, 1.6), glow("ej_canopy", Color(1.0, 0.25, 0.1), 3.0))
	for s in [-1.0, 1.0]:
		var wing := PackedVector2Array([Vector2(0.3 * s, -0.6), Vector2(2.0 * s, 1.4), Vector2(2.0 * s, 1.9), Vector2(0.3 * s, 1.8)])
		_slab(body, wing, 0.12, Vector3(0, -0.05, 0), hull)
		_box(body, Vector3(0.05, 0.05, 2.6), Vector3(s * 1.15, 0.02, 0.4), red, Vector3(0, s * 0.705, 0))
		var fin := PackedVector2Array([Vector2(0, 1.0), Vector2(1.1, 2.2), Vector2(1.1, 2.6), Vector2(0, 2.5)])
		_slab(body, fin, 0.08, Vector3(s * 0.3, 0.3, 0), hull, Vector3(0, 0, PI / 2 + s * 0.5))
	_cyl(body, 0.32, 0.38, 0.5, Vector3(0, 0, 2.6), Vector3(PI / 2, 0, 0), hull)
	var fl := _cyl(body, 0.3, 0.02, 2.0, Vector3(0, 0, 3.8), Vector3(-PI / 2, 0, 0), glow("ej_flame", Color(1.0, 0.45, 0.2, 0.9), 5.0, true))
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("body", body)
	return root


static func fuel_truck() -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var cab := mat("truck_cab", Color(0.9, 0.9, 0.92), 0.4, 0.3)
	var tank := mat("truck_tank", Color(0.75, 0.78, 0.8), 0.9, 0.18)
	var dark := mat("car_dark", Color(0.05, 0.05, 0.06), 0.4, 0.5)
	var green := glow("fuel_green", Color(0.2, 1.0, 0.45), 6.0)
	_box(body, Vector3(2.8, 2.2, 2.2), Vector3(0, 1.5, -2.9), cab)
	_box(body, Vector3(2.82, 0.8, 1.0), Vector3(0, 2.1, -3.5), mat("car_glass", Color(0.02, 0.03, 0.05), 0.9, 0.04))
	_box(body, Vector3(2.8, 0.4, 7.4), Vector3(0, 0.55, 0.6), dark)
	_cyl(body, 1.25, 1.25, 5.6, Vector3(0, 1.95, 1.0), Vector3(PI / 2, 0, 0), tank, 24)
	_cyl(body, 1.27, 1.27, 0.25, Vector3(0, 1.95, -0.6), Vector3(PI / 2, 0, 0), green, 24)
	_cyl(body, 1.27, 1.27, 0.25, Vector3(0, 1.95, 2.6), Vector3(PI / 2, 0, 0), green, 24)
	for sx in [-1.0, 1.0]:
		for sz in [-2.9, 1.0, 2.6]:
			_cyl(body, 0.5, 0.5, 0.45, Vector3(sx * 1.25, 0.5, sz), Vector3(0, 0, PI / 2), mat("tire", Color(0.03, 0.03, 0.03), 0.0, 0.8), 14)
	# marcador holográfico: anel girando e seta
	var holo := Node3D.new()
	holo.position = Vector3(0, 5.6, 0.6)
	root.add_child(holo)
	var ring_mat := glow("fuel_holo", Color(0.25, 1.0, 0.5, 0.8), 3.0, true)
	var t := TorusMesh.new()
	t.inner_radius = 1.7
	t.outer_radius = 1.9
	t.rings = 32
	t.ring_segments = 8
	var ring := MeshInstance3D.new()
	ring.mesh = t
	ring.material_override = ring_mat
	ring.rotation.x = PI / 2
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holo.add_child(ring)
	var arrow := PackedVector2Array([Vector2(-0.5, -1.0), Vector2(0.5, -1.0), Vector2(0.5, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(-1.0, 0.0), Vector2(-0.5, 0.0)])
	var arr := _slab(holo, arrow, 0.1, Vector3.ZERO, ring_mat, Vector3(PI / 2, 0, 0))
	arr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := OmniLight3D.new()
	l.light_color = Color(0.3, 1.0, 0.5)
	l.light_energy = 3.0
	l.omni_range = 12.0
	l.position = Vector3(0, 3.0, 0)
	root.add_child(l)
	root.set_meta("spin", [[holo, Vector3.UP, 2.5]])
	root.set_meta("body", body)
	return root


static func rubble(rng: RandomNumberGenerator, width_m: float) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var concrete := mat("concrete", Color(0.45, 0.44, 0.42), 0.0, 0.9)
	var rebar := mat("rebar", Color(0.35, 0.2, 0.12), 0.8, 0.5)
	for k in 9:
		var s := Vector3(rng.randf_range(0.8, 2.2), rng.randf_range(0.5, 1.6), rng.randf_range(0.8, 2.2))
		var p := Vector3(rng.randf_range(-width_m, width_m) * 0.75, s.y * 0.4, rng.randf_range(-1.6, 1.6))
		_box(body, s, p, concrete, Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0, PI), rng.randf_range(-0.5, 0.5)))
	for k in 5:
		_cyl(body, 0.05, 0.05, rng.randf_range(1.5, 3.0), Vector3(rng.randf_range(-width_m, width_m) * 0.6, 1.0, rng.randf_range(-1, 1)), Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)), rebar, 6)
	var blinks: Array = []
	for s in [-1.0, 1.0]:
		var cone_m := mat("cone", Color(1.0, 0.4, 0.05), 0.0, 0.6)
		_cyl(body, 0.06, 0.32, 0.9, Vector3(s * width_m * 0.95, 0.45, -2.2), Vector3.ZERO, cone_m, 12)
		blinks.append(_sphere(body, 0.14, Vector3(s * width_m * 0.95, 1.0, -2.2), Vector3.ONE, glow("hazard_amber", Color(1.0, 0.55, 0.05), 14.0)))
	root.set_meta("blink", blinks)
	root.set_meta("body", body)
	return root
