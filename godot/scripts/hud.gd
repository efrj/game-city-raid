class_name Hud
extends Control
## Interface desenhada à mão: HUD de voo, título, briefing, pausa e telas finais.

var screen := "title"        # title, brief, play, crash, clear, over, win
var paused := false
var run: Dictionary = {}
var best := 0
var selected := 0
var t := 0.0
var toast := ""
var toast_t := 0.0
var toast_col := Color.WHITE
var speed_kmh := 0.0
var gate_dist := -1.0
var muted := false
var fade_in := 0.0

var f_logo: Font
var f_head: Font
var f_body: Font
var f_num: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var orb: FontFile = load("res://assets/fonts/Orbitron.ttf")
	f_logo = _var(orb, 900)
	f_head = _var(orb, 700)
	f_num = _var(orb, 600)
	f_body = load("res://assets/fonts/Rajdhani-Bold.ttf")


func _var(base: FontFile, weight: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
	fv.variation_opentype = {tag: weight}
	return fv


func show_toast(text: String, col := Color.WHITE) -> void:
	toast = text
	toast_t = 2.2
	toast_col = col


func _process(dt: float) -> void:
	size = get_viewport_rect().size
	t += dt
	toast_t = max(0.0, toast_t - dt)
	queue_redraw()


# --- auxiliares de desenho -----------------------------------------------------------

func _accent() -> Color:
	var st: Dictionary = Stages.STAGES[run.get("phase", selected)] if not run.is_empty() else Stages.STAGES[selected]
	return Stages.col(st, "edge")


func _panel(r: Rect2, accent: Color, alpha := 0.62) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.07, alpha)
	sb.set_corner_radius_all(14)
	sb.border_color = Color(accent, 0.55)
	sb.set_border_width_all(1)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 18
	draw_style_box(sb, r)
	# filete luminoso no topo
	draw_rect(Rect2(r.position + Vector2(18, 0), Vector2(r.size.x * 0.28, 2)), Color(accent, 0.95))


func _text(font: Font, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0, ocol := Color(0, 0, 0, 0.6)) -> void:
	if outline > 0:
		draw_string_outline(font, pos, s, align, width, size, outline, ocol)
	draw_string(font, pos, s, align, width, size, col)


func _ctext(font: Font, cy: float, s: String, size: int, col: Color, outline := 0, ocol := Color(0, 0, 0, 0.6)) -> void:
	_text(font, Vector2(0, cy), s, size, col, HORIZONTAL_ALIGNMENT_CENTER, size_x(), outline, ocol)


func _glow_text(font: Font, cy: float, s: String, size: int, col: Color, glow: Color) -> void:
	for k in [22, 14, 8]:
		_ctext(font, cy, s, size, Color(0, 0, 0, 0), k, Color(glow, 0.08))
	_ctext(font, cy, s, size, col, 3, Color(glow, 0.9))


func size_x() -> float:
	return size.x


func _pulse(speed := 3.0) -> float:
	return 0.55 + 0.45 * sin(t * speed)


func _jet_icon(c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.28, -s * 0.2), c + Vector2(s, s * 0.45), c + Vector2(s * 0.25, s * 0.35), c + Vector2(s * 0.2, s * 0.8), c + Vector2(-s * 0.2, s * 0.8), c + Vector2(-s * 0.25, s * 0.35), c + Vector2(-s, s * 0.45), c + Vector2(-s * 0.28, -s * 0.2)])
	draw_colored_polygon(pts, col)


# --- telas -----------------------------------------------------------------------------

func _draw() -> void:
	if run.is_empty() and screen != "title":
		if fade_in > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, fade_in))
		return
	match screen:
		"title":
			_draw_title()
		"brief":
			_draw_top()
			_draw_brief()
		"play", "crash", "clear":
			_draw_top()
			_draw_bottom()
			_draw_center()
		"over", "win":
			_draw_end()
	if toast_t > 0.0 and screen in ["play", "crash", "clear"]:
		var a := clampf(toast_t * 2.0, 0.0, 1.0)
		var y := size.y * 0.25 - (1.0 - clampf((2.2 - toast_t) * 6.0, 0.0, 1.0)) * 20.0
		_ctext(f_head, y, toast, 30, Color(toast_col, a), 6, Color(0, 0, 0, 0.5 * a))
	if paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.03, 0.55))
		_glow_text(f_logo, size.y * 0.45, Stages.UI["pause"], 110, Color.WHITE, _accent())
		_ctext(f_body, size.y * 0.45 + 70, "P OU ESC CONTINUA  ·  M SOM  ·  F TELA CHEIA  ·  Q VOLTA AO TÍTULO", 28, Color(1, 1, 1, 0.8))
	if muted:
		_text(f_body, Vector2(size.x - 120, size.y - 24), "SOM DESLIGADO", 20, Color(1, 1, 1, 0.5))
	if fade_in > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, fade_in))


