extends Node3D

# Distant forest (poplars) on its own huge "far ground" dome (so it never looks like a tiny planet).

const FAR_RADIUS := 2500.0         # radius of the far ground sphere (huge, so it looks flat)
const FAR_DROP := 0.8              # how far the far land lies below the top of the field (the field dome is lowered together with it)
const MID_COUNT := 9               # oaks at medium distance
const MID_DIST_MIN := 22.0
const MID_DIST_MAX := 38.0
const BUSH_COUNT := 260
const HEDGE_COUNT := 90            # bush layer that covers the seam between the field and the far land
const HEDGE_DIST_MIN := 12.0
const HEDGE_DIST_MAX := 26.0
const HEDGE_SIZE := 1.25           # bigger = taller and wider bushes
const HEDGE_SPREAD_DEG := 95.0
const FAR_COUNT := 220             # tree line near the horizon
const FAR_DIST_MIN := 75.0
const FAR_DIST_MAX := 125.0
const SPREAD_DEG := 75.0           # half-width of the forest in front of the camera
# Far trees and far bushes are only a few pixels big on the 320x180 screen, so they get a much simpler mesh (about 3x fewer triangles).
const FAR_LUMP_RINGS := 2          # detail of one crown clump of a far tree / far bush (a near tree uses 4 rings, 7 segments)
const FAR_LUMP_SEGS := 6
const FAR_LEVELS := 6              # number of stacked clumps of a far poplar (a near one has 8)
const VARIANTS := 3                # how many different shapes (same tree type)
const KIND := "poplar"            # "poplar" or "oak"
const SCALE_MIN := 0.6
const SCALE_MAX := 0.85
const SINK := 0.25                 # how deep the trunk base is buried (hidden behind the grass)

const BARK_DARK := Color(0.16, 0.10, 0.06)
const BARK_LIGHT := Color(0.30, 0.20, 0.11)
const LEAF_DARK := Color(0.07, 0.19, 0.06)
const LEAF_LIGHT := Color(0.20, 0.40, 0.11)
const GROUND_COLOR := Color(0.247, 0.478, 0.188)

