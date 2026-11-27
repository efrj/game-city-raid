class_name Sim
## Simulação do City Raid. Porte direto de js/logic.js.
##
## Contrato de coordenadas (o mesmo do jogo de navegador):
##   +z é para a frente. A câmera fica em z = run.pos e o nariz em pos + PLAYER_Z.
##   playerX > 0 é o lado direito da avenida; direita no controle aumenta playerX.
##   As guias ficam em playerX = ±segment.width.
## O mundo 3D (world.gd) converte (z, x) para metros; esta classe não sabe nada de 3D.

const SEG := 200.0
const DRAW := 100
const PLAYER_Z := 840.0
const PLAYER_HALF := 0.09
const SHOT_COOLDOWN := 0.14
const SHOT_EXTRA := 3400.0
const SHOT_RANGE := 36
const SHOT_MAX := 16
const FUEL_GAIN := 0.5
const MASK := 0xFFFFFFFF


# --- gerador mulberry32, com a mesma saída do JavaScript ---------------------

class Rng:
	var a: int

	func _init(seed: int) -> void:
		a = seed & MASK

	static func imul(x: int, y: int) -> int:
		x &= MASK
		y &= MASK
		var lo := x * (y & 0xFFFF)
		var hi := ((x * (y >> 16)) & 0xFFFF) << 16
		return (lo + hi) & MASK

	func next() -> float:
		a = (a + 0x6d2b79f5) & MASK
		var t := imul(a ^ (a >> 15), 1 | a)
		t = ((t + imul(t ^ (t >> 7), 61 | t)) & MASK) ^ t
		return float((t ^ (t >> 14)) & MASK) / 4294967296.0


# --- construção da fase -------------------------------------------------------

static func _make_gates(n: int, count: int) -> Array:
	var idx: Array = []
	for g in range(1, count + 1):
		var t: float = 0.9 if g == count else float(g) / (count + 0.4)
		var i := int(floor(n * t))
		i = max(i, 40)
		i = min(i, n - 8)
		while idx.has(i):
			i -= 1
		idx.append(i)
	return idx


static func _smooth(segments: Array, key: String, passes: int) -> void:
	var n := segments.size()
	for p in passes:
		var copy := PackedFloat64Array()
		copy.resize(n)
		for i in n:
			copy[i] = segments[i][key]
		for i in range(1, n - 1):
			segments[i][key] = copy[i - 1] * 0.25 + copy[i] * 0.5 + copy[i + 1] * 0.25


static func _corridor(width: float, x: float, hw: float) -> float:
	return max((x - hw) + width, width - (x + hw))


