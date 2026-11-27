extends Node3D
## Laço do jogo: entrada, estados, câmera e a ponte entre a simulação e a cena 3D.

const ALT := 2.9                  # altitude de voo do jato, em metros
const SAVE := "user://cityraid.cfg"
const WEATHER := {2: "ash", 4: "rain", 7: "rain", 9: "embers"}
const SUBSTEP := 1.0 / 120.0

var stage_root: Node3D
var world: World
var fx: Fx
var audio: GameAudio
var hud: Hud
var post: ColorRect
var cam: Camera3D
var jet: Node3D
var jet_body: Node3D
var flames: Array = []
var exhausts: Array = []
var speed_lines: GPUParticles3D
var weather: GPUParticles3D
var tracers: Array = []
var flash_mat: ShaderMaterial
var engine_light: OmniLight3D

var screen := "title"             # title | game
var run: Dictionary = {}
var paused := false
var best := 0
var selected := 0
var pending_select := -1.0
var t := 0.0
var steer_vis := 0.0
var accel_vis := 0.0
var shake := 0.0
var damage := 0.0
var clear_fly := 0.0
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var cam_snap := true
var cam_x := 0.0
var cam_blend := 0.0
var cam_h := 6.0
var fov := 70.0
var prev_mode := ""
var warn_prev := false
var low_beep := 0.0
var sprite_nodes := {}
var shot_side := 1.0
var busy := false
var muted := false
# captura automática: godot --path godot -- --shot=arquivo.png --phase=4 --at=6 [--mode=title|brief|play]
var shot_args := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	_load_save()

	stage_root = Node3D.new()
	stage_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(stage_root)

	audio = GameAudio.new()
	add_child(audio)
	audio.set_muted(muted)

	fx = Fx.new()
	stage_root.add_child(fx)

	cam = Camera3D.new()
	cam.fov = fov
	cam.near = 0.3
	cam.far = 2400.0
	stage_root.add_child(cam)
	cam.make_current()
	speed_lines = fx.speed_lines(cam)

	flash_mat = ShaderMaterial.new()
	flash_mat.shader = load("res://shaders/flash.gdshader")

	jet = Models.player_jet()
	stage_root.add_child(jet)
	jet_body = jet.get_meta("body")
	flames = jet.get_meta("flames")
	engine_light = jet.get_meta("engine_light")

	var tracer_mat := ShaderMaterial.new()
	tracer_mat.shader = load("res://shaders/glow.gdshader")
	tracer_mat.set_shader_parameter("color", Color(0.45, 0.95, 1.0, 1.0))
	tracer_mat.set_shader_parameter("energy", 9.0)
	for i in Sim.SHOT_MAX:
		var mi := MeshInstance3D.new()
		var c := CapsuleMesh.new()
		c.radius = 0.11
		c.height = 4.5
		mi.mesh = c
		mi.material_override = tracer_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		stage_root.add_child(mi)
		tracers.append(mi)

	var post_layer := CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/post.gdshader")
	post.material = pm
	post_layer.add_child(post)

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 2
	add_child(hud_layer)
	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	hud_layer.add_child(hud)
	fx.font = hud.f_head
	hud.best = best
	hud.muted = muted

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			shot_args[kv[0]] = kv[1]
	if shot_args.has("shot"):
		_auto_shot()
	else:
		_start_title()


func _auto_shot() -> void:
	var mode: String = shot_args.get("mode", "play")
	selected = int(shot_args.get("phase", "1")) - 1
	if mode == "title":
		await _start_title()
	else:
		await _start_game(selected)
		if mode == "play":
			Sim.engage(run)
			cam_snap = true
			if shot_args.has("opengates"):
				for gi in run["world"]["gates"]:
					run["world"]["segments"][gi]["gateHp"] = 0
			if shot_args.has("lives"):
				run["lives"] = int(shot_args["lives"])
			if shot_args.has("skip"):
				run["pos"] = float(shot_args["skip"]) * Sim.SEG
	await get_tree().create_timer(float(shot_args.get("at", "5"))).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_args["shot"])
	print("captura salva: ", shot_args["shot"], " fps=", Engine.get_frames_per_second())
	get_tree().quit()


# --- entrada ------------------------------------------------------------------------