const TREE_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 haze_color : source_color = vec3(0.75, 0.82, 0.9);
uniform float fog_start = 12.0;
uniform float fog_density = 0.008;
uniform float haze_amount = 1.0;
uniform float wind = 0.3;
varying vec3 v_col;
varying vec3 v_up;
varying float v_dist;
varying float v_h;
void vertex() {
	v_col = COLOR.rgb;
	v_up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	v_h = VERTEX.y * length(MODEL_MATRIX[1].xyz);
	v_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	// wind: the crown sways, the higher the vertex the stronger (the base stays put).
	// every tree has its own phase (from its position), far trees sway slower and weaker.
	float far_k = smoothstep(20.0, 110.0, length(MODELVIEW_MATRIX[3].xyz));
	float phase = MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.23;
	float speed = mix(1.5, 0.8, far_k);
	float h01 = clamp(VERTEX.y / 9.0, 0.0, 1.5);
	float sway = sin(TIME * speed + phase) + 0.5 * sin(TIME * speed * 2.3 + phase * 1.7);
	float amp = (0.10 + 0.35 * wind) * mix(1.0, 0.5, far_k) * h01 * h01;
	VERTEX.x += sway * amp;
	VERTEX.z += sway * amp * 0.4;
}
void fragment() {
	// flat cartoon look: few tones, and lit like the ground (normal = up) so it follows the sun, dusk and night
	vec3 col = floor(v_col * 5.0 + 0.5) / 5.0;
	// the same distance fog as on the far land, so a tree and the ground under it always have the same haze (no band between them)
	float h = (1.0 - exp(-max(v_dist - fog_start, 0.0) * fog_density)) * 0.97 * haze_amount;
	NORMAL = normalize(v_up);
	ALBEDO = col * (1.0 - h);
	EMISSION = haze_color * h;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

const FAR_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 ground_color : source_color = vec3(0.2, 0.4, 0.15);
uniform vec3 haze_color : source_color = vec3(0.75, 0.82, 0.9);
uniform float fog_start = 12.0;
uniform float fog_density = 0.008;
uniform float haze_amount = 1.0;
varying vec3 v_up;
varying float v_dist;
void vertex() {
	v_up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	v_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	// haze grows smoothly with distance: green near the field, merging into the sky at the horizon
	float f = (1.0 - exp(-max(v_dist - fog_start, 0.0) * fog_density)) * 0.97 * haze_amount;
	NORMAL = normalize(v_up);
	ALBEDO = ground_color * (1.0 - f);
	EMISSION = haze_color * f;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

@export var haze_enabled := true   # false = no distance haze (handy for checking that trees stand on the ground)

var far_top_y := 0.0
var perches: Array = []   # tops of the mid-distance trees: {"xf": Transform3D, "top": float}, birds sit there
var tree_material := ShaderMaterial.new()
var far_material := ShaderMaterial.new()
var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()

@onready var ground_node = $"../Ground"

func _ready():
	# the far land follows the field: it is always FAR_DROP below the top of the field dome
	var dome_r: float = (ground_node.mesh as SphereMesh).radius
	far_top_y = ground_node.position.y + dome_r - FAR_DROP
	var ts := Shader.new()
	ts.code = TREE_SHADER
	tree_material.shader = ts
	var fs := Shader.new()
	fs.code = FAR_SHADER
	far_material.shader = fs
	far_material.set_shader_parameter("ground_color", GROUND_COLOR)
	tree_material.set_shader_parameter("haze_amount", 1.0 if haze_enabled else 0.0)
	far_material.set_shader_parameter("haze_amount", 1.0 if haze_enabled else 0.0)

	_make_far_ground()

	var cam: Camera3D = get_viewport().get_camera_3d()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var groups := [
		[VARIANTS, false, MID_COUNT, MID_DIST_MIN, MID_DIST_MAX, 1.0, 0.0],
		[VARIANTS, true, FAR_COUNT, FAR_DIST_MIN, FAR_DIST_MAX, 1.2, 0.0],
	]
	for g in groups:
		for v in g[0]:
			var list := []
			var share: int = int(ceil(float(g[2]) / g[0]))
			for j in share:
				list.append(_place(rng, cam, g[3], g[4], g[5]))
			var tree_mesh: ArrayMesh = _make_poplar(1000 + v * 17 + (500 if g[1] else 0), g[1]) if KIND == "poplar" else _make_oak(1000 + v * 17 + (500 if g[1] else 0), g[1])
			_add_instances(tree_mesh, list)
			if not g[1]:
				var top_y: float = tree_mesh.get_aabb().end.y * 0.95
				for xf in list:
					perches.append({"xf": xf, "top": top_y})
	# low bushes along the tree line: they hide the trunk bases so the trees stand in something
	var bush_list := []
	for i in BUSH_COUNT:
		bush_list.append(_place(rng, cam, FAR_DIST_MIN - 8.0, FAR_DIST_MAX + 5.0, 1.5))
	_add_instances(_make_bushes(77, true), bush_list)
	# bush layer close to the field: hides the pale strip of far land behind the grass
	var hedge_list := []
	for i in HEDGE_COUNT:
		var ht := _place(rng, cam, HEDGE_DIST_MIN, HEDGE_DIST_MAX, HEDGE_SIZE, HEDGE_SPREAD_DEG)
		ht.origin.y -= 0.35   # sink the bushes a bit so no dark underside shows
		hedge_list.append(ht)
	_add_instances(_make_bushes(91), hedge_list)

# where the top of tree number i is right now, with the wind sway (the same formula as in TREE_SHADER)
func perch_position(i: int) -> Vector3:
	var p: Dictionary = perches[i]
	var xf: Transform3D = p["xf"]
	var top: float = p["top"]
	var cam: Camera3D = get_viewport().get_camera_3d()
	var far_k: float = smoothstep(20.0, 110.0, cam.global_position.distance_to(xf.origin))
	var phase: float = xf.origin.x * 0.37 + xf.origin.z * 0.23
	var speed: float = lerpf(1.5, 0.8, far_k)
	var t: float = Time.get_ticks_msec() / 1000.0
	var h01: float = clampf(top / 9.0, 0.0, 1.5)
	var sway: float = sin(t * speed + phase) + 0.5 * sin(t * speed * 2.3 + phase * 1.7)
	var amp: float = (0.10 + 0.35 * Weather.wind) * lerpf(1.0, 0.5, far_k) * h01 * h01
	var local := Vector3(sway * amp, top, sway * amp * 0.4)
	return xf * local

func _add_instances(mesh: ArrayMesh, list: Array):
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for j in list.size():
		mm.set_instance_transform(j, list[j])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = tree_material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.extra_cull_margin = 50.0
	add_child(inst)

func _place(rng: RandomNumberGenerator, cam: Camera3D, dmin: float, dmax: float, size_mul: float, spread_deg: float = SPREAD_DEG) -> Transform3D:
	var ang: float = deg_to_rad(rng.randf_range(-spread_deg, spread_deg))
	var d: float = rng.randf_range(dmin, dmax)
	var pos := Vector3(sin(ang) * d, far_top_y, -cos(ang) * d) + Vector3(cam.global_position.x, 0, cam.global_position.z)
	# keep the far ground curvature in mind: sink the base slightly with distance
	pos.y -= (d * d) / (2.0 * FAR_RADIUS) + SINK
	var sc: float = rng.randf_range(SCALE_MIN, SCALE_MAX) * size_mul
	var yaw: float = rng.randf_range(0.0, TAU)
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.15), sc))
	return Transform3D(b, pos)