func _draw_title() -> void:
	var w := size.x
	var h := size.y
	var acc := _accent()
	# faixa escura no topo para o logo respirar
	var grad := PackedColorArray([Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), Color(0, 0, 0, 0)])
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.42), Vector2(0, h * 0.42)]), grad)
	var grad2 := PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.75)])
	draw_polygon(PackedVector2Array([Vector2(0, h * 0.55), Vector2(w, h * 0.55), Vector2(w, h), Vector2(0, h)]), grad2)

	var ly := h * 0.25
	# logo com separação cromática
	_ctext(f_logo, ly + 4, "CITY RAID", 168, Color(1.0, 0.24, 0.54, 0.55))
	draw_set_transform(Vector2(-5, 0))
	_ctext(f_logo, ly, "CITY RAID", 168, Color(0.24, 0.88, 1.0, 0.5))
	draw_set_transform(Vector2.ZERO)
	_glow_text(f_logo, ly, "CITY RAID", 168, Color(1, 1, 1), acc)
	_ctext(f_head, ly + 58, "S O B R E   A   C I D A D E", 26, Color(1, 1, 1, 0.85))

	# cartões das fases
	var cw := minf(158.0, (w - 120.0) / 10.0 - 10.0)
	var ch := 92.0
	var gap := 10.0
	var total := cw * 10 + gap * 9
	var x0 := (w - total) * 0.5
	var y0 := h * 0.66
	for i in 10:
		var st: Dictionary = Stages.STAGES[i]
		var c := Stages.col(st, "edge")
		var r := Rect2(Vector2(x0 + i * (cw + gap), y0), Vector2(cw, ch))
		var sel := i == selected
		if sel:
			r = r.grow(6)
		var sb := StyleBoxFlat.new()
		var top := Stages.col(st, "skyTop")
		sb.bg_color = Color(top.lerp(Color.BLACK, 0.35), 0.85 if sel else 0.6)
		sb.set_corner_radius_all(10)
		sb.border_color = Color(c, 1.0 if sel else 0.35)
		sb.set_border_width_all(2 if sel else 1)
		if sel:
			sb.shadow_color = Color(c, 0.45)
			sb.shadow_size = 16
		draw_style_box(sb, r)
		# faixa do horizonte do distrito
		draw_rect(Rect2(r.position + Vector2(8, r.size.y - 12), Vector2(r.size.x - 16, 4)), Color(Stages.col(st, "skyHor"), 0.9))
		_text(f_head, r.position + Vector2(12, 34), "%02d" % (i + 1), 26, Color(c, 1.0) if sel else Color(1, 1, 1, 0.75))
		_text(f_body, r.position + Vector2(12, 62), st["name"], 21 if cw > 130 else 17, Color(1, 1, 1, 0.95 if sel else 0.6))
	var st_sel: Dictionary = Stages.STAGES[selected]
	_ctext(f_body, y0 - 22, "%s  ·  %s" % [st_sel["name"], st_sel["sub"]], 26, Color(acc, 0.95))
	_ctext(f_head, y0 + ch + 74, Stages.UI["start"] if selected == 0 else "ESPAÇO PARA COMEÇAR NA FASE %d" % (selected + 1), 30, Color(1, 1, 1, _pulse(4.0)), 5, Color(0, 0, 0, 0.6))
	_ctext(f_body, y0 + ch + 112, Stages.UI["practice"], 22, Color(1, 1, 1, 0.6))
	_text(f_body, Vector2(40, h - 30), "SETAS / WASD PILOTAM  ·  ESPAÇO ATIRA  ·  CIMA ACELERA  ·  BAIXO FREIA  ·  P PAUSA  ·  M SOM  ·  F TELA CHEIA", 21, Color(1, 1, 1, 0.55))
	_text(f_head, Vector2(0, h - 30), "%s  %07d" % [Stages.UI["best"], best], 22, Color(acc, 0.95), HORIZONTAL_ALIGNMENT_RIGHT, w - 40)


