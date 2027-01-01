extends Node
# Менеджер звука (автозагрузка "Sound").
# Пять слоёв, у каждого свой плеер. Громкость слоёв каждый кадр плавно
# подтягивается к цели, которая зависит от времени суток и погоды.

const DIR := "res://assets/sounds/"
const FADE := 0.6            # как быстро громкость слоя догоняет цель (1/сек)
const SILENT_DB := -60.0     # ниже этого слой просто выключается

var master := 0.8:           # общая громкость 0..1
	set(v):
		master = clampf(v, 0.0, 1.0)
		AudioServer.set_bus_volume_db(0, linear_to_db(master) if master > 0.001 else -80.0)

var layers := {}             # имя -> {player, level, target}
var thunder: AudioStreamPlayer
var thunder_timer := 8.0

func _ready() -> void:
	for n in ["wind", "rain", "crickets", "day"]:
		var p := AudioStreamPlayer.new()
		var s := load(DIR + n + "_loop.ogg") as AudioStreamOggVorbis
		s.loop = true
		p.stream = s
		p.volume_db = SILENT_DB
		add_child(p)
		layers[n] = {"player": p, "level": 0.0, "target": 0.0}
	thunder = AudioStreamPlayer.new()
	thunder.stream = load(DIR + "thunder.ogg")
	add_child(thunder)
	var saved: float = Settings.get_value("audio", "master", 0.8)   # сохранённая громкость (или 0.8)
	master = saved

func _process(delta: float) -> void:
	_update_targets()
	var k := 1.0 - exp(-FADE * delta * 3.0)
	for n in layers:
		var l: Dictionary = layers[n]
		l.level = lerpf(l.level, l.target, k)
		var p: AudioStreamPlayer = l.player
		if l.level < 0.002:
			if p.playing:
				p.stop()
		else:
			p.volume_db = linear_to_db(l.level)
			if not p.playing:
				p.play(randf() * p.stream.get_length())
	_update_thunder(delta)

func _update_targets() -> void:
	# высота солнца: 1 в полдень, 0 на горизонте, -1 в полночь
	var sun := sin(WorldClock.time * TAU)
	var day := smoothstep(0.0, 0.35, sun)
	var night := smoothstep(0.05, -0.3, sun)
	var rain: float = Weather.rain
	var wind: float = Weather.wind
	layers.wind.target = 0.12 + 0.88 * wind
	layers.rain.target = smoothstep(0.05, 0.8, rain)
	layers.day.target = day * (1.0 - rain * 0.8) * (1.0 - wind * 0.5)
	layers.crickets.target = night * (1.0 - rain) * (1.0 - wind * 0.7) * 0.8

func _update_thunder(delta: float) -> void:
	if Weather.rain < 0.6:
		thunder_timer = maxf(thunder_timer, 8.0)
		return
	thunder_timer -= delta
	if thunder_timer <= 0.0:
		thunder.pitch_scale = randf_range(0.75, 1.1)
		thunder.volume_db = randf_range(-9.0, -2.0)
		thunder.play()
		thunder_timer = randf_range(14.0, 40.0)
