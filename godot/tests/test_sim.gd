extends SceneTree
## Roda com: Godot --headless --path godot --script res://tests/test_sim.gd

var failures := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FALHOU: ", msg)

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	# mesmo mapa que o JS
	var w := Sim.build_phase(Stages.STAGES[0])
	var sig := ""
	for i in 5:
		var s: Dictionary = w["sprites"][i]
		sig += "%s:%d:%d " % [s["kind"], int(s["z"]), roundi(s["x"] * 1000)]
	print("assinatura fase 1: ", sig)
	print("rng: ", Sim.Rng.new(4097).next())

	for st in Stages.STAGES:
		var world := Sim.build_phase(st)
		check(world["segments"].size() == st["segments"], "segmentos " + st["name"])
		check(world["gates"].size() == st["gates"], "barricadas " + st["name"])
		var fuels := 0
		for s in world["sprites"]:
			var seg: Dictionary = world["segments"][int(s["z"] / Sim.SEG)]
			if s["kind"] != "rubble":
				check(abs(s["x"]) + s["hw"] <= seg["width"] + 0.02, "dentro " + st["name"])
			if s["fuel"]:
				fuels += 1
		check(fuels >= st["enemies"]["fuel"], "tanques " + st["name"])

	var run := Sim.create_run()
	Sim.engage(run)
	for i in 30:
		Sim.step(run, {"x": 1.0}, 1.0 / 60.0)
	check(run["mode"] == "play" and run["playerX"] > 0.4, "direita aumenta playerX")

	run = Sim.create_run()
	Sim.engage(run)
	run["invuln"] = 0.0
	run["playerX"] = 3.0
	Sim.step(run, {}, 1.0 / 60.0)
	check(run["mode"] == "crash" and run["lives"] == 2 and run["why"] == "wall", "sair da avenida derruba")

	# piloto automático passa as 10 fases
	run = Sim.create_run()
	Sim.engage(run)
	var guard := 0
	var seen := {}
	while run["mode"] != "win" and run["mode"] != "over" and guard < 200000:
		guard += 1
		if run["mode"] == "brief":
			Sim.engage(run)
		if run["mode"] == "play":
			Sim.step(run, Sim.bot_input(run), 1.0 / 60.0)
		else:
			Sim.step(run, {}, 1.0 / 60.0)
		if run["mode"] == "play" and not seen.has(run["phase"]):
			seen[run["phase"]] = true
			print("fase %d pontos %d vidas %d t %.1f" % [run["phase"] + 1, run["score"], run["lives"], run["time"]])
	check(run["mode"] == "win", "bot venceu (mode=%s fase=%d why=%s)" % [run["mode"], run["phase"] + 1, run["why"]])
	print("tempo de parede: %d ms" % (Time.get_ticks_msec() - t0))
	print("OK" if failures == 0 else "%d FALHAS" % failures)
	quit(1 if failures else 0)