func _add_action(action: String, keys: Array, joy_buttons: Array = [], joy_axes: Array = []) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in joy_buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	for ax in joy_axes:
		var e := InputEventJoypadMotion.new()
		e.axis = ax[0]
		e.axis_value = ax[1]
		InputMap.action_add_event(action, e)


func _setup_input() -> void:
	_add_action("left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add_action("right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add_action("accel", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_TRIGGER_RIGHT, 1.0], [JOY_AXIS_LEFT_Y, -1.0]])
	_add_action("brake", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_TRIGGER_LEFT, 1.0], [JOY_AXIS_LEFT_Y, 1.0]])
	_add_action("fire", [KEY_SPACE, KEY_Z, KEY_K], [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER])
	_add_action("confirm", [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z, KEY_K], [JOY_BUTTON_A, JOY_BUTTON_START])
	_add_action("pause", [KEY_P, KEY_ESCAPE], [JOY_BUTTON_START])
	_add_action("mute", [KEY_M])
	_add_action("fullscreen", [KEY_F, KEY_F11])
	_add_action("quit_title", [KEY_Q], [JOY_BUTTON_BACK])


func _unhandled_input(event: InputEvent) -> void:
	if busy:
		return
	if event.is_action_pressed("fullscreen"):
		var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if event.is_action_pressed("mute"):
		muted = not muted
		audio.set_muted(muted)
		hud.muted = muted
		_save()
		return
	if screen == "title":
		_title_input(event)
		return
	var mode: String = run["mode"]
	if paused:
		if event.is_action_pressed("pause"):
			_set_paused(false)
		elif event.is_action_pressed("quit_title"):
			_set_paused(false)
			_start_title()
		return
	if event.is_action_pressed("pause") and mode in ["play", "crash", "brief"]:
		_set_paused(true)
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if mode == "brief" and (event.is_action_pressed("confirm") or click):
		Sim.engage(run)
		audio.sfx("ui", -4.0)
		cam_snap = false
		cam_blend = 1.0
		get_viewport().set_input_as_handled()
	elif mode in ["over", "win"] and (event.is_action_pressed("confirm") or click):
		_start_title()


func _title_input(event: InputEvent) -> void:
	if event.is_action_pressed("left"):
		_select((selected + 9) % 10)
	elif event.is_action_pressed("right"):
		_select((selected + 1) % 10)
	elif event.is_action_pressed("confirm") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		audio.sfx("ui")
		_start_game(selected)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k >= KEY_1 and k <= KEY_9:
			_start_game(k - KEY_1)
		elif k == KEY_0:
			_start_game(9)


func _select(i: int) -> void:
	selected = i
	hud.selected = i
	audio.sfx("ui", -8.0, 1.2)
	pending_select = 0.45


func _set_paused(on: bool) -> void:
	paused = on
	hud.paused = on
	get_tree().paused = on
	audio.music(_music_id(), on)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and shot_args.is_empty() and screen == "game" and not paused and not run.is_empty() and run["mode"] == "play":
		_set_paused(true)


func _read_input() -> Dictionary:
	var x := Input.get_axis("left", "right")
	var a := Input.get_axis("brake", "accel")
	var fire := Input.is_action_pressed("fire")
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		fire = true
		var mx := get_viewport().get_mouse_position().x / get_viewport().get_visible_rect().size.x
		if mx < 0.33:
			x = -1.0
		elif mx > 0.67:
			x = 1.0
	return {"x": x, "accel": a, "fire": fire}


# --- estados -------------------------------------------------------------------------

func _music_id() -> String:
	if screen == "title":
		return "title"
	match run.get("mode", ""):
		"over":
			return "over"
		"win":
			return "win"
	return "p%d" % run["phase"]


func _start_title() -> void:
	screen = "title"
	hud.screen = "title"
	hud.selected = selected
	run = Sim.create_run(selected)
	Sim.engage(run)
	await _rebuild()
	audio.music("title")


func _start_game(phase: int) -> void:
	screen = "game"
	selected = phase
	run = Sim.create_run(phase)
	hud.screen = "brief"
	await _rebuild()
	audio.music(_music_id())


