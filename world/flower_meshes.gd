extends RefCounted

# Builds flower meshes from code: build_daisy / cornflower / poppy / dandelion / clover / fireweed.
# Every mesh has vertex colours; UV.x stores the height of the vertex (used for wind sway).
const FLOWER_SCALE := 0.4

var v := PackedVector3Array()
var c := PackedColorArray()
var u := PackedVector2Array()
var n := PackedVector3Array()
var head_pos := Vector3.ZERO
var head_basis := Basis.IDENTITY
var p_ts := [0.0, 0.25, 0.6, 0.88, 1.0]
var p_ws := [0.30, 0.85, 1.0, 0.65, 0.0]

func _tri(a: Vector3, b: Vector3, d: Vector3, ca: Color, cb: Color, cd: Color):
	var nn := (b - a).cross(d - a).normalized()
	if nn.z < 0.0 and false:
		nn = -nn
	for p in [a, b, d]:
		v.append(p)
		n.append(nn)
		u.append(Vector2(clamp(p.y, 0.0, 2.0), 0.0))
	c.append(ca)
	c.append(cb)
	c.append(cd)

func _quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, ca: Color, cb: Color, cd: Color, ce: Color):
	_tri(a, b, d, ca, cb, cd)
	_tri(b, e, d, cb, ce, cd)

func _h(local: Vector3) -> Vector3:
	return head_pos + head_basis * local

# ---- parts -------------------------------------------------------------

func _ribbon(points: Array, widths: Array, cols: Array):
	for i in points.size() - 1:
		var wa: float = widths[i] * 0.5
		var wb: float = widths[i + 1] * 0.5
		_quad(points[i] + Vector3(-wa, 0, 0), points[i] + Vector3(wa, 0, 0),
			points[i + 1] + Vector3(-wb, 0, 0), points[i + 1] + Vector3(wb, 0, 0),
			cols[i], cols[i], cols[i + 1], cols[i + 1])

func _leaf(base: Vector3, dir: Vector3, length: float, width: float, c0: Color, c1: Color):
	var side := dir.cross(Vector3(0, 0, 1)).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var ts := [0.0, 0.3, 0.6, 1.0]
	var ws := [0.15, 1.0, 0.8, 0.0]
	var prev_l := base
	var prev_r := base
	for i in range(1, 4):
		var t: float = ts[i]
		var droop := Vector3(0, -length * 0.25 * t * t, 0)
		var p := base + dir * length * t + droop
		var wi: float = ws[i]
		var l: Vector3 = p - side * width * 0.5 * wi
		var r: Vector3 = p + side * width * 0.5 * wi
		var col := c0.lerp(c1, t)
		_quad(prev_l, prev_r, l, r, c0.lerp(c1, ts[i - 1]), c0.lerp(c1, ts[i - 1]), col, col)
		prev_l = l
		prev_r = r

func _petal_poly(r0: float, ang: float, length: float, width: float, droop: float, c_base: Color, c_tip: Color):
	var dir := Vector3(sin(ang), 0, cos(ang))
	var side := Vector3(cos(ang), 0, -sin(ang))
	var ts: Array = p_ts
	var ws: Array = p_ws
	var pl := Vector3.ZERO
	var pr := Vector3.ZERO
	var pc := c_base
	for i in 5:
		var t: float = ts[i]
		var p := dir * (r0 + length * t) + Vector3(0, -droop * t * t, 0)
		var l := _h(p - side * width * 0.5 * ws[i])
		var r := _h(p + side * width * 0.5 * ws[i])
		var col := c_base.lerp(c_tip, smoothstep(0.1, 1.0, t))
		if i > 0:
			_quad(pl, pr, l, r, pc, pc, col, col)
		pl = l
		pr = r
		pc = col

# ---- flowers -----------------------------------------------------------

