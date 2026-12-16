extends Node

enum State { CLEAR, CLOUDY, RAIN, FOG }

const CHANGE_MIN := 150.0
const CHANGE_MAX := 420.0
const TRANSITION := 12.0

var state := State.CLEAR
var cloud := 0.0
var rain := 0.0
var fog := 0.0
var wind := 0.0

var _timer := 0.0
var _t := 0.0
var _wind_base := 0.25

func _ready():
	_timer = randf_range(CHANGE_MIN, CHANGE_MAX)

func _process(delta):
	var d: float = delta * (0.0 if WorldClock.paused else WorldClock.speed)
	_timer -= d
	_t += d
	if _timer <= 0.0:
		_pick_next_state()

	var target: Vector3 = _targets(state)
	var k: float = 1.0 - exp(-d / TRANSITION)
	cloud = lerpf(cloud, target.x, k)
	rain = lerpf(rain, target.y, k)
	fog = lerpf(fog, target.z, k)

	_wind_base = lerpf(_wind_base, _wind_target(state), k)
	var gust: float = (sin(_t * 0.8) + sin(_t * 2.1 + 1.3) * 0.5) / 1.5
	wind = clampf(_wind_base * (1.0 + gust * 0.5), 0.0, 1.0)

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_W:
		_set_state(((state + 1) % State.size()) as State)

func _pick_next_state():
	var options := [State.CLEAR, State.CLEAR, State.CLOUDY, State.CLOUDY, State.RAIN, State.FOG]
	options = options.filter(func(s): return s != state)
	_set_state(options.pick_random())

func _set_state(new_state: State):
	state = new_state
	_timer = randf_range(CHANGE_MIN, CHANGE_MAX)
	print("Weather: ", State.keys()[state])

func _targets(s: State) -> Vector3:
	match s:
		State.CLEAR:
			return Vector3(0.0, 0.0, 0.0)
		State.CLOUDY:
			return Vector3(0.7, 0.0, 0.0)
		State.RAIN:
			return Vector3(1.0, 1.0, 0.0)
		_:
			return Vector3(0.4, 0.0, 1.0)

func _wind_target(s: State) -> float:
	match s:
		State.CLEAR:
			return 0.25
		State.CLOUDY:
			return 0.4
		State.RAIN:
			return 0.7
		_:
			return 0.1