func _rebuild() -> void:
	busy = true
	hud.fade_in = 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	if world:
		world.queue_free()
	for k in sprite_nodes:
		(sprite_nodes[k] as Node3D).queue_free()
	sprite_nodes.clear()
	if weather:
		weather.queue_free()
		weather = null
	world = World.new()
	stage_root.add_child(world)
	world.build(Sim.stage_of(run), run["world"]["segments"], run["world"]["gates"])
	_spawn_sprites()
	weather = fx.weather(cam, WEATHER.get(run["phase"], ""))
	hud.run = run
	clear_fly = 0.0
	prev_mode = run["mode"]
	cam_snap = true
	t = 0.0
	busy = false
	var tw := create_tween()
	tw.tween_property(hud, "fade_in", 0.0, 0.6)


func _spawn_sprites() -> void:
	var st := Sim.stage_of(run)
	var accent := Stages.col(st, "edge")
	var r := RandomNumberGenerator.new()
	r.seed = st["seed"]
	for s in run["world"]["sprites"]:
		var node: Node3D
		match s["kind"]:
			"heli":
				node = Models.heli(accent)
			"car":
				node = Models.car(s["maxHp"] >= 3, accent)
			"drone":
				node = Models.drone(accent)
			"jet":
				node = Models.enemy_jet()
			"fuel":
				node = Models.fuel_truck()
			_:
				node = Models.rubble(r, s["hw"] * World.HALF_W)
		node.visible = false
		var meshes: Array = []
		_collect_meshes(node, meshes)
		for m in meshes:
			(m as MeshInstance3D).material_overlay = flash_mat
		node.set_meta("meshes", meshes)
		stage_root.add_child(node)
		sprite_nodes[s["id"]] = node


func _collect_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)


# --- laço -----------------------------------------------------------------------------

func _process(dt: float) -> void:
	if busy or run.is_empty() or world == null:
		return
	if paused:
		return
	t += dt
	if pending_select >= 0.0:
		pending_select -= dt
		if pending_select < 0.0 and screen == "title" and run["phase"] != selected:
			_start_title()
			return

	var input := {}
	if screen == "title":
		input = Sim.bot_input(run)
		run["invuln"] = 1.0
		if run["mode"] != "play" or run["pos"] > run["world"]["lengthZ"] * 0.92:
			run = Sim.create_run(selected)
			Sim.engage(run)
			hud.run = run
			_reset_sprite_nodes()
	elif run["mode"] == "play":
		input = _read_input()
		if shot_args.has("shot"):
			if shot_args.has("crash"):
				input = {"x": 1.0, "fire": true}
			else:
				input = Sim.bot_input(run)
				run["invuln"] = maxf(run["invuln"], 0.5)

	var left := minf(dt, 0.1)
	var events: Array = []
	while left > 0.0:
		var h := minf(left, SUBSTEP)
		events.append_array(Sim.step(run, input, h))
		left -= h
	for e in events:
		_on_event(e)
		if busy:
			return

	_update_visuals(dt, input)
	_update_hud(dt)


func _reset_sprite_nodes() -> void:
	# a corrida de demonstração recomeça na mesma fase: os nós são reaproveitados por id
	for s in run["world"]["sprites"]:
		if not sprite_nodes.has(s["id"]):
			continue
		(sprite_nodes[s["id"]] as Node3D).visible = false
	cam_snap = true


func _sprite_pos(s: Dictionary) -> Vector3:
	return world.pos_at(s["z"], s["x"], _sprite_alt(s))


func _sprite_alt(s: Dictionary) -> float:
	match s["kind"]:
		"heli":
			return 4.2 + sin(t * 1.7 + s["phase"]) * 0.4
		"drone":
			return 3.2 + sin(t * 3.1 + s["phase"]) * 0.35
		"jet":
			return 3.4
	return 0.0


