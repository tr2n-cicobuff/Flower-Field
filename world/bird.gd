extends "animal.gd"
# One bird. States: FLY (crosses the sky: flaps, then glides), SEEK (flies to the top of a tree),
# REST (sits on the tree top, swaying with it), SLEEP (sits there at night and in the rain).
# The birds live in the flat world of the trees (not on the field dome), so they have their own sky helpers.

const SIZE := 2.2
const MIN_DIST := 14.0
const MAX_DIST := 40.0
const ANGLE := 1.1               # how far to the sides they fly (radians)
const MIN_ELEV := 0.16           # flight height as an angle above the horizon (radians): 9 degrees ...
const MAX_ELEV := 0.46           # ... to 26 degrees
const SPEED_MIN := 3.0
const SPEED_MAX := 5.0
const FLY_TIME_MIN := 14.0
const FLY_TIME_MAX := 40.0
const REST_TIME_MIN := 8.0
const REST_TIME_MAX := 20.0
const FOOT := 0.12               # how high the body centre is above the feet

var trees: Node3D
var cam_pos := Vector3.ZERO
var plane_y := 0.0               # level of the far ground (the trees stand on it)
var rng := RandomNumberGenerator.new()
var visual: Node3D
var wing_l: Node3D
var wing_r: Node3D
var vel := Vector3.ZERO
var heading := Vector3.FORWARD
var target := Vector3.ZERO
var perch := -1
const MIN_PERCH_GAP := 2.5       # birds keep at least this far from each other on trees
var sleep_on_land := false
var speed := 4.0
var phase := 0.0
var fly_time := 20.0
var rest_time := 10.0
var flapping := true
var flap_time := 1.5
var wing_phase := 0.0
var wing_base := 0.1
var wing_amp := 0.8
var wing_freq := 9.0
var quat := Quaternion.IDENTITY

func setup(left_mesh: Mesh, right_mesh: Mesh, body_mesh: Mesh, material: Material, trees_node: Node3D, cam: Vector3, plane: float, seed_value: int) -> void:
	rng.seed = seed_value
	trees = trees_node
	cam_pos = cam
	plane_y = plane
	phase = rng.randf() * TAU
	visual = Node3D.new()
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

# a point in the sky in front of the camera: d = distance, ang = angle from straight ahead, elev = angle above the horizon
func sky_point(d: float, ang: float, elev: float) -> Vector3:
	var h: float = (cam_pos.y - plane_y) + d * tan(elev)
	return Vector3(cam_pos.x + sin(ang) * d, plane_y + h, cam_pos.z - cos(ang) * d)

func _pick_target() -> void:
	target = sky_point(rng.randf_range(MIN_DIST, MAX_DIST), rng.randf_range(-ANGLE, ANGLE), rng.randf_range(MIN_ELEV, MAX_ELEV))

func start() -> void:
	position = sky_point(rng.randf_range(MIN_DIST, MAX_DIST), rng.randf_range(-ANGLE, ANGLE), rng.randf_range(MIN_ELEV, MAX_ELEV))
	heading = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
	if wants_shelter() and trees.perches.size() > 0:
		perch = _free_perch(rng.randi() % trees.perches.size())
		sleep_on_land = true
		position = _perch_point()
		set_state(State.SLEEP)
	else:
		set_state(State.FLY)
	_orient(1.0)

# a tree is taken if another bird is flying to it or sitting on it, or sits on a tree right next to it
func _perch_taken(i: int) -> bool:
	for b in get_parent().get_children():
		if b == self or not (b is Node3D) or b.get("perch") == null:
			continue
		if b.perch < 0 or b.state == State.FLY:
			continue
		if trees.perch_position(b.perch).distance_to(trees.perch_position(i)) < MIN_PERCH_GAP:
			return true
	return false

# the wanted tree if it is free, otherwise the first free one after it
func _free_perch(want: int) -> int:
	var n: int = trees.perches.size()
	for k in n:
		var c: int = (want + k) % n
		if not _perch_taken(c):
			return c
	return want

func _perch_point() -> Vector3:
	return trees.perch_position(perch) + Vector3(0.0, FOOT * SIZE, 0.0)