func _make_far_ground():
	var sm := SphereMesh.new()
	sm.radius = FAR_RADIUS
	sm.height = FAR_RADIUS * 2.0
	sm.radial_segments = 64
	sm.rings = 32
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.position = Vector3(0, far_top_y - FAR_RADIUS, 0)
	mi.material_override = far_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---- oak mesh -----------------------------------------------------------

func _add_tri(p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, c0: Color, c1: Color, c2: Color):
	verts.append(p0); verts.append(p1); verts.append(p2)
	norms.append(n0); norms.append(n1); norms.append(n2)
	cols.append(c0); cols.append(c1); cols.append(c2)

func _prism(a: Vector3, b: Vector3, ra: float, rb: float, seg: int, ca: Color, cb: Color):
	var axis := (b - a).normalized()
	var ref := Vector3.RIGHT if abs(axis.x) < 0.9 else Vector3.FORWARD
	var u := axis.cross(ref).normalized()
	var w := axis.cross(u).normalized()
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := u * cos(a0) + w * sin(a0)
		var d1 := u * cos(a1) + w * sin(a1)
		var p0 := a + d0 * ra
		var p1 := a + d1 * ra
		var q0 := b + d0 * rb
		var q1 := b + d1 * rb
		_add_tri(p0, p1, q0, d0, d1, d0, ca, ca, cb)
		_add_tri(p1, q1, q0, d1, d1, d0, ca, cb, cb)

func _lump(center: Vector3, radius: float, squash: float, tint: float, rng: RandomNumberGenerator, min_y: float = -100.0, rings: int = 4, segs: int = 7):
	# every vertex gets its own random radius, so the outline is angular and uneven instead of a smooth ball
	var mult := []
	for i in (rings + 1) * segs:
		mult.append(rng.randf_range(0.72, 1.28))
	for r in rings:
		var lat0 := PI * r / rings
		var lat1 := PI * (r + 1) / rings
		for s in segs:
			var lon0 := TAU * s / segs
			var lon1 := TAU * (s + 1) / segs
			var n00 := Vector3(sin(lat0) * cos(lon0), cos(lat0), sin(lat0) * sin(lon0))
			var n01 := Vector3(sin(lat0) * cos(lon1), cos(lat0), sin(lat0) * sin(lon1))
			var n10 := Vector3(sin(lat1) * cos(lon0), cos(lat1), sin(lat1) * sin(lon0))
			var n11 := Vector3(sin(lat1) * cos(lon1), cos(lat1), sin(lat1) * sin(lon1))
			var pts := [n00, n01, n10, n11]
			var idx := [r * segs + s, r * segs + (s + 1) % segs, (r + 1) * segs + s, (r + 1) * segs + (s + 1) % segs]
			var ps := []
			var cs := []
			for i in 4:
				var n: Vector3 = pts[i]
				var m: float = mult[idx[i]]
				var pos := center + Vector3(n.x * radius * m, n.y * radius * squash * m, n.z * radius * m)
				pos.y = max(pos.y, min_y)
				ps.append(pos)
				var k: float = clamp((n.y + 1.0) * 0.5, 0.0, 1.0)
				cs.append(LEAF_DARK.lerp(LEAF_LIGHT, smoothstep(0.35, 0.8, k)) * tint)
			_add_tri(ps[0], ps[2], ps[1], n00, n10, n01, cs[0], cs[2], cs[1])
			_add_tri(ps[1], ps[2], ps[3], n01, n10, n11, cs[1], cs[2], cs[3])

func _bush(center: Vector3, radius: float, rng: RandomNumberGenerator, rings: int = 4, segs: int = 7):
	_lump(center, radius, 0.8, rng.randf_range(0.8, 1.0), rng, 0.0, rings, segs)

