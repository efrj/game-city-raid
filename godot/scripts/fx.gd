class_name Fx
extends Node3D
## Efeitos de partículas e de luz.

var _soft: GradientTexture2D
var _fire_draw: QuadMesh
var _smoke_draw: QuadMesh
var _spark_draw: QuadMesh
var _debris_draw: BoxMesh
var _fire_pm: ParticleProcessMaterial
var _smoke_pm: ParticleProcessMaterial
var _spark_pm: ParticleProcessMaterial
var _debris_pm: ParticleProcessMaterial
var font: Font


func _ready() -> void:
	_soft = GradientTexture2D.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	_soft.gradient = g
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(0.5, 0.0)
	_soft.width = 64
	_soft.height = 64

	_fire_draw = QuadMesh.new()
	_fire_draw.material = _particle_mat(true, Color(3.5, 3.0, 2.6))
	_smoke_draw = QuadMesh.new()
	_smoke_draw.material = _particle_mat(false, Color(1, 1, 1))
	_spark_draw = QuadMesh.new()
	_spark_draw.size = Vector2(0.12, 0.12)
	_spark_draw.material = _particle_mat(true, Color(6, 5, 4))
	_debris_draw = BoxMesh.new()
	_debris_draw.size = Vector3(0.35, 0.25, 0.3)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.1, 0.09, 0.08)
	dm.emission_enabled = true
	dm.emission = Color(1.0, 0.4, 0.1)
	dm.emission_energy_multiplier = 3.0
	dm.vertex_color_use_as_albedo = false
	_debris_draw.material = dm

	_fire_pm = ParticleProcessMaterial.new()
	_fire_pm.direction = Vector3(0, 1, 0)
	_fire_pm.spread = 180.0
	_fire_pm.initial_velocity_min = 3.0
	_fire_pm.initial_velocity_max = 14.0
	_fire_pm.gravity = Vector3(0, 3.0, 0)
	_fire_pm.damping_min = 6.0
	_fire_pm.damping_max = 10.0
	_fire_pm.scale_min = 1.5
	_fire_pm.scale_max = 4.0
	_fire_pm.scale_curve = _curve_tex([Vector2(0, 0.4), Vector2(0.25, 1.0), Vector2(1, 1.3)])
	_fire_pm.color_ramp = _ramp([Color(1, 0.95, 0.8, 1), Color(1, 0.55, 0.12, 1), Color(0.7, 0.12, 0.03, 0.7), Color(0.1, 0.02, 0.01, 0)], [0.0, 0.2, 0.55, 1.0])
	_fire_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_fire_pm.emission_sphere_radius = 1.0
	_fire_pm.angle_min = 0
	_fire_pm.angle_max = 360

	_smoke_pm = _fire_pm.duplicate()
	_smoke_pm.initial_velocity_min = 2.0
	_smoke_pm.initial_velocity_max = 7.0
	_smoke_pm.gravity = Vector3(0, 2.5, 0)
	_smoke_pm.scale_min = 2.5
	_smoke_pm.scale_max = 5.0
	_smoke_pm.scale_curve = _curve_tex([Vector2(0, 0.5), Vector2(1, 2.2)])
	_smoke_pm.color_ramp = _ramp([Color(0.15, 0.13, 0.12, 0), Color(0.12, 0.11, 0.1, 0.75), Color(0.08, 0.08, 0.08, 0)], [0.0, 0.2, 1.0])

	_spark_pm = ParticleProcessMaterial.new()
	_spark_pm.direction = Vector3(0, 1, 0)
	_spark_pm.spread = 180.0
	_spark_pm.initial_velocity_min = 10.0
	_spark_pm.initial_velocity_max = 32.0
	_spark_pm.gravity = Vector3(0, -22, 0)
	_spark_pm.damping_min = 2.0
	_spark_pm.damping_max = 4.0
	_spark_pm.scale_min = 0.6
	_spark_pm.scale_max = 1.6
	_spark_pm.color_ramp = _ramp([Color(1, 1, 0.9, 1), Color(1, 0.6, 0.2, 1), Color(1, 0.3, 0.05, 0)], [0.0, 0.4, 1.0])

	_debris_pm = ParticleProcessMaterial.new()
	_debris_pm.direction = Vector3(0, 1, 0)
	_debris_pm.spread = 75.0
	_debris_pm.initial_velocity_min = 8.0
	_debris_pm.initial_velocity_max = 22.0
	_debris_pm.gravity = Vector3(0, -24, 0)
	_debris_pm.angular_velocity_min = -720
	_debris_pm.angular_velocity_max = 720
	_debris_pm.scale_min = 0.5
	_debris_pm.scale_max = 2.0
	_debris_pm.particle_flag_rotate_y = true