func build_daisy() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# stem: slight curve, thicker at the base, darker at the bottom
	var stem_h := 0.8
	var bend := 0.07
	var pts := []
	var ws := []
	var cols := []
	for i in 6:
		var t := i / 5.0
		pts.append(Vector3(bend * t * t, stem_h * t, 0.0))
		ws.append(lerp(0.034, 0.02, t))
		cols.append(Color(0.13, 0.36, 0.10).lerp(Color(0.32, 0.62, 0.20), t))
	_ribbon(pts, ws, cols)
	# two leaves at the base
	_leaf(Vector3(0, 0.03, 0.0), Vector3(-0.8, 0.5, 0.15).normalized(), 0.30, 0.09, Color(0.12, 0.34, 0.09), Color(0.30, 0.58, 0.18))
	_leaf(Vector3(0, 0.10, 0.0), Vector3(0.85, 0.45, -0.1).normalized(), 0.26, 0.08, Color(0.14, 0.38, 0.10), Color(0.34, 0.62, 0.20))

	head_pos = pts[5] + Vector3(0, 0.0, 0.0)
	head_basis = Basis(Vector3.RIGHT, deg_to_rad(55)) * Basis(Vector3.UP, 0.4)

	# green sepals behind the head
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		var d := Vector3(sin(a), 0, cos(a))
		var s := Vector3(cos(a), 0, -sin(a))
		var cg := Color(0.22, 0.48, 0.14)
		_tri(_h(d * 0.03 - s * 0.03 + Vector3(0, -0.015, 0)), _h(d * 0.03 + s * 0.03 + Vector3(0, -0.015, 0)), _h(d * 0.075 + Vector3(0, -0.04, 0)), cg, cg, cg)

	# back petal layer (slightly shadowed, droops more)
	var nb := 14
	for i in nb:
		var a := TAU * (i + 0.5) / nb + rng.randf_range(-0.06, 0.06)
		_petal_poly(0.05, a, rng.randf_range(0.17, 0.20), 0.085, 0.07 + rng.randf_range(0, 0.03),
			Color(0.80, 0.78, 0.66), Color(0.92, 0.90, 0.93))
	# front petal layer (bright white, creamy at the base, faint pink tip)
	var nf := 15
	for i in nf:
		var a := TAU * i / nf + rng.randf_range(-0.07, 0.07)
		_petal_poly(0.045, a, rng.randf_range(0.19, 0.23), 0.075, 0.02 + rng.randf_range(0, 0.035),
			Color(0.98, 0.93, 0.70), Color(1.0, 0.97, 0.98))

	# domed centre: bright top, orange rim, per-triangle speckle
	var rings := [[0.0, 0.040, Color(1.0, 0.85, 0.15)], [0.030, 0.032, Color(0.98, 0.78, 0.10)], [0.055, 0.015, Color(0.90, 0.58, 0.06)], [0.072, 0.0, Color(0.72, 0.40, 0.04)]]
	var seg := 12
	for r in range(1, rings.size()):
		var ra: float = rings[r - 1][0]
		var ya: float = rings[r - 1][1]
		var rb: float = rings[r][0]
		var yb: float = rings[r][1]
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var p0 := _h(Vector3(sin(a0) * ra, ya, cos(a0) * ra))
			var p1 := _h(Vector3(sin(a1) * ra, ya, cos(a1) * ra))
			var q0 := _h(Vector3(sin(a0) * rb, yb, cos(a0) * rb))
			var q1 := _h(Vector3(sin(a1) * rb, yb, cos(a1) * rb))
			var ca: Color = rings[r - 1][2]
			var cb: Color = rings[r][2]
			var sp := rng.randf_range(0.92, 1.08)
			ca = Color(ca.r * sp, ca.g * sp, ca.b * sp)
			cb = Color(cb.r * sp, cb.g * sp, cb.b * sp)
			if r == 1:
				_tri(p0, q0, q1, ca, cb, cb)
			else:
				_quad(p0, p1, q0, q1, ca, ca, cb, cb)
	return _finish()

# ---- generic helpers ----------------------------------------------------

func _stem(h: float, bend: float, w0: float, w1: float, c0: Color, c1: Color) -> Vector3:
	var pts := []
	var wd := []
	var cl := []
	for i in 6:
		var t := i / 5.0
		pts.append(Vector3(bend * t * t, h * t, 0.0))
		wd.append(lerp(w0, w1, t))
		cl.append(c0.lerp(c1, t))
	_ribbon(pts, wd, cl)
	return pts[5]