func _draw_top() -> void:
	var w := size.x
	var acc := _accent()
	var st: Dictionary = Stages.STAGES[run["phase"]]
	# pontos
	_panel(Rect2(28, 24, 330, 104), acc)
	_text(f_body, Vector2(48, 54), Stages.UI["points"], 20, Color(1, 1, 1, 0.6))
	_text(f_num, Vector2(48, 98), "%07d" % run["score"], 40, Color.WHITE)
	for i in mini(run["lives"], 9):
		_jet_icon(Vector2(250 + (i % 5) * 22, 52 + (i / 5) * 26), 9.0, Color(acc, 0.95))
	# fase
	_panel(Rect2(w - 358, 24, 330, 104), acc)
	_text(f_body, Vector2(w - 338, 54), "%s %02d / 10" % [Stages.UI["phase"], run["phase"] + 1], 20, Color(1, 1, 1, 0.6))
	_text(f_head, Vector2(w - 338, 96), st["name"], 34, Color(acc, 1.0))
	_text(f_body, Vector2(0, 54), "%s %07d" % [Stages.UI["best"], max(best, run["score"])], 18, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, w - 48)
	# barra de progresso com barricadas e postos
	var world: Dictionary = run["world"]
	var length: float = world["lengthZ"]
	var bw := minf(720.0, w - 820.0)
	var bx := (w - bw) * 0.5
	var by := 46.0
	draw_rect(Rect2(bx, by, bw, 4), Color(1, 1, 1, 0.18))
	var prog := clampf((run["pos"] + Sim.PLAYER_Z) / length, 0.0, 1.0)
	draw_rect(Rect2(bx, by, bw * prog, 4), Color(acc, 0.9))
	for m in [0.16, 0.44, 0.72]:
		var mx: float = bx + bw * m
		var reached: bool = run["checkpoint"] >= length * m - 1.0
		draw_rect(Rect2(mx - 1, by - 5, 2, 14), Color(0.4, 1.0, 0.6, 0.9) if reached else Color(1, 1, 1, 0.35))
	for gi in world["gates"]:
		var seg: Dictionary = world["segments"][gi]
		var gx: float = bx + bw * (seg["z"] / length)
		var alive: bool = seg["gateHp"] > 0
		var gc := Color(1.0, 0.3, 0.15) if alive else Color(1, 1, 1, 0.35)
		draw_colored_polygon(PackedVector2Array([Vector2(gx, by - 8), Vector2(gx + 7, by + 2), Vector2(gx, by + 12), Vector2(gx - 7, by + 2)]), gc)
	var px := bx + bw * prog
	draw_colored_polygon(PackedVector2Array([Vector2(px, by + 8), Vector2(px + 8, by + 22), Vector2(px - 8, by + 22)]), Color.WHITE)
	_text(f_body, Vector2(bx, by + 44), st["sub"], 20, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, bw)


func _draw_bottom() -> void:
	var w := size.x
	var h := size.y
	var acc := _accent()
	# combustível
	var fuel: float = run["fuel"]
	var low := fuel < 0.25
	var fw := 520.0
	var fx := (w - fw) * 0.5
	var fy := h - 92.0
	_panel(Rect2(fx - 24, fy - 44, fw + 48, 104), Color(1, 0.25, 0.2) if low else acc)
	_text(f_body, Vector2(fx, fy - 14), Stages.UI["fuel"], 20, Color(1, 1, 1, 0.65))
	_text(f_num, Vector2(fx, fy - 12), "%d%%" % roundi(fuel * 100.0), 22, Color(1, 0.35, 0.3) if low else Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, fw)
	var n := 24
	var cell := fw / n
	for i in n:
		var f0 := float(i) / n
		var on := f0 < fuel
		var c := Color(0.25, 1.0, 0.55).lerp(Color(1.0, 0.85, 0.2), clampf(1.0 - f0 * 2.0, 0.0, 1.0))
		if f0 < 0.25:
			c = Color(1.0, 0.3, 0.2)
		if not on:
			c = Color(1, 1, 1, 0.1)
		elif low:
			c = Color(c, _pulse(10.0))
		var x := fx + i * cell
		draw_colored_polygon(PackedVector2Array([Vector2(x + 6, fy), Vector2(x + cell - 1, fy), Vector2(x + cell - 6, fy + 26), Vector2(x + 1, fy + 26)]), c)
	# velocidade
	_panel(Rect2(28, h - 136, 270, 104), acc)
	_text(f_body, Vector2(48, h - 106), "VELOCIDADE", 20, Color(1, 1, 1, 0.6))
	_text(f_num, Vector2(48, h - 56), "%d" % roundi(speed_kmh), 44, Color.WHITE)
	_text(f_body, Vector2(190, h - 58), "KM/H", 22, Color(1, 1, 1, 0.6))
	var st: Dictionary = Stages.STAGES[run["phase"]]
	var sr: float = inverse_lerp(st["minSpeed"], st["maxSpeed"], run["speed"])
	draw_rect(Rect2(48, h - 46, 230, 3), Color(1, 1, 1, 0.15))
	draw_rect(Rect2(48, h - 46, 230 * sr, 3), Color(acc, 0.95))