static func build_phase(stage: Dictionary) -> Dictionary:
	var rnd := Rng.new(stage["seed"])
	var n: int = stage["segments"]
	var segments: Array = []
	segments.resize(n)
	var en: Dictionary = stage["enemies"]
	var w0: float = stage["width"][0]
	var w1: float = stage["width"][1]
	var freq: float = stage["freq"]
	var hills: float = stage["hills"]
	var curve_amp: float = stage["curve"]
	var skyline: float = stage["skyline"]
	var y := 0.0
	var dy := 0.0
	var y_target := 0.0
	var c := 0.0
	var target := 0.0
	var hold := 0

	for i in n:
		if hold <= 0:
			hold = 34 + int(floor(rnd.next() * 56))
			target = (rnd.next() * 2.0 - 1.0) * curve_amp
		hold -= 1
		c += (target - c) * 0.045
		if i % 36 == 0:
			y_target = (rnd.next() * 2.0 - 1.0) * hills
		dy = (dy + (y_target - y) * 0.08) * 0.86
		y += dy
		var breathe := 0.5 + 0.5 * sin(i * freq + (int(stage["seed"]) % 9))
		var width := w0 + (w1 - w0) * breathe
		if rnd.next() < 0.035:
			width *= 0.88
		width = clampf(width, 0.56, 1.4)
		var bhL := 1500.0 + rnd.next() * skyline
		var bhR := 1500.0 + rnd.next() * skyline
		if rnd.next() < 0.07:
			bhL *= 1.65
		if rnd.next() < 0.07:
			bhR *= 1.65
		segments[i] = {
			"i": i, "z": i * SEG, "curve": c, "y": y, "width": width,
			"bhL": bhL, "bhR": bhR, "stripe": int(floor(i / 4.0)) % 2,
			"gate": false, "gateHp": 0, "gateMax": 0, "flash": 0.0, "finish": false,
		}

	_smooth(segments, "width", 2)
	_smooth(segments, "curve", 1)
	_smooth(segments, "y", 1)
	_smooth(segments, "bhL", 2)
	_smooth(segments, "bhR", 2)

	var gate_idx := _make_gates(n, stage["gates"])
	var gate_hp: int = stage["gateHp"]
	for i in n:
		var nearest := 999
		for g in gate_idx:
			nearest = min(nearest, abs(i - g))
		var s: Dictionary = segments[i]
		if nearest <= 8:
			s["curve"] *= nearest / 8.0
			s["width"] = max(s["width"], 1.02)
		if i < 26:
			s["curve"] = 0.0
			s["width"] = max(s["width"], 1.16)
			s["y"] *= i / 26.0
		if i > n - 10:
			s["curve"] = 0.0
			s["width"] = max(s["width"], 1.08)
	for g in gate_idx:
		var gs: Dictionary = segments[g]
		gs["curve"] = 0.0
		gs["gate"] = true
		gs["gateHp"] = gate_hp
		gs["gateMax"] = gate_hp
		gs["width"] = max(gs["width"], 1.06)
	var last_gate: int = gate_idx[gate_idx.size() - 1]
	for i in range(last_gate + 1, n):
		segments[i]["finish"] = true

	var sprites: Array = []
	var occupied: Array = []
	var place := func(kind: String, count: int) -> void:
		if count <= 0:
			return
		var spec: Dictionary = Stages.KINDS[kind]
		var placed := 0
		var guard := 0
		var gap := 5
		while placed < count and guard < count * 90:
			guard += 1
			if guard == count * 40:
				gap = 3
			var index := 30 + int(floor(rnd.next() * (n - 48)))
			# freeAt
			var free := index >= 30 and index <= n - 16
			if free:
				for o in occupied:
					if abs(o - index) < gap:
						free = false
						break
			if free:
				for g in gate_idx:
					if abs(g - index) < 7:
						free = false
						break
			if not free:
				continue
			var seg: Dictionary = segments[index]
			var hw: float = spec["hw"]
			var x := 0.0
			if kind == "rubble":
				if seg["width"] < 0.72:
					continue
				hw = min(spec["hw"], seg["width"] * 0.28)
				var side := -1.0 if rnd.next() < 0.5 else 1.0
				x = side * seg["width"] * 0.36
				if _corridor(seg["width"], x, hw) < 0.32:
					continue
			elif kind == "fuel":
				x = (rnd.next() * 2.0 - 1.0) * min(0.2, seg["width"] * 0.25)
				if abs(x) + hw > seg["width"] - 0.06:
					x = 0.0
			else:
				var span: float = max(0.05, seg["width"] - hw - 0.1)
				x = (rnd.next() * 2.0 - 1.0) * span
			var hp: int = spec["hp"]
			var points: int = spec["points"]
			if kind == "car":
				hp = stage["carHp"]
				if hp >= 3:
					points = 180
			sprites.append({
				"id": sprites.size() + 1, "kind": kind,
				"z": seg["z"] + SEG * 0.5, "pz": seg["z"] + SEG * 0.5, "x": x, "hw": hw,
				"hp": hp, "maxHp": hp, "points": points,
				"vz": spec["vz"], "speedX": spec["speedX"],
				"dir": -1.0 if rnd.next() < 0.5 else 1.0,
				"phase": rnd.next() * 6.283,
				"alive": true, "awake": false, "flash": 0.0,
				"fuel": spec.get("fuel", false), "used": false,
			})
			occupied.append(index)
			placed += 1

	place.call("fuel", en["fuel"])
	place.call("rubble", en["rubble"])
	place.call("heli", en["heli"])
	place.call("car", en["car"])
	place.call("drone", en["drone"])
	place.call("jet", en["jet"])

	return {
		"segments": segments, "sprites": sprites, "gates": gate_idx,
		"lastGate": last_gate, "lengthZ": n * SEG,
	}


