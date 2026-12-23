extends "animal.gd"
# One butterfly. States: FLY (wanders), SEEK (flies to a flower), REST (sits, wings slowly open and close),
# SLEEP (sits with folded wings at night, in the rain or in a strong wind).

const SIZE := 0.5
const MIN_DIST := 2.0
const MAX_DIST := 6.5
const SPREAD := 0.8
const MIN_HEIGHT := 0.4
const MAX_HEIGHT := 1.6
const SPEED_MIN := 0.9
const SPEED_MAX := 1.6
const FLY_TIME_MIN := 6.0
const FLY_TIME_MAX := 14.0
const REST_TIME_MIN := 4.0
const REST_TIME_MAX := 9.0

var spots: Array = []          # places to sit: the tops of flowers
var rng := RandomNumberGenerator.new()
var visual: Node3D
var wing_l: Node3D
var wing_r: Node3D
var vel := Vector3.ZERO
var heading := Vector3.FORWARD
var target := Vector3.ZERO
var spot := Vector3.ZERO
var speed := 1.2
var phase := 0.0
var fly_time := 8.0
var rest_time := 5.0
var sleep_on_land := false
var wing_phase := 0.0
var wing_base := 0.25
var wing_amp := 0.9
var wing_freq := 15.0
var quat := Quaternion.IDENTITY

func setup(left_mesh: Mesh, right_mesh: Mesh, body_mesh: Mesh, material: Material, spot_list: Array, seed_value: int) -> void:
	rng.seed = seed_value
	spots = spot_list
	phase = rng.randf() * TAU
	visual = Node3D.new()
	visual.scale = Vector3.ONE * SIZE
	add_child(visual)
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	body.material_override = material
	visual.add_child(body)
	wing_l = Node3D.new()
	wing_r = Node3D.new()
	visual.add_child(wing_l)
	visual.add_child(wing_r)
	for pair in [[wing_l, left_mesh], [wing_r, right_mesh]]:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[1]
		mi.material_override = material
		(pair[0] as Node3D).add_child(mi)

func start() -> void:
	position = surface_point(rng.randf_range(MIN_DIST, MAX_DIST), rng.randf_range(-SPREAD, SPREAD), rng.randf_range(MIN_HEIGHT, MAX_HEIGHT))
	heading = (right * rng.randf_range(-1.0, 1.0) + fwd * rng.randf_range(-1.0, 1.0)).normalized()
	set_state(State.SLEEP if wants_shelter() else State.FLY)
	if state == State.SLEEP:
		# at night they start on a flower, not in the air
		if not spots.is_empty():
			spot = spots[rng.randi() % spots.size()]
			position = spot + normal_at(spot) * 0.04
	_orient(1.0)

func _on_state(s: int) -> void:
	match s:
		State.FLY:
			fly_time = rng.randf_range(FLY_TIME_MIN, FLY_TIME_MAX)
			speed = rng.randf_range(SPEED_MIN, SPEED_MAX)
			_pick_target()
		State.REST:
			rest_time = rng.randf_range(REST_TIME_MIN, REST_TIME_MAX)
			vel = Vector3.ZERO
		State.SLEEP:
			vel = Vector3.ZERO

func _pick_target() -> void:
	target = surface_point(rng.randf_range(MIN_DIST, MAX_DIST), rng.randf_range(-SPREAD, SPREAD), rng.randf_range(MIN_HEIGHT, MAX_HEIGHT))

# choose a flower near us (the best of a few random ones) and fly to it
func _go_to_flower(sleep: bool) -> void:
	if spots.is_empty():
		_pick_target()
		return
	var best: Vector3 = spots[rng.randi() % spots.size()]
	for i in 5:
		var c: Vector3 = spots[rng.randi() % spots.size()]
		if c.distance_to(position) < best.distance_to(position):
			best = c
	spot = best
	sleep_on_land = sleep
	set_state(State.SEEK)

func _move_towards(t: Vector3, delta: float, spd: float) -> void:
	var dir: Vector3 = t - position
	var d: float = dir.length()
	if d > 0.001:
		var desired: Vector3 = dir / d * spd * clampf(d / 0.8, 0.35, 1.0)
		vel = vel.lerp(desired, 1.0 - exp(-2.5 * delta))
	position += vel * delta
	if state == State.FLY:
		position = keep_above(position, MIN_HEIGHT)
	if vel.length() > 0.08:
		heading = vel.normalized()

func _think(delta: float) -> void:
	match state:
		State.FLY:
			_fly(delta)
		State.SEEK:
			_seek(delta)
		State.REST:
			_rest()
		State.SLEEP:
			_sleep()
	_animate(delta)
	_orient(delta)

func _fly(delta: float) -> void:
	if wants_shelter():
		_go_to_flower(true)
		return
	_move_towards(target, delta, speed)
	if position.distance_to(target) < 0.35:
		if state_time > fly_time and rng.randf() < 0.7:
			_go_to_flower(false)
		else:
			_pick_target()

func _seek(delta: float) -> void:
	var land: Vector3 = spot + normal_at(spot) * 0.04
	_move_towards(land, delta, speed * 0.9)
	if position.distance_to(land) < 0.07:
		position = land
		set_state(State.SLEEP if (sleep_on_land or wants_shelter()) else State.REST)

func _rest() -> void:
	if wants_shelter():
		set_state(State.SLEEP)
	elif state_time > rest_time:
		set_state(State.FLY)

func _sleep() -> void:
	if not wants_shelter() and state_time > 2.0:
		set_state(State.FLY)

# wings: flying = fast big flaps, resting = slowly open and close raised, sleeping = folded up
func _animate(delta: float) -> void:
	var tb := 0.25
	var ta := 0.9
	var tf := 15.0
	if state == State.REST:
		tb = 1.15
		ta = 0.15
		tf = 1.6
	elif state == State.SLEEP:
		tb = 1.45
		ta = 0.0
		tf = 1.0
	var k: float = 1.0 - exp(-6.0 * delta)
	wing_base = lerpf(wing_base, tb, k)
	wing_amp = lerpf(wing_amp, ta, k)
	wing_freq = lerpf(wing_freq, tf, k)
	wing_phase += wing_freq * delta
	var a: float = wing_base + sin(wing_phase + phase) * wing_amp
	wing_l.rotation.z = a
	wing_r.rotation.z = -a
	# a light bobbing in the air while flying
	var bob: float = 0.0
	if state == State.FLY or state == State.SEEK:
		bob = sin(wing_phase * 0.25 + phase) * 0.07
	visual.position = Vector3(0.0, bob, 0.0)

func _orient(delta: float) -> void:
	var n: Vector3 = normal_at(position)
	var f: Vector3 = heading - n * heading.dot(n)
	if f.length() < 0.001:
		return
	f = f.normalized()
	var b := Basis(n.cross(-f).normalized(), n, -f)
	var q: Quaternion = b.get_rotation_quaternion()
	quat = quat.slerp(q, clampf(1.0 - exp(-6.0 * delta), 0.0, 1.0))
	visual.basis = Basis(quat).scaled(Vector3.ONE * SIZE)