func _make_oak(seed_value: int, far: bool = false) -> ArrayMesh:
	verts = PackedVector3Array()
	norms = PackedVector3Array()
	cols = PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var trunk_h := 0.9 if far else 1.7
	_prism(Vector3.ZERO, Vector3(0.1, trunk_h * 0.55, 0), 0.48, 0.34, 6, BARK_DARK, BARK_DARK.lerp(BARK_LIGHT, 0.5))
	_prism(Vector3(0.1, trunk_h * 0.55, 0), Vector3(0.0, trunk_h, 0.1), 0.34, 0.26, 6, BARK_DARK.lerp(BARK_LIGHT, 0.5), BARK_LIGHT)
	if not far:
		var tilt := rng.randf_range(0.0, TAU)
		for k in 2:
			var a := tilt + k * PI * rng.randf_range(0.8, 1.2)
			var dir := Vector3(cos(a), 1.0, sin(a)).normalized()
			_prism(Vector3(0, trunk_h * 0.85, 0), Vector3(0, trunk_h * 0.85, 0) + dir * 1.4, 0.17, 0.08, 5, BARK_LIGHT * 0.9, BARK_LIGHT)
	# uneven crown: big flat-bottomed clumps, some higher, some lower, different sizes
	var bottom := trunk_h + 0.3
	var n := 8
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.4, 0.4)
		var ring_r := rng.randf_range(0.9, 3.0)
		var y := bottom + 0.9 + rng.randf_range(-0.2, 1.6) * (1.0 - ring_r / 4.0)
		var c := Vector3(cos(a) * ring_r, y, sin(a) * ring_r)
		_lump(c, rng.randf_range(0.9, 1.7), rng.randf_range(0.6, 0.95), rng.randf_range(0.85, 1.1), rng, bottom)
	_lump(Vector3(rng.randf_range(-0.5, 0.5), bottom + 2.0, rng.randf_range(-0.5, 0.5)), rng.randf_range(1.3, 1.8), 0.85, 1.05, rng, bottom)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _make_poplar(seed_value: int, far: bool = false) -> ArrayMesh:
	verts = PackedVector3Array()
	norms = PackedVector3Array()
	cols = PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var height := rng.randf_range(8.5, 10.5)
	var trunk_h := 0.9
	_prism(Vector3.ZERO, Vector3(0.05, trunk_h, 0), 0.30, 0.22, 6, BARK_DARK, BARK_DARK.lerp(BARK_LIGHT, 0.6))
	# tall narrow crown: stacked clumps, widest in the lower middle, pointed top
	var levels := FAR_LEVELS if far else 8
	var lr := FAR_LUMP_RINGS if far else 4
	var ls := FAR_LUMP_SEGS if far else 7
	var bottom := 0.7
	for i in levels:
		var t := float(i) / (levels - 1)
		var y := bottom + 0.6 + t * (height - 1.8)
		var width := (sin(PI * pow(t, 0.75)) * 1.05 + 0.35) * rng.randf_range(0.9, 1.1)
		var count := 2 if t > 0.25 else 3
		for j in count:
			var a := TAU * j / count + rng.randf_range(0.0, TAU)
			var off := Vector3(cos(a), 0, sin(a)) * width * rng.randf_range(0.0, 0.55)
			var r := width * rng.randf_range(0.65, 0.95)
			_lump(Vector3(0, y, 0) + off, r, rng.randf_range(1.1, 1.5), rng.randf_range(0.85, 1.1), rng, bottom, lr, ls)
	_lump(Vector3(0, height - 0.6, 0), 0.55, 1.8, 1.1, rng, bottom, lr, ls)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _make_bushes(seed_value: int, far: bool = false) -> ArrayMesh:
	verts = PackedVector3Array()
	norms = PackedVector3Array()
	cols = PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 3:
		_bush(Vector3(i * 1.6 - 1.6, 0.0, rng.randf_range(-0.4, 0.4)), rng.randf_range(1.0, 1.7), rng, FAR_LUMP_RINGS if far else 4, FAR_LUMP_SEGS if far else 7)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _process(_delta):
	tree_material.set_shader_parameter("wind", Weather.wind)
	var gm: ShaderMaterial = ground_node.ground_material
	var hc = gm.get_shader_parameter("haze_color")
	if hc is Color:
		tree_material.set_shader_parameter("haze_color", hc)
		far_material.set_shader_parameter("haze_color", hc)
