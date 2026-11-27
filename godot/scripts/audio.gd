class_name GameAudio
extends Node
## Trilhas (com troca suave), efeitos e o ronco do motor.
## Os arquivos saem de tools/render_audio.js.

const DIR := "res://assets/audio/"

var muted := false
var _music: Array[AudioStreamPlayer] = []
var _cur := 0
var _music_id := ""
var _held := false
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _streams := {}
var _engine: AudioStreamPlayer
var _music_bus := 0
var _sfx_bus := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_bus = _make_bus("Music", -3.0)
	_sfx_bus = _make_bus("Sfx", -1.0)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80.0
		add_child(p)
		_music.append(p)
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_sfx.append(p)
	_engine = AudioStreamPlayer.new()
	_engine.bus = "Sfx"
	_engine.stream = _load("sfx_engine", true)
	_engine.volume_db = -80.0
	add_child(_engine)


func _make_bus(bus_name: String, db: float) -> int:
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(idx, db)
	return idx


func _load(file: String, loop := false) -> AudioStream:
	if _streams.has(file):
		return _streams[file]
	var path := DIR + file + ".ogg"
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = loop
	_streams[file] = s
	return s


func set_muted(on: bool) -> void:
	muted = on
	AudioServer.set_bus_mute(0, on)


## id: "title", "p0".."p9", "win", "over" ou "" para silêncio. hold pausa a faixa.
func music(id: String, hold := false) -> void:
	if id != _music_id:
		_music_id = id
		var old := _music[_cur]
		_cur = 1 - _cur
		var nxt := _music[_cur]
		var tw := create_tween().set_parallel(true)
		tw.tween_property(old, "volume_db", -60.0, 0.8)
		tw.chain().tween_callback(old.stop)
		if id != "":
			var loop := id != "win" and id != "over"
			nxt.stream = _load("music_" + id, loop)
			if nxt.stream:
				nxt.volume_db = -30.0
				nxt.play()
				var tw2 := create_tween()
				tw2.tween_property(nxt, "volume_db", 0.0, 0.6)
	if hold != _held:
		_held = hold
		_music[_cur].stream_paused = hold


func sfx(file: String, db := 0.0, pitch := 1.0) -> void:
	var s := _load("sfx_" + file)
	if s == null:
		return
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## ratio 0..1 da velocidade; on = motor audível.
func engine(ratio: float, on: bool) -> void:
	if _engine.stream == null:
		return
	if on and not _engine.playing:
		_engine.play()
	var target := lerpf(-14.0, -6.0, ratio) if on else -80.0
	_engine.volume_db = lerpf(_engine.volume_db, target, 0.08)
	_engine.pitch_scale = lerpf(0.75, 1.45, ratio)
	if not on and _engine.volume_db < -60.0 and _engine.playing:
		_engine.stop()