func _dome(radius: float, height: float, rings: Array, seg: int, rng: RandomNumberGenerator, speckle: float):
	# rings: [[radius_fraction, height_fraction, Color], ...] from top to rim
	for r in range(1, rings.size()):
		var ra: float = rings[r - 1][0] * radius
		var ya: float = rings[r - 1][1] * height
		var rb: float = rings[r][0] * radius
		var yb: float = rings[r][1] * height
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var p0 := _h(Vector3(sin(a0) * ra, ya, cos(a0) * ra))
			var p1 := _h(Vector3(sin(a1) * ra, ya, cos(a1) * ra))
			var q0 := _h(Vector3(sin(a0) * rb, yb, cos(a0) * rb))
			var q1 := _h(Vector3(sin(a1) * rb, yb, cos(a1) * rb))
			var ca: Color = rings[r - 1][2]
			var cb: Color = rings[r][2]
			var sp := rng.randf_range(1.0 - speckle, 1.0 + speckle)
			ca = Color(ca.r * sp, ca.g * sp, ca.b * sp)
			cb = Color(cb.r * sp, cb.g * sp, cb.b * sp)
			if r == 1 and ra == 0.0:
				_tri(p0, q0, q1, ca, cb, cb)
			else:
				_quad(p0, p1, q0, q1, ca, ca, cb, cb)

func _leaves(rng: RandomNumberGenerator, n: int, length: float, width: float, c0: Color, c1: Color):
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.2, 0.2)
		var d := Vector3(sin(a) * 0.85, rng.randf_range(0.25, 0.6), cos(a) * 0.5).normalized()
		_leaf(Vector3(0, 0.02 + 0.03 * i, 0), d, length * rng.randf_range(0.8, 1.1), width, c0, c1)

# ---- cornflower ---------------------------------------------------------

func build_cornflower() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var top := _stem(0.78, -0.06, 0.026, 0.016, Color(0.14, 0.38, 0.12), Color(0.38, 0.62, 0.30))
	_leaves(rng, 3, 0.22, 0.035, Color(0.18, 0.40, 0.18), Color(0.40, 0.62, 0.34))
	head_pos = top
	head_basis = Basis(Vector3.RIGHT, deg_to_rad(55))
	# bracts behind
	for i in 9:
		var a := TAU * i / 9.0
		var d := Vector3(sin(a), 0, cos(a))
		var s := Vector3(cos(a), 0, -sin(a))
		var cg := Color(0.24, 0.45, 0.20)
		_tri(_h(d * 0.02 - s * 0.025 + Vector3(0, -0.02, 0)), _h(d * 0.02 + s * 0.025 + Vector3(0, -0.02, 0)), _h(d * 0.06 + Vector3(0, -0.05, 0)), cg, cg, cg)
	p_ts = [0.0, 0.3, 0.65, 0.9, 1.0]
	p_ws = [0.35, 0.7, 1.0, 0.8, 0.0]
	for i in 9:
		var a := TAU * (i + 0.5) / 9 + rng.randf_range(-0.08, 0.08)
		_petal_poly(0.03, a, rng.randf_range(0.17, 0.20), 0.055, 0.06, Color(0.20, 0.22, 0.65), Color(0.28, 0.42, 0.95))
	for i in 10:
		var a := TAU * i / 10 + rng.randf_range(-0.1, 0.1)
		_petal_poly(0.02, a, rng.randf_range(0.11, 0.14), 0.045, 0.01, Color(0.45, 0.20, 0.65), Color(0.45, 0.58, 1.0))
	_dome(0.045, 0.035, [[0.0, 1.0, Color(0.55, 0.20, 0.60)], [0.6, 0.8, Color(0.42, 0.15, 0.52)], [1.0, 0.0, Color(0.30, 0.12, 0.45)]], 8, rng, 0.1)
	return _finish()

# ---- poppy --------------------------------------------------------------