func _particle_mat(additive: bool, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft
	m.albedo_color = tint
	m.no_depth_test = false
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _ramp(cols: Array, offs: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(cols)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


func _curve_tex(pts: Array) -> CurveTexture:
	var c := Curve.new()
	c.max_value = 3.0
	for p in pts:
		c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t


func _burst(pos: Vector3, pm: ParticleProcessMaterial, mesh: Mesh, amount: int, life: float, scale := 1.0, vel := Vector3.ZERO) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var m := pm
	if scale != 1.0 or vel != Vector3.ZERO:
		m = pm.duplicate()
		m.scale_min *= scale
		m.scale_max *= scale
		m.initial_velocity_min *= sqrt(scale)
		m.initial_velocity_max *= sqrt(scale)
	p.process_material = m
	p.draw_pass_1 = mesh
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	p.randomness = 0.5
	p.local_coords = false
	p.fixed_fps = 0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)
	return p


func explosion(pos: Vector3, big := 1.0, tint := Color(1.0, 0.55, 0.2)) -> void:
	_burst(pos, _fire_pm, _fire_draw, int(48 * big), 0.9, big)
	_burst(pos, _smoke_pm, _smoke_draw, int(26 * big), 2.2, big)
	_burst(pos, _spark_pm, _spark_draw, int(60 * big), 1.1, 1.0)
	_burst(pos, _debris_pm, _debris_draw, int(14 * big), 1.6, 1.0)
	shockwave(pos, 5.0 * big, tint)
	flash_light(pos, 40.0 * big, tint, 0.55, 30.0 * big)


func sparks(pos: Vector3, tint := Color(1, 0.8, 0.5)) -> void:
	var p := _burst(pos, _spark_pm, _spark_draw, 18, 0.5, 0.7)
	flash_light(pos, 10.0, tint, 0.15, 12.0)


func shockwave(pos: Vector3, radius: float, tint: Color) -> void:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	t.rings = 48
	t.ring_segments = 6
	mi.mesh = t
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/glow.gdshader")
	m.set_shader_parameter("color", tint)
	m.set_shader_parameter("energy", 6.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(0.3, 0.12, 0.3)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.3, radius), 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): m.set_shader_parameter("energy", v), 6.0, 0.0, 0.5)
	tw.chain().tween_callback(mi.queue_free)