# --- partida ------------------------------------------------------------------

static func load_phase(run: Dictionary, index: int) -> void:
	var stage: Dictionary = Stages.STAGES[index]
	run["phase"] = index
	run["world"] = build_phase(stage)
	run["pos"] = 0.0
	run["playerX"] = 0.0
	run["speed"] = float(stage["minSpeed"])
	run["fuel"] = 1.0
	run["invuln"] = 0.0
	run["fireCd"] = 0.0
	run["shots"] = []
	run["checkpoint"] = 0.0
	run["mode"] = "brief"
	run["clearT"] = 0.0
	run["crashT"] = 0.0
	run["why"] = ""
	run["warnGate"] = false
	run["clearBonus"] = 0


static func create_run(phase_index := 0) -> Dictionary:
	var run := {"score": 0, "lives": 3, "time": 0.0, "nextLife": 20000}
	load_phase(run, phase_index)
	return run


static func engage(run: Dictionary) -> void:
	if run["mode"] == "brief":
		run["mode"] = "play"
		run["invuln"] = max(run["invuln"], 1.35)
		run["speed"] = float(stage_of(run)["minSpeed"])


static func stage_of(run: Dictionary) -> Dictionary:
	return Stages.STAGES[run["phase"]]


static func segment_index(run: Dictionary, z: float) -> int:
	var segs: Array = run["world"]["segments"]
	return clampi(int(floor(z / SEG)), 0, segs.size() - 1)


static func segment_at(run: Dictionary, z: float) -> Dictionary:
	return run["world"]["segments"][segment_index(run, z)]


static func _grant(run: Dictionary, events: Array, pts: int, x: float, z: float) -> void:
	if pts <= 0:
		return
	run["score"] += pts
	if pts >= 40:
		events.append({"t": "score", "n": pts, "x": x, "z": z})
	while run["score"] >= run["nextLife"]:
		run["lives"] = min(9, run["lives"] + 1)
		run["nextLife"] += 30000
		events.append({"t": "life"})


static func _crash(run: Dictionary, events: Array, why: String) -> Array:
	if run["mode"] != "play":
		return events
	run["lives"] -= 1
	run["mode"] = "crash"
	run["crashT"] = 1.6
	run["why"] = why
	run["shots"] = []
	var nose: float = run["pos"] + PLAYER_Z
	for sp in run["world"]["sprites"]:
		if not sp["alive"] or sp["fuel"]:
			continue
		if abs(sp["z"] - nose) < SEG * 2.5 and abs(sp["x"] - run["playerX"]) < sp["hw"] + 0.35:
			sp["alive"] = false
	events.append({"t": "crash", "why": why, "x": run["playerX"], "z": nose})
	return events


static func _respawn(run: Dictionary) -> void:
	var why: String = run["why"]
	run["mode"] = "play"
	run["pos"] = run["checkpoint"]
	run["playerX"] = 0.0
	run["speed"] = float(stage_of(run)["minSpeed"])
	run["fuel"] = max(run["fuel"], 0.8 if why == "fuel" else 0.7)
	run["invuln"] = 2.4
	run["fireCd"] = 0.0
	run["shots"] = []
	run["why"] = ""


static func _min_width_between(run: Dictionary, z0: float, z1: float) -> float:
	var segs: Array = run["world"]["segments"]
	var a := clampi(int(floor(min(z0, z1) / SEG)), 0, segs.size() - 1)
	var b := clampi(int(floor(max(z0, z1) / SEG)), 0, segs.size() - 1)
	var w: float = segs[a]["width"]
	for i in range(a, b + 1):
		w = min(w, segs[i]["width"])
	return w