func _on_event(e: Dictionary) -> void:
	var title := screen == "title"
	match e["t"]:
		"shot":
			if not title:
				audio.sfx("shot", -6.0, randf_range(0.94, 1.06))
			var nose := world.pos_at(run["pos"] + Sim.PLAYER_Z, run["playerX"], ALT)
			fx.flash_light(nose + Vector3.UP * 0.2, 6.0, Color(0.5, 0.9, 1.0), 0.07, 10.0)
		"spark":
			var p: Vector3
			if e.has("gate"):
				p = world.pos_at(e["z"], e["x"], ALT)
			else:
				var s := _sprite_by_id(e["id"])
				p = _sprite_pos(s) + Vector3.UP * 0.8 if s else world.pos_at(e["z"], e["x"], ALT)
			fx.sparks(p)
			if not title:
				audio.sfx("hit", -4.0, randf_range(0.9, 1.15))
		"explode":
			var kind: String = e["kind"]
			if kind == "gate":
				world.destroy_gate(e["gate"])
				var gz: float = e["z"]
				for x in [-0.6, 0.0, 0.6]:
					fx.explosion(world.pos_at(gz, x, 3.0), 1.8, Color(1.0, 0.5, 0.15))
				shake = max(shake, 0.9)
				if not title:
					audio.sfx("explode", 2.0, 0.8)
					hud.show_toast("BARRICADA DESTRUÍDA", Color(1.0, 0.75, 0.3))
			else:
				var s := _sprite_by_id(e["id"])
				var p: Vector3 = _sprite_pos(s) if s else world.pos_at(e["z"], e["x"], 2.0)
				fx.explosion(p + Vector3.UP * 0.8, 1.0 if kind != "rubble" else 0.7)
				if sprite_nodes.has(e["id"]):
					(sprite_nodes[e["id"]] as Node3D).visible = false
				shake = max(shake, 0.35)
				if not title:
					audio.sfx("explode", -2.0, randf_range(0.9, 1.1))
		"score":
			if not title:
				var col := Color(1.0, 0.9, 0.5) if e["n"] < 500 else Color(1.0, 0.6, 0.3)
				fx.popup(world.pos_at(e["z"], e["x"], 6.0), "+%d" % e["n"], col, 110 if e["n"] >= 500 else 80)
		"life":
			audio.sfx("life")
			hud.show_toast("VIDA EXTRA", Color(0.4, 1.0, 0.6))
		"fuel":
			var p := world.pos_at(e["z"], e["x"], 3.0)
			fx.shockwave(p, 6.0, Color(0.3, 1.0, 0.5))
			fx.flash_light(p, 20.0, Color(0.3, 1.0, 0.5), 0.6, 25.0)
			if sprite_nodes.has(e["id"]):
				(sprite_nodes[e["id"]] as Node3D).visible = false
			if not title:
				audio.sfx("fuel")
				fx.popup(p + Vector3.UP * 3.0, "+50%", Color(0.4, 1.0, 0.6), 90)
		"crash":
			var p := jet.global_position
			fx.explosion(p, 2.2, Color(1.0, 0.45, 0.15))
			fx.explosion(p + Vector3(0, 1.5, -4), 1.2)
			jet.visible = false
			shake = 1.4
			damage = 1.0
			audio.sfx("crash", 2.0)
		"respawn":
			jet.visible = true
			cam_snap = true
			fx.shockwave(world.pos_at(run["pos"] + Sim.PLAYER_Z, 0.0, ALT), 5.0, Color(0.4, 0.9, 1.0))
		"checkpoint":
			if not title:
				hud.show_toast("POSTO DE CONTROLE", Color(0.5, 0.95, 1.0))
		"clear":
			audio.sfx("clear")
			clear_fly = 0.0
		"phase":
			hud.screen = "brief"
			await _rebuild()
			audio.music(_music_id())
		"over":
			_finish("over")
		"win":
			_finish("win")


func _finish(kind: String) -> void:
	hud.screen = kind
	var score: int = run["score"]
	if score > best:
		hud.best = best
		best = score
		_save()
	else:
		hud.best = best
	audio.music(kind)


func _sprite_by_id(id: int) -> Dictionary:
	var sprites: Array = run["world"]["sprites"]
	if id - 1 >= 0 and id - 1 < sprites.size():
		return sprites[id - 1]
	return {}


# --- visual -------------------------------------------------------------------------

