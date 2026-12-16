extends CanvasLayer

const FONT_PATH := "res://fonts/PixelifySans-Regular.ttf"
const FONT_SIZE := 18

var _menu: Control
var _clock_label: Label
var _weather_label: Label
var _speed_label: Label
var _speed_slider: HSlider
var _font: Font

func _ready():
	layer = 10
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)
	_build_hud()
	_build_menu()
	_menu.visible = false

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

	var fs := CheckButton.new()
	fs.text = "Fullscreen"
	fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.toggled.connect(_on_fullscreen)
	box.add_child(fs)

	box.add_child(_make_row(
		["Resume", "Quit"],
		[
			func(): _menu.visible = false,
			func(): get_tree().quit(),
		]
	))

	var hint := _make_label("Esc: menu   Space: pause   Up/Down: speed   W: weather")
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

func _on_fullscreen(on: bool):
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_menu.visible = not _menu.visible

func _process(_delta):
	var hours: float = fmod(WorldClock.time * 24.0 + 6.0, 24.0)
	var h: int = int(hours)
	var m: int = int((hours - h) * 60.0)
	var day: int = int(WorldClock.days) + 1
	var txt: String = "%02d:%02d   Day %d" % [h, m, day]
	if WorldClock.paused:
		txt += "   (paused)"
	_clock_label.text = txt

	if _menu.visible:
		_speed_label.text = "Time speed: x%.2f" % WorldClock.speed
		_speed_slider.set_value_no_signal(roundf(log(WorldClock.speed) / log(2.0)))
		_weather_label.text = "Weather: " + str(Weather.State.keys()[Weather.state]).capitalize()