## Avança a simulação. input = {x: -1..1, accel: -1..1, fire: bool}.
## Devolve eventos: shot, spark, explode, score, life, crash, fuel, clear, respawn, phase.
static func step(run: Dictionary, input: Dictionary, dt: float) -> Array:
	var events: Array = []
	dt = clampf(dt, 0.0, 0.05)
	if dt == 0.0:
		return events

	if run["mode"] == "crash":
		run["time"] += dt
		run["crashT"] -= dt
		if run["crashT"] <= 0.0:
			if run["lives"] <= 0:
				run["mode"] = "over"
				events.append({"t": "over"})
			else:
				_respawn(run)
				events.append({"t": "respawn"})
		return events
	if run["mode"] == "clear":
		run["time"] += dt
		run["clearT"] -= dt
		if run["clearT"] <= 0.0:
			if run["phase"] + 1 >= Stages.STAGES.size():
				run["mode"] = "win"
				events.append({"t": "win"})
			else:
				load_phase(run, run["phase"] + 1)
				events.append({"t": "phase"})
		return events
	if run["mode"] != "play":
		return events

	run["time"] += dt
	var stage := stage_of(run)
	var segs: Array = run["world"]["segments"]
	var sprites: Array = run["world"]["sprites"]
	var ix := clampf(input.get("x", 0.0), -1.0, 1.0)
	var ia := clampf(input.get("accel", 0.0), -1.0, 1.0)
	var max_speed: float = stage["maxSpeed"]

	if ia > 0.0:
		run["speed"] += stage["thrust"] * dt * ia
	elif ia < 0.0:
		run["speed"] += stage["brake"] * dt * ia
	else:
		run["speed"] += (stage["cruise"] - run["speed"]) * 0.55 * dt
	run["speed"] = clampf(run["speed"], stage["minSpeed"], max_speed)

	var burn: float = stage["fuelRate"] * (0.4 + 0.6 * (run["speed"] / max_speed))
	run["fuel"] -= burn * dt
	if run["fuel"] <= 0.0:
		run["fuel"] = 0.0
		return _crash(run, events, "fuel")

	var prev_nose: float = run["pos"] + PLAYER_Z
	var seg := segment_at(run, prev_nose)
	var steer: float = 1.55 + 0.75 * (run["speed"] / max_speed)
	run["playerX"] += ix * steer * dt
	run["playerX"] -= seg["curve"] * (run["speed"] / max_speed) * 0.11 * dt
	run["playerX"] = clampf(run["playerX"], -2.2, 2.2)
	run["pos"] += run["speed"] * dt
	var new_nose: float = run["pos"] + PLAYER_Z
	if run["invuln"] > 0.0:
		run["invuln"] -= dt

	for s in sprites:
		if not s["alive"]:
			continue
		s["flash"] = max(0.0, s["flash"] - dt)
		s["pz"] = s["z"]
		var ahead: float = s["z"] - new_nose
		if not s["awake"] and ahead < DRAW * SEG * 0.75 and ahead > -SEG:
			s["awake"] = true
		if s["awake"] and not s["fuel"] and s["kind"] != "rubble":
			if s["speedX"] != 0.0:
				var ss := segment_at(run, s["z"])
				s["x"] += s["dir"] * s["speedX"] * dt
				var limit: float = max(0.02, ss["width"] - s["hw"] - 0.03)
				if s["x"] > limit:
					s["x"] = limit
					s["dir"] = -1.0
				elif s["x"] < -limit:
					s["x"] = -limit
					s["dir"] = 1.0
			s["z"] += s["vz"] * dt
		if s["z"] < run["pos"] - SEG * 2:
			s["alive"] = false

	for gi in run["world"]["gates"]:
		segs[gi]["flash"] = max(0.0, segs[gi]["flash"] - dt)

	run["fireCd"] = max(0.0, run["fireCd"] - dt)
	var shots: Array = run["shots"]
	if input.get("fire", false) and run["fireCd"] <= 0.0 and shots.size() < SHOT_MAX:
		shots.append({"x": run["playerX"], "z": new_nose + SEG * 0.15, "pz": new_nose, "dead": false})
		run["fireCd"] = SHOT_COOLDOWN
		events.append({"t": "shot", "x": run["playerX"], "z": new_nose})
	for sh in shots:
		sh["pz"] = sh["z"]
		sh["z"] += (run["speed"] + SHOT_EXTRA) * dt
	for sh in shots:
		if sh["dead"]:
			continue
		var lo: float = min(sh["pz"], sh["z"]) - 24.0
		var hi: float = max(sh["pz"], sh["z"]) + 24.0
		var best = null
		var best_g = null
		for s in sprites:
			if not s["alive"] or s["fuel"]:
				continue
			if s["z"] < lo or s["z"] > hi:
				continue
			if abs(sh["x"] - s["x"]) > s["hw"] + 0.07:
				continue
			if best == null or s["z"] < best["z"]:
				best = s
		for gi in run["world"]["gates"]:
			var gate: Dictionary = segs[gi]
			if gate["gateHp"] <= 0:
				continue
			if gate["z"] < lo or gate["z"] > hi:
				continue
			if abs(sh["x"]) > gate["width"]:
				continue
			if best_g == null or gate["z"] < best_g["z"]:
				best_g = gate
		var use_sprite: bool = best != null and (best_g == null or best["z"] <= best_g["z"])
		if use_sprite:
			best["hp"] -= 1
			best["flash"] = 0.08
			sh["dead"] = true
			events.append({"t": "spark", "x": best["x"], "z": best["z"], "id": best["id"]})
			if best["hp"] <= 0:
				best["alive"] = false
				_grant(run, events, best["points"], best["x"], best["z"])
				events.append({"t": "explode", "x": best["x"], "z": best["z"], "kind": best["kind"], "id": best["id"]})
		elif best_g != null:
			best_g["gateHp"] -= 1
			best_g["flash"] = 0.08
			sh["dead"] = true
			events.append({"t": "spark", "x": sh["x"], "z": best_g["z"], "gate": best_g["i"]})
			if best_g["gateHp"] <= 0:
				_grant(run, events, 500, 0.0, best_g["z"])
				events.append({"t": "explode", "x": 0.0, "z": best_g["z"], "kind": "gate", "gate": best_g["i"]})
			else:
				_grant(run, events, 20, sh["x"], best_g["z"])
	var kept: Array = []
	for sh in shots:
		if sh["dead"]:
			continue
		if sh["z"] - new_nose > SEG * SHOT_RANGE:
			continue
		if sh["z"] > run["world"]["lengthZ"] + SEG:
			continue
		kept.append(sh)
	run["shots"] = kept

	var width_here := _min_width_between(run, prev_nose, new_nose)
	if run["invuln"] > 0.0:
		var lim: float = max(0.12, width_here - PLAYER_HALF - 0.02)
		run["playerX"] = clampf(run["playerX"], -lim, lim)
	elif abs(run["playerX"]) + PLAYER_HALF > width_here:
		return _crash(run, events, "wall")

	if run["invuln"] <= 0.0:
		for gi in run["world"]["gates"]:
			var gate: Dictionary = segs[gi]
			if gate["gateHp"] > 0 and prev_nose < gate["z"] and new_nose + 16.0 >= gate["z"]:
				return _crash(run, events, "gate")

	for s in sprites:
		if not s["alive"]:
			continue
		var sz0: float = s["pz"]
		var z_hit: bool = abs(s["z"] - new_nose) < SEG * 0.55 or \
			(max(min(prev_nose, new_nose), min(sz0, s["z"])) <= min(max(prev_nose, new_nose), max(sz0, s["z"])) + 40.0)
		if not z_hit:
			continue
		if abs(s["z"] - new_nose) > SEG * 0.85 and abs(sz0 - prev_nose) > SEG * 0.85:
			var cross: bool = not (new_nose < min(sz0, s["z"]) - 30.0 or prev_nose > max(sz0, s["z"]) + 30.0)
			if not cross and abs(s["z"] - new_nose) > SEG * 0.55:
				continue
		if abs(run["playerX"] - s["x"]) >= PLAYER_HALF + s["hw"]:
			continue
		if s["fuel"]:
			if not s["used"]:
				s["used"] = true
				s["alive"] = false
				run["fuel"] = min(1.0, run["fuel"] + FUEL_GAIN)
				events.append({"t": "fuel", "x": s["x"], "z": s["z"], "id": s["id"]})
		elif run["invuln"] <= 0.0:
			return _crash(run, events, "hit")

	run["warnGate"] = false
	for gi in run["world"]["gates"]:
		var gate: Dictionary = segs[gi]
		var dz: float = gate["z"] - new_nose
		if gate["gateHp"] > 0 and dz > 0.0 and dz < SEG * 18:
			run["warnGate"] = true

	var length: float = run["world"]["lengthZ"]
	for mark in [0.16, 0.44, 0.72]:
		var mz: float = length * mark
		if run["checkpoint"] >= mz:
			continue
		if new_nose < mz + length * 0.04:
			continue
		var blocked := false
		for gi in run["world"]["gates"]:
			var gate: Dictionary = segs[gi]
			if gate["gateHp"] > 0 and abs(gate["z"] - mz) < SEG * 12:
				blocked = true
		if not blocked:
			run["checkpoint"] = mz
			events.append({"t": "checkpoint"})

	var last_z: float = segs[run["world"]["lastGate"]]["z"]
	if new_nose >= last_z + SEG * 8:
		var open := true
		for gi in run["world"]["gates"]:
			if segs[gi]["gateHp"] > 0:
				open = false
		if open:
			var bonus: int = 1000 * (run["phase"] + 1)
			run["clearBonus"] = bonus
			run["mode"] = "clear"
			run["clearT"] = 3.2
			_grant(run, events, bonus, 0.0, new_nose)
			events.append({"t": "clear", "n": bonus})

	return events