func flash_light(pos: Vector3, energy: float, tint: Color, dur: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = tint
	l.light_energy = energy
	l.omni_range = rng
	l.light_volumetric_fog_energy = 2.0
	add_child(l)
	l.global_position = pos
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(l.queue_free)


func popup(pos: Vector3, text: String, tint: Color, size := 96) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = size
	l.pixel_size = 0.012
	l.outline_size = 18
	l.outline_modulate = Color(0, 0, 0, 0.7)
	l.modulate = tint
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.shaded = false
	l.double_sided = true
	add_child(l)
	l.global_position = pos
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "global_position", pos + Vector3.UP * 4.0, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


## Clima que acompanha a câmera: "rain", "embers", "ash" ou "".
func weather(cam: Node3D, kind: String) -> GPUParticles3D:
	if kind == "":
		return null
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	var q := QuadMesh.new()
	var m := _particle_mat(true, Color(1, 1, 1))
	m.albedo_texture = null
	match kind:
		"rain":
			pm.emission_box_extents = Vector3(45, 18, 70)
			pm.direction = Vector3(0, -1, 0)
			pm.spread = 3.0
			pm.initial_velocity_min = 38.0
			pm.initial_velocity_max = 48.0
			pm.gravity = Vector3.ZERO
			q.size = Vector2(0.025, 1.1)
			m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			m.albedo_color = Color(0.55, 0.65, 0.8, 0.35)
			p.amount = 5000
			p.lifetime = 0.9
		"embers":
			pm.emission_box_extents = Vector3(50, 14, 80)
			pm.direction = Vector3(0, 1, 0)
			pm.spread = 40.0
			pm.initial_velocity_min = 1.0
			pm.initial_velocity_max = 4.0
			pm.gravity = Vector3(0, 0.6, 0)
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 2.0
			q.size = Vector2(0.12, 0.12)
			m.albedo_texture = _soft
			m.albedo_color = Color(4.0, 1.4, 0.4, 1.0)
			p.amount = 900
			p.lifetime = 3.0
		"ash":
			pm.emission_box_extents = Vector3(50, 16, 80)
			pm.direction = Vector3(0.3, -1, 0)
			pm.spread = 30.0
			pm.initial_velocity_min = 1.0
			pm.initial_velocity_max = 3.0
			pm.gravity = Vector3(0, -0.5, 0)
			pm.turbulence_enabled = true
			q.size = Vector2(0.09, 0.09)
			m.albedo_texture = _soft
			m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			m.albedo_color = Color(0.8, 0.75, 0.7, 0.7)
			p.amount = 1200
			p.lifetime = 3.0
	q.material = m
	p.process_material = pm
	p.draw_pass_1 = q
	p.local_coords = false
	p.fixed_fps = 0
	p.preprocess = 1.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-80, -60, -140), Vector3(160, 120, 220))
	p.position = Vector3(0, 6, -50)
	cam.add_child(p)
	return p


## Linhas de velocidade presas à câmera.
func speed_lines(cam: Node3D) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3(0, 0, 1)
	pm.emission_ring_radius = 14.0
	pm.emission_ring_inner_radius = 5.0
	pm.emission_ring_height = 40.0
	pm.direction = Vector3(0, 0, 1)
	pm.spread = 0.0
	pm.initial_velocity_min = 160.0
	pm.initial_velocity_max = 220.0
	pm.gravity = Vector3.ZERO
	pm.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)], [0.0, 0.5, 1.0])
	var b := BoxMesh.new()
	b.size = Vector3(0.02, 0.02, 7.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.8, 0.9, 1.0, 0.5)
	b.material = m
	p.process_material = pm
	p.draw_pass_1 = b
	p.amount = 140
	p.lifetime = 0.45
	p.local_coords = true
	p.fixed_fps = 0
	p.position = Vector3(0, 0, -60)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-30, -30, -80), Vector3(60, 60, 160))
	cam.add_child(p)
	return p


## Rastro quente atrás dos motores do jogador.
func exhaust(parent: Node3D, at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0, 1)
	pm.spread = 6.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 8.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.5
	pm.scale_max = 0.9
	pm.scale_curve = _curve_tex([Vector2(0, 1.0), Vector2(1, 0.1)])
	pm.color_ramp = _ramp([Color(0.6, 0.8, 1.0, 0.8), Color(1.0, 0.5, 0.2, 0.5), Color(0.3, 0.1, 0.05, 0)], [0.0, 0.3, 1.0])
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.42)
	q.material = _particle_mat(true, Color(0.9, 0.9, 1.1))
	p.process_material = pm
	p.draw_pass_1 = q
	p.amount = 260
	p.lifetime = 0.14
	p.local_coords = false
	p.fixed_fps = 0
	p.position = at
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 80))
	parent.add_child(p)
	return p
