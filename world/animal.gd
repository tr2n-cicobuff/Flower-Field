extends Node3D
# Base class for living things on the field (butterflies now, birds later).
# It holds a small state machine and helpers for moving over the field dome.
# A child script overrides _on_state() (what happens when a state starts) and _think() (what happens every frame).

enum State { FLY, SEEK, REST, SLEEP }

var state: int = State.FLY
var state_time := 0.0

# the world: the field dome and the frame around the camera (the manager fills it in through set_world)
var center := Vector3.ZERO
var radius := 45.0
var up := Vector3.UP
var fwd := Vector3.FORWARD
var right := Vector3.RIGHT

func set_world(c: Vector3, r: float, u: Vector3, f: Vector3, rt: Vector3) -> void:
	center = c
	radius = r
	up = u
	fwd = f
	right = rt

# a point above the dome surface: d = distance along the surface from the spot under the camera,
# phi = angle from "straight ahead", h = height above the surface
func surface_point(d: float, phi: float, h: float) -> Vector3:
	var theta: float = d / radius
	var dir: Vector3 = fwd * cos(phi) + right * sin(phi)
	var n: Vector3 = (up * cos(theta) + dir * sin(theta)).normalized()
	return center + n * (radius + h)

func normal_at(p: Vector3) -> Vector3:
	return (p - center).normalized()

func keep_above(p: Vector3, min_h: float) -> Vector3:
	var off: Vector3 = p - center
	var l: float = off.length()
	if l < radius + min_h:
		return center + off / l * (radius + min_h)
	return p

# 0 = night, 1 = day (the same curve the flowers use)
func daylight() -> float:
	var height: float = sin(WorldClock.time * TAU)
	return smoothstep(-0.2, 0.3, height)

# night, rain and a strong wind: time to sit down and wait it out
func wants_shelter() -> bool:
	return daylight() < 0.15 or Weather.rain > 0.3 or Weather.wind > 0.85

func set_state(s: int) -> void:
	state = s
	state_time = 0.0
	_on_state(s)

func _on_state(_s: int) -> void:
	pass

func _think(_delta: float) -> void:
	pass

func step(delta: float) -> void:
	state_time += delta
	_think(delta)

func _process(delta: float) -> void:
	step(delta)