# --- piloto automático (testes e tela de título) ----------------------------

static func bot_input(run: Dictionary) -> Dictionary:
	var nose: float = run["pos"] + PLAYER_Z
	var seg := segment_at(run, nose)
	var W: float = max(0.2, seg["width"] - 0.14)
	var ahead: Array = []
	for s in run["world"]["sprites"]:
		if s["alive"] and not s["fuel"] and s["z"] > nose - 80.0 and s["z"] < nose + 1200.0:
			ahead.append(s)
	var best_aim := 0.0
	var best_cost := 1e9
	var samples := 9
	for i in samples:
		var aim := -W + (2.0 * W) * (float(i) / (samples - 1))
		var cost: float = abs(aim) * 0.08 + abs(aim - run["playerX"]) * 0.12
		for s in ahead:
			var dist: float = abs(aim - s["x"])
			var need: float = PLAYER_HALF + s["hw"] + 0.06
			if dist < need:
				var urgency: float = 1.0 - min(1.0, max(0.0, s["z"] - nose) / 1200.0)
				cost += (need - dist + 0.25) * (3.0 + urgency * 10.0)
		if cost < best_cost:
			best_cost = cost
			best_aim = aim
	if run["fuel"] < 0.48:
		var fuels: Array = []
		for f in run["world"]["sprites"]:
			if f["alive"] and f["fuel"] and f["z"] > nose and f["z"] < nose + 2400.0:
				fuels.append(f)
		fuels.sort_custom(func(a, b): return a["z"] < b["z"])
		var nearest_threat := 1e9
		for s in ahead:
			nearest_threat = min(nearest_threat, s["z"])
		if fuels.size() > 0 and fuels[0]["z"] < nearest_threat:
			best_aim = clampf(fuels[0]["x"], -W, W)
	var x := 0.0
	if best_aim > run["playerX"] + 0.035:
		x = 1.0
	elif best_aim < run["playerX"] - 0.035:
		x = -1.0
	return {"x": x, "accel": 0.0, "fire": true}