func _update_visuals(dt: float, input: Dictionary) -> void:
	var st := Sim.stage_of(run)
	var mode: String = run["mode"]
	var ratio: float = clampf(run["speed"] / st["maxSpeed"], 0.0, 1.0)
	var boost: float = clampf(inverse_lerp(st["cruise"], st["maxSpeed"], run["speed"]), 0.0, 1.0)
	var k := 1.0 - exp(-dt * 7.0)
	steer_vis = lerpf(steer_vis, input.get("x", 0.0), 1.0 - exp(-dt * 6.0))
	accel_vis = lerpf(accel_vis, input.get("accel", 0.0), 1.0 - exp(-dt * 4.0))

	# jato
	var nose: float = run["pos"] + Sim.PLAYER_Z
	if mode == "clear":
		clear_fly += dt * (run["speed"] + clear_fly * 2.0)
	var jz := nose - 140.0 + clear_fly
	var jpos := world.pos_at(jz, run["playerX"], ALT + sin(t * 2.2) * 0.12 + (clear_fly * 0.002))
	var jb := world.basis_at(jz)
	jb = jb * Basis(Vector3.UP, -steer_vis * 0.12) * Basis(Vector3.RIGHT, accel_vis * 0.06 + clear_fly * 0.00004) * Basis(Vector3.BACK, -steer_vis * 0.62)
	jet.global_transform = Transform3D(jb, jpos)
	if mode in ["crash", "over"]:
		jet.visible = false
	elif mode == "play" and run["invuln"] > 0.0 and screen != "title" and not shot_args.has("shot"):
		jet.visible = sin(t * 34.0) > -0.3
	else:
		jet.visible = true
	var thrust := 0.55 + ratio * 0.5 + maxf(accel_vis, 0.0) * 0.6
	for i in flames.size():
		var f: Node3D = flames[i]
		var flick := 1.0 + sin(t * 60.0 + i) * 0.08
		f.scale = Vector3(1, thrust * flick * (1.0 if i % 2 == 0 else 0.8), 1)
	engine_light.light_energy = 1.5 + thrust * 2.5
	for ex in exhausts:
		(ex as GPUParticles3D).emitting = jet.visible

	# inimigos
	var pos: float = run["pos"]
	for s in run["world"]["sprites"]:
		var node: Node3D = sprite_nodes.get(s["id"])
		if node == null:
			continue
		var ahead: float = s["z"] - pos
		var show: bool = s["alive"] and ahead > -Sim.SEG * 2.0 and ahead < Sim.SEG * 150.0
		node.visible = show
		if not show:
			continue
		var b := world.basis_at(s["z"])
		var body: Node3D = node.get_meta("body")
		match s["kind"]:
			"heli":
				body.rotation = Vector3(-0.12, 0.0, -s["dir"] * 0.22 * (1.0 if s["awake"] else 0.0))
			"drone":
				body.rotation = Vector3(-0.1, t * 0.6, -s["dir"] * 0.3)
			"jet":
				body.rotation.z = PI * 0.0 + s["dir"] * 0.25 + sin(t * 2.0 + s["phase"]) * 0.1
		node.global_transform = Transform3D(b, _sprite_pos(s))
		if node.has_meta("spin"):
			for sp in node.get_meta("spin"):
				(sp[0] as Node3D).rotate_object_local(sp[1], sp[2] * dt)
		if node.has_meta("blink"):
			var on := fmod(t * 2.0 + s["phase"], 1.0) < 0.5
			for bl in node.get_meta("blink"):
				if bl:
					(bl as Node3D).visible = on
		var fl: float = clampf(s["flash"] / 0.08, 0.0, 1.0)
		if fl > 0.0 or node.get_meta("flashing", false):
			for m in node.get_meta("meshes"):
				(m as GeometryInstance3D).set_instance_shader_parameter("flash", fl * 0.8)
			node.set_meta("flashing", fl > 0.0)

	# barricadas
	var segs: Array = run["world"]["segments"]
	for gi in run["world"]["gates"]:
		var g: Dictionary = segs[gi]
		if g["gateHp"] > 0:
			world.update_gate(gi, g["gateHp"], g["flash"])

	# tiros
	var shots: Array = run["shots"]
	for i in tracers.size():
		var mi: MeshInstance3D = tracers[i]
		if i < shots.size():
			var sh: Dictionary = shots[i]
			if not sh.has("side"):
				sh["side"] = shot_side
				shot_side = -shot_side
			var p = world.pos_at(sh["z"], sh["x"], ALT - 0.15) + world.right_vec(sh["z"]) * sh["side"] * 0.9
			mi.global_transform = Transform3D(world.basis_at(sh["z"]) * Basis(Vector3.RIGHT, PI / 2), p)
			mi.visible = true
		else:
			mi.visible = false

	world.update_lights(pos)

	post.size = get_viewport().get_visible_rect().size
	# câmera
	var target_pos: Vector3
	var target_look: Vector3
	var target_fov := 66.0 + ratio * 8.0 + boost * 10.0
	if screen == "title":
		var sway := sin(t * 0.21)
		target_pos = world.pos_at(pos - 400.0, run["playerX"] * 0.6 + sway * 0.55, 9.0 + sin(t * 0.13) * 3.0)
		target_look = world.pos_at(nose + 1400.0, -sway * 0.3, 6.0)
		target_fov = 62.0
	elif mode == "brief":
		var ang := t * 0.28 + 0.6
		var c := world.pos_at(nose - 140.0, 0.0, ALT)
		var r := world.right_vec(nose)
		var fwd := r.cross(Vector3.UP)
		target_pos = c + (r * sin(ang) + fwd * cos(ang)) * 15.0 + Vector3.UP * (3.0 + sin(t * 0.4) * 1.0)
		target_look = c + Vector3.UP * 0.6 - r * 4.0
		target_fov = 50.0
	else:
		var kx := 1.0 - exp(-dt * 6.0)
		cam_x = lerpf(cam_x, run["playerX"] * 0.85, kx)
		cam_h = lerpf(cam_h, 5.4 - boost * 0.8 + (minf(clear_fly * 0.004, 8.0) if mode == "clear" else 0.0), kx)
		var cz := pos + 170.0
		target_pos = world.pos_at(cz, cam_x, cam_h)
		target_look = world.pos_at(nose + 1000.0, cam_x * 0.7, 1.6)
		cam_blend = maxf(0.0, cam_blend - dt * 0.9)
		if not cam_snap and mode != "clear" and cam_blend <= 0.0:
			cam_pos = target_pos
	if cam_snap:
		cam_pos = target_pos
		cam_look = target_look
		cam_snap = false
	else:
		var kp := 1.0 - exp(-dt * (2.0 if mode == "brief" or screen == "title" else lerpf(30.0, 3.0, cam_blend)))
		cam_pos = cam_pos.lerp(target_pos, kp)
		cam_look = cam_look.lerp(target_look, 1.0 - exp(-dt * 10.0))
	fov = lerpf(fov, target_fov, k * 0.5)
	cam.fov = fov
	shake = maxf(0.0, shake - dt * 1.8)
	var sh_off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * shake * 0.6
	cam.global_transform = Transform3D(Basis.looking_at(cam_look - cam_pos, Vector3.UP), cam_pos + sh_off)
	cam.rotate_object_local(Vector3.BACK, steer_vis * -0.045 if screen != "title" else 0.0)

	# partículas presas à câmera e pós-processamento
	speed_lines.amount_ratio = clampf(boost * 1.2 + (0.15 if mode == "play" else 0.0), 0.0, 1.0) if mode == "play" or screen == "title" else 0.0
	speed_lines.emitting = speed_lines.amount_ratio > 0.01
	damage = maxf(0.0, damage - dt * 1.2)
	var pm := post.material as ShaderMaterial
	pm.set_shader_parameter("speed", boost * 0.8 if mode == "play" else 0.0)
	pm.set_shader_parameter("damage", damage)

	prev_mode = mode
	audio.engine(ratio, mode == "play" and screen == "game")