func build_poppy() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var top := _stem(0.88, 0.09, 0.022, 0.014, Color(0.18, 0.40, 0.14), Color(0.42, 0.62, 0.28))
	_leaves(rng, 2, 0.20, 0.05, Color(0.20, 0.42, 0.16), Color(0.45, 0.65, 0.30))
	head_pos = top
	head_basis = Basis(Vector3.RIGHT, deg_to_rad(60)) * Basis(Vector3.UP, 0.3)
	p_ts = [0.0, 0.25, 0.55, 0.85, 1.0]
	p_ws = [0.55, 0.95, 1.0, 0.85, 0.35]
	# back petals (darker), offset 45 degrees
	for i in 4:
		var a := TAU * (i + 0.5) / 4 + rng.randf_range(-0.1, 0.1)
		_petal_poly(0.02, a, 0.17, 0.20, -0.05, Color(0.30, 0.02, 0.03), Color(0.78, 0.07, 0.06))
	# front petals, cupped upwards
	for i in 4:
		var a := TAU * i / 4 + rng.randf_range(-0.12, 0.12)
		_petal_poly(0.02, a, rng.randf_range(0.17, 0.2), 0.21, -0.04, Color(0.28, 0.02, 0.03), Color(0.95, 0.13, 0.08))
	# green seed pod and dark stamen ring
	_dome(0.04, 0.05, [[0.0, 1.0, Color(0.45, 0.55, 0.28)], [0.7, 0.7, Color(0.40, 0.50, 0.25)], [1.0, 0.0, Color(0.30, 0.38, 0.20)]], 8, rng, 0.05)
	for i in 16:
		var a := TAU * i / 16
		var d := Vector3(sin(a), 0, cos(a))
		var s := Vector3(cos(a), 0, -sin(a))
		var cd := Color(0.08, 0.05, 0.10)
		_tri(_h(d * 0.045 - s * 0.007 + Vector3(0, 0.006, 0)), _h(d * 0.045 + s * 0.007 + Vector3(0, 0.006, 0)), _h(d * 0.085 + Vector3(0, 0.012, 0)), cd, cd, Color(0.20, 0.14, 0.22))
	return _finish()

# ---- dandelion ----------------------------------------------------------

func build_dandelion() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var top := _stem(0.55, 0.04, 0.024, 0.018, Color(0.22, 0.45, 0.18), Color(0.50, 0.68, 0.34))
	# rosette of jagged leaves along the ground
	for i in 5:
		var a := TAU * i / 5 + rng.randf_range(-0.2, 0.2)
		var d := Vector3(sin(a), 0.22, cos(a) * 0.6).normalized()
		_leaf(Vector3(0, 0.01, 0), d, rng.randf_range(0.22, 0.30), 0.075, Color(0.16, 0.38, 0.12), Color(0.36, 0.60, 0.24))
	head_pos = top
	head_basis = Basis(Vector3.RIGHT, deg_to_rad(65))
	p_ts = [0.0, 0.3, 0.65, 0.9, 1.0]
	p_ws = [0.6, 0.9, 1.0, 0.8, 0.3]
	for i in 22:
		var a := TAU * (i + 0.5) / 22 + rng.randf_range(-0.05, 0.05)
		_petal_poly(0.015, a, rng.randf_range(0.12, 0.14), 0.038, 0.04, Color(0.85, 0.60, 0.02), Color(1.0, 0.82, 0.08))
	for i in 18:
		var a := TAU * i / 18 + rng.randf_range(-0.07, 0.07)
		_petal_poly(0.01, a, rng.randf_range(0.08, 0.10), 0.034, 0.0, Color(0.95, 0.70, 0.03), Color(1.0, 0.90, 0.25))
	_dome(0.05, 0.03, [[0.0, 1.0, Color(1.0, 0.85, 0.15)], [0.6, 0.7, Color(0.98, 0.78, 0.08)], [1.0, 0.0, Color(0.85, 0.58, 0.03)]], 10, rng, 0.08)
	return _finish()

# ---- clover -------------------------------------------------------------

