extends Node

const MIN_SPEED := 0.05
const MAX_SPEED := 64.0

var day_length := 1080.0
var time := 0.0
var days := 0.0
var speed := 1.0
var paused := false

func _process(delta):
	if paused:
		return
	days += delta * speed / day_length
	time = fmod(days, 1.0)

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				paused = not paused
			KEY_UP:
				speed = clampf(speed * 2.0, MIN_SPEED, MAX_SPEED)
			KEY_DOWN:
				speed = clampf(speed / 2.0, MIN_SPEED, MAX_SPEED)