func _draw_center() -> void:
	var h := size.y
	var mode: String = run["mode"]
	if mode == "play":
		if run["warnGate"]:
			var y := h * 0.34
			var a := _pulse(9.0)
			_ctext(f_head, y, "//  %s  //" % Stages.UI["barricade"], 40, Color(1.0, 0.35, 0.2, a), 8, Color(0, 0, 0, 0.5 * a))
			if gate_dist >= 0.0:
				_ctext(f_body, y + 40, "%d M  ·  ATIRE PARA ABRIR" % roundi(gate_dist), 26, Color(1, 1, 1, 0.85))
		elif run["fuel"] < 0.25:
			_ctext(f_head, h * 0.34, Stages.UI["low"], 38, Color(1.0, 0.3, 0.25, _pulse(10.0)), 8, Color(0, 0, 0, 0.4))
	elif mode == "crash":
		var why: String = Stages.UI["why"].get(run["why"], "")
		_glow_text(f_logo, h * 0.42, why, 84, Color(1, 0.92, 0.9), Color(1.0, 0.15, 0.1))
		var lv: int = run["lives"]
		_ctext(f_body, h * 0.42 + 56, ("%d VIDAS RESTANTES" % lv) if lv > 1 else ("ÚLTIMA VIDA" if lv == 1 else "SEM VIDAS"), 30, Color(1, 1, 1, 0.8))
	elif mode == "clear":
		var k := clampf((3.2 - run["clearT"]) * 3.0, 0.0, 1.0)
		_glow_text(f_logo, h * 0.4, Stages.UI["clear"], int(lerpf(60.0, 92.0, k)), Color.WHITE, _accent())
		_ctext(f_num, h * 0.4 + 70, "BÔNUS  +%d" % run["clearBonus"], 40, Color(1.0, 0.85, 0.4, k))


func _draw_brief() -> void:
	var w := size.x
	var h := size.y
	var st: Dictionary = Stages.STAGES[run["phase"]]
	var acc := Stages.col(st, "edge")
	var pw := 640.0
	var r := Rect2(w - pw - 64, h * 0.22, pw, 560)
	_panel(r, acc, 0.7)
	var x := r.position.x + 44
	var y := r.position.y
	_text(f_body, Vector2(x, y + 58), "%s %02d DE 10" % [Stages.UI["phase"], run["phase"] + 1], 26, Color(1, 1, 1, 0.6))
	_text(f_logo, Vector2(x, y + 140), st["name"], 72, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(acc, 0.25))
	_text(f_head, Vector2(x, y + 184), st["sub"], 24, acc)
	draw_rect(Rect2(x, y + 210, pw - 88, 1), Color(1, 1, 1, 0.2))
	var ty := y + 262
	for tip in st["tip"]:
		draw_colored_polygon(PackedVector2Array([Vector2(x, ty - 18), Vector2(x + 12, ty - 10), Vector2(x, ty - 2)]), acc)
		_text(f_body, Vector2(x + 26, ty), tip, 32, Color.WHITE)
		ty += 46
	# números da fase
	var stats := [
		["BARRICADAS", "%d × %d" % [st["gates"], st["gateHp"]]],
		["AVENIDA", "%.1f KM" % (st["segments"] * World.SEG_M / 1000.0)],
		["CRUZEIRO", "%d KM/H" % roundi(st["cruise"] * World.SEG_M / Sim.SEG * 3.6)],
	]
	var sx := x
	for s in stats:
		_text(f_body, Vector2(sx, y + 410), s[0], 20, Color(1, 1, 1, 0.55))
		_text(f_num, Vector2(sx, y + 446), s[1], 28, Color.WHITE)
		sx += (pw - 88) / 3.0
	_text(f_head, Vector2(x, y + 520), Stages.UI["go"], 28, Color(acc, _pulse(4.0)))


func _draw_end() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0.02, 0.45))
	var win := screen == "win"
	var acc := Color(1.0, 0.8, 0.3) if win else Color(1.0, 0.2, 0.15)
	_glow_text(f_logo, h * 0.36, Stages.UI["win1"] if win else Stages.UI["over"], 128, Color.WHITE, acc)
	if win:
		_ctext(f_head, h * 0.36 + 64, Stages.UI["win2"], 30, Color(1, 1, 1, 0.9))
	var score: int = run.get("score", 0)
	_ctext(f_body, h * 0.56, Stages.UI["points"], 26, Color(1, 1, 1, 0.6))
	_ctext(f_num, h * 0.56 + 64, "%07d" % score, 64, Color.WHITE)
	var record := score >= best and score > 0
	_ctext(f_head, h * 0.56 + 116, "NOVO RECORDE!" if record else "%s %07d" % [Stages.UI["best"], best], 28, Color(acc, _pulse(5.0) if record else 0.8))
	_ctext(f_head, h * 0.86, Stages.UI["again"], 28, Color(1, 1, 1, _pulse(4.0)))