func _update_hud(dt: float) -> void:
	var mode: String = run["mode"]
	if screen == "game":
		if mode in ["play", "crash", "clear"]:
			hud.screen = mode
		elif mode == "brief":
			hud.screen = "brief"
		var st := Sim.stage_of(run)
		hud.speed_kmh = run["speed"] * World.SEG_M / Sim.SEG * 3.6
		hud.gate_dist = -1.0
		var nose: float = run["pos"] + Sim.PLAYER_Z
		for gi in run["world"]["gates"]:
			var g: Dictionary = run["world"]["segments"][gi]
			if g["gateHp"] > 0 and g["z"] > nose:
				hud.gate_dist = (g["z"] - nose) / Sim.SEG * World.SEG_M
				break
		if mode == "play":
			if run["warnGate"] and not warn_prev:
				audio.sfx("warn", -2.0)
			warn_prev = run["warnGate"]
			if run["fuel"] < 0.25:
				low_beep -= dt
				if low_beep <= 0.0:
					audio.sfx("warn", -8.0, 1.3)
					low_beep = 1.1
			else:
				low_beep = 0.0
	hud.run = run


# --- gravação -------------------------------------------------------------------------

func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		best = int(cfg.get_value("game", "best", 0))
		muted = bool(cfg.get_value("game", "mute", false))


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "best", best)
	cfg.set_value("game", "mute", muted)
	cfg.save(SAVE)
