extends CanvasLayer

const FONT_PATH := "res://fonts/PixelifySans-Regular.ttf"
const FONT_SIZE := 18
const FADE_IN := 2.0   # сколько секунд игра выходит из чёрного при запуске

var _menu: Control
var _clock_label: Label
var _weather_label: Label
var _speed_label: Label
var _speed_slider: HSlider
var _volume_label: Label
var _volume_slider: HSlider
var _toast: Label
var _toast_time := 0.0
var _fade: ColorRect
var _font: Font

func _ready():
	layer = 10
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)
	if Settings.get_value("video", "fullscreen", false):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_build_hud()
	_build_menu()
	_menu.visible = false
	_start_fade()

# чёрный экран поверх всего, который плавно исчезает при запуске
func _start_fade():
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE   # не мешает кликам
	add_child(_fade)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, FADE_IN)
	tw.tween_callback(_fade.queue_free)

func _build_hud():
	_clock_label = Label.new()
	_clock_label.position = Vector2(16.0, 12.0)
	if _font:
		_clock_label.add_theme_font_override("font", _font)
	_clock_label.add_theme_font_size_override("font_size", 24)
	_clock_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.9))
	_clock_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	_clock_label.add_theme_constant_override("shadow_offset_x", 1)
	_clock_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_clock_label)

	# короткое сообщение внизу экрана (например, "Скриншот сохранён")
	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = -48.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font:
		_toast.add_theme_font_override("font", _font)
	_toast.add_theme_font_size_override("font_size", 20)
	_toast.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	_toast.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.7))
	_toast.add_theme_constant_override("shadow_offset_x", 1)
	_toast.add_theme_constant_override("shadow_offset_y", 1)
	_toast.modulate.a = 0.0
	add_child(_toast)

func _build_menu():
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _font:
		var menu_theme := Theme.new()
		menu_theme.default_font = _font
		menu_theme.default_font_size = FONT_SIZE
		_menu.theme = menu_theme
	add_child(_menu)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(400.0, 0.0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Flower Field"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	box.add_child(_make_label("Time of day"))
	box.add_child(_make_row(
		["Dawn", "Day", "Sunset", "Night"],
		[
			func(): _set_time(0.0),
			func(): _set_time(0.25),
			func(): _set_time(0.5),
			func(): _set_time(0.75),
		]
	))

	_speed_label = _make_label("")
	box.add_child(_speed_label)
	_speed_slider = HSlider.new()
	_speed_slider.min_value = -4.0
	_speed_slider.max_value = 6.0
	_speed_slider.step = 1.0
	_speed_slider.value_changed.connect(_on_speed_changed)
	box.add_child(_speed_slider)

	_weather_label = _make_label("")
	box.add_child(_weather_label)
	box.add_child(_make_row(
		["Clear", "Cloudy", "Rain", "Fog"],
		[
			func(): Weather._set_state(Weather.State.CLEAR),
			func(): Weather._set_state(Weather.State.CLOUDY),
			func(): Weather._set_state(Weather.State.RAIN),
			func(): Weather._set_state(Weather.State.FOG),
		]
	))

	_volume_label = _make_label("")
	box.add_child(_volume_label)
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 100.0
	_volume_slider.step = 5.0
	_volume_slider.value_changed.connect(_on_volume_changed)
	box.add_child(_volume_slider)

	var fs := CheckButton.new()
	fs.text = "Fullscreen"
	fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.toggled.connect(_on_fullscreen)
	box.add_child(fs)

	box.add_child(_make_row(
		["Screenshot", "Resume", "Quit"],
		[
			func(): _take_screenshot(),
			func(): _close_menu(),
			func(): _quit(),
		]
	))

	var hint := _make_label("Esc: menu   Space: pause   Up/Down: speed\nW: weather   F12: screenshot")
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.5))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)

func _make_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l

func _make_row(names: Array, actions: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(actions[i])
		row.add_child(b)
	return row

func _set_time(t: float):
	WorldClock.days = floorf(WorldClock.days) + t

func _on_speed_changed(v: float):
	WorldClock.speed = pow(2.0, v)

func _on_volume_changed(v: float):
	Sound.master = v / 100.0

func _close_menu():
	_menu.visible = false
	_save_settings()

func _quit():
	_save_settings()
	get_tree().quit()

func _save_settings():
	Settings.set_value("audio", "master", Sound.master)
	Settings.set_value("video", "fullscreen", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)

# закрытие окна крестиком тоже сохраняет настройки
func _notification(what: int):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_settings()

func _show_toast(text: String):
	_toast.text = text
	_toast_time = 3.0

func _take_screenshot():
	# прячем интерфейс на один кадр, чтобы в кадр попала только сцена
	visible = false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	visible = true
	var dir: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if dir == "":
		dir = "user://"
	dir = dir.path_join("FlowerField")
	DirAccess.make_dir_recursive_absolute(dir)
	var t: Dictionary = Time.get_datetime_dict_from_system()
	var path: String = dir.path_join("flower_field_%04d-%02d-%02d_%02d-%02d-%02d.png" % [t.year, t.month, t.day, t.hour, t.minute, t.second])
	if img.save_png(path) == OK:
		_show_toast("Screenshot saved: Pictures/FlowerField")
	else:
		_show_toast("Could not save the screenshot")

func _on_fullscreen(on: bool):
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if _menu.visible:
				_close_menu()
			else:
				_menu.visible = true
		elif event.keycode == KEY_F12:
			_take_screenshot()

func _process(delta: float):
	var hours: float = fmod(WorldClock.time * 24.0 + 6.0, 24.0)
	var h: int = int(hours)
	var m: int = int((hours - h) * 60.0)
	var day: int = int(WorldClock.days) + 1
	var txt: String = "%02d:%02d   Day %d" % [h, m, day]
	if WorldClock.paused:
		txt += "   (paused)"
	_clock_label.text = txt

	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)

	if _menu.visible:
		_speed_label.text = "Time speed: x%.2f" % WorldClock.speed
		_speed_slider.set_value_no_signal(roundf(log(WorldClock.speed) / log(2.0)))
		_volume_label.text = "Volume: %d%%" % roundi(Sound.master * 100.0)
		_volume_slider.set_value_no_signal(roundf(Sound.master * 20.0) * 5.0)
		_weather_label.text = "Weather: " + str(Weather.State.keys()[Weather.state]).capitalize()