func build_clover() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	var top := _stem(0.5, 0.03, 0.022, 0.017, Color(0.20, 0.42, 0.16), Color(0.40, 0.62, 0.28))
	# trefoil leaves near the ground
	for i in 4:
		var a := TAU * i / 4 + rng.randf_range(-0.3, 0.3)
		var base := Vector3(sin(a) * 0.02, 0.01, cos(a) * 0.02)
		for k in 3:
			var b := a + (k - 1) * 0.55
			var d := Vector3(sin(b), 0.5, cos(b) * 0.6).normalized()
			_leaf(base, d, 0.10, 0.075, Color(0.16, 0.38, 0.14), Color(0.34, 0.60, 0.26))
	head_pos = top
	head_basis = Basis(Vector3.RIGHT, deg_to_rad(30))
	# ball of florets: a sphere made of rings, strong speckle so it reads as many tiny flowers
	var cols := [Color(0.98, 0.70, 0.88), Color(0.90, 0.42, 0.72), Color(0.80, 0.30, 0.62)]
	_dome(0.11, 0.11, [[0.0, 1.0, cols[0]], [0.65, 0.78, cols[0]], [1.0, 0.25, cols[1]], [0.8, -0.35, cols[2]], [0.4, -0.7, Color(0.55, 0.22, 0.42)]], 14, rng, 0.14)
	# green calyx under the ball
	for i in 7:
		var a := TAU * i / 7.0
		var d := Vector3(sin(a), 0, cos(a))
		var s := Vector3(cos(a), 0, -sin(a))
		var cg := Color(0.26, 0.48, 0.22)
		_tri(_h(d * 0.03 - s * 0.02 + Vector3(0, -0.04, 0)), _h(d * 0.03 + s * 0.02 + Vector3(0, -0.04, 0)), _h(d * 0.045 + Vector3(0, -0.09, 0)), cg, cg, cg)
	return _finish()

# ---- fireweed (tall spike) ---------------------------------------------

func build_fireweed() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var h := 0.95
	var bend := 0.05
	var top := _stem(h, bend, 0.024, 0.016, Color(0.18, 0.40, 0.14), Color(0.45, 0.60, 0.30))
	# narrow leaves up the stem
	for i in 6:
		var t := 0.05 + i * 0.1
		var a := i * 2.4
		var d := Vector3(sin(a) * 0.9, 0.55, cos(a) * 0.5).normalized()
		_leaf(Vector3(bend * t * t, h * t, 0), d, 0.22 - i * 0.015, 0.045, Color(0.17, 0.40, 0.14), Color(0.36, 0.60, 0.26))
	# spike of small four-petal flowers, smaller towards the top, buds at the tip
	p_ts = [0.0, 0.3, 0.65, 0.9, 1.0]
	p_ws = [0.5, 0.95, 1.0, 0.8, 0.3]
	var n := 14
	for k in n:
		var u := k / float(n - 1)
		var t := 0.46 + 0.54 * u
		var pos := Vector3(bend * t * t, h * t, 0.0)
		var yaw := k * 2.4 + rng.randf_range(-0.3, 0.3)
		head_pos = pos + Vector3(sin(yaw), 0, cos(yaw)) * 0.015
		head_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(80))
		var sc := 1.0 - 0.45 * u
		if k >= n - 3:
			# buds: tiny dark pink balls
			_dome(0.05 * sc, 0.06, [[0.0, 1.0, Color(0.70, 0.18, 0.45)], [1.0, 0.0, Color(0.50, 0.12, 0.32)]], 6, rng, 0.08)
			continue
		for i in 4:
			var a := TAU * (i + 0.5) / 4 + rng.randf_range(-0.1, 0.1)
			_petal_poly(0.008, a, 0.10 * sc, 0.11 * sc, 0.0, Color(0.62, 0.10, 0.45), Color(0.95, 0.38, 0.78))
		_dome(0.016 * sc, 0.016, [[0.0, 1.0, Color(0.95, 0.9, 0.5)], [1.0, 0.0, Color(0.7, 0.6, 0.3)]], 5, rng, 0.0)
	return _finish()

func _finish() -> ArrayMesh:
	for i in v.size():
		v[i] *= FLOWER_SCALE
		u[i] = Vector2(u[i].x * FLOWER_SCALE, 0.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_TEX_UV] = u
	arrays[Mesh.ARRAY_NORMAL] = n
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