func _on_state(s: int) -> void:
	match s:
		State.FLY:
			fly_time = rng.randf_range(FLY_TIME_MIN, FLY_TIME_MAX)
			speed = rng.randf_range(SPEED_MIN, SPEED_MAX)
			flapping = true
			flap_time = rng.randf_range(1.0, 2.2)
			_pick_target()
		State.REST:
			rest_time = rng.randf_range(REST_TIME_MIN, REST_TIME_MAX)
			vel = Vector3.ZERO
		State.SLEEP:
			vel = Vector3.ZERO

# choose a tree near us (the best of a few random ones) and fly to it
func _go_to_tree(sleep: bool) -> void:
	var n: int = trees.perches.size()
	if n == 0:
		_pick_target()
		return
	var best: int = _free_perch(rng.randi() % n)
	for i in 4:
		var c: int = rng.randi() % n
		if _perch_taken(c):
			continue
		if trees.perch_position(c).distance_to(position) < trees.perch_position(best).distance_to(position):
			best = c
	perch = best
	sleep_on_land = sleep
	set_state(State.SEEK)

func _move_towards(t: Vector3, delta: float, spd: float, slow_near: bool) -> void:
	var dir: Vector3 = t - position
	var d: float = dir.length()
	if d > 0.001:
		var k: float = clampf(d / 4.0, 0.25, 1.0) if slow_near else 1.0
		vel = vel.lerp(dir / d * spd * k, 1.0 - exp(-1.6 * delta))
	position += vel * delta
	var flat := Vector3(vel.x, 0.0, vel.z)
	if flat.length() > 0.3:
		heading = flat.normalized()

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
		_go_to_tree(true)
		return
	# flap for a while, then glide for a while
	flap_time -= delta
	if flap_time <= 0.0:
		flapping = not flapping
		flap_time = rng.randf_range(1.0, 2.2) if flapping else rng.randf_range(0.8, 2.0)
	_move_towards(target, delta, speed, false)
	if position.distance_to(target) < 2.0:
		if state_time > fly_time and rng.randf() < 0.7:
			_go_to_tree(false)
		else:
			_pick_target()

func _seek(delta: float) -> void:
	flapping = true
	var land: Vector3 = _perch_point()
	_move_towards(land, delta, speed, true)
	if position.distance_to(land) < 0.25:
		position = land
		set_state(State.SLEEP if (sleep_on_land or wants_shelter()) else State.REST)

# the tree top sways in the wind, the bird sways with it
func _stick_to_perch() -> void:
	position = _perch_point()

func _rest() -> void:
	_stick_to_perch()
	if wants_shelter():
		set_state(State.SLEEP)
	elif state_time > rest_time:
		set_state(State.FLY)

func _sleep() -> void:
	_stick_to_perch()
	if not wants_shelter() and state_time > 2.0:
		set_state(State.FLY)

# wings: flapping = big fast strokes, gliding = spread and almost still, sitting = folded
func _animate(delta: float) -> void:
	var tb := 0.12
	var ta := 0.04
	var tf := 2.0
	if state == State.FLY or state == State.SEEK:
		if flapping:
			tb = 0.1
			ta = 0.8
			tf = 9.0
	else:
		tb = 1.2
		ta = 0.0
		tf = 1.0
	var k: float = 1.0 - exp(-8.0 * delta)
	wing_base = lerpf(wing_base, tb, k)
	wing_amp = lerpf(wing_amp, ta, k)
	wing_freq = lerpf(wing_freq, tf, k)
	wing_phase += wing_freq * delta
	var a: float = wing_base + sin(wing_phase + phase) * wing_amp
	wing_l.rotation.z = a
	wing_r.rotation.z = -a

func _orient(delta: float) -> void:
	var f: Vector3 = Vector3(heading.x, 0.0, heading.z)
	if f.length() < 0.001:
		return
	f = f.normalized()
	# a little tilt of the nose: up when climbing, down when sinking
	var pitch: float = clampf(vel.y * 0.12, -0.4, 0.4)
	var b := Basis(Vector3.UP.cross(-f).normalized(), Vector3.UP, -f)
	b = b * Basis(Vector3.RIGHT, pitch)
	var q: Quaternion = b.get_rotation_quaternion()
	quat = quat.slerp(q, clampf(1.0 - exp(-6.0 * delta), 0.0, 1.0))
	visual.basis = Basis(quat).scaled(Vector3.ONE * SIZE)
