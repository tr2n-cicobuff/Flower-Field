extends Node3D
# Manager of the butterflies: builds their meshes and material, places them over the field,
# gives them the flowers to land on (flowers.gd keeps the list in `tops`).

const COUNT := 6
const Butterfly := preload("butterfly.gd")

# upper wing colour, lower wing colour
const PALETTES := [
	[Color(0.95, 0.55, 0.12), Color(0.55, 0.20, 0.08)],
	[Color(0.35, 0.55, 0.95), Color(0.15, 0.25, 0.60)],
	[Color(0.96, 0.96, 0.90), Color(0.75, 0.75, 0.60)],
	[Color(0.95, 0.40, 0.60), Color(0.60, 0.20, 0.35)],
	[Color(0.98, 0.85, 0.20), Color(0.70, 0.50, 0.10)],
	[Color(0.60, 0.45, 0.85), Color(0.30, 0.20, 0.55)],
]

const SHADER := """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform float light = 1.0;
void fragment() {
	// flat colours, a little darker at night
	ALBEDO = floor(COLOR.rgb * light * 6.0 + 0.5) / 6.0;
}
"""

var material := ShaderMaterial.new()

@onready var ground_node = $"../Ground"

func _poly(st: SurfaceTool, pts: Array, c: Color) -> void:
	# a flat polygon in the XZ plane, drawn as a fan from the first point
	for i in range(1, pts.size() - 1):
		for p in [pts[0], pts[i], pts[i + 1]]:
			st.set_color(c)
			st.add_vertex(Vector3(p.x, 0.0, p.y))

func _wing(c1: Color, c2: Color, side: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_poly(st, [Vector2(0, 0.0), Vector2(0.10 * side, -0.13), Vector2(0.24 * side, -0.14), Vector2(0.27 * side, -0.02), Vector2(0.14 * side, 0.05)], c1)
	_poly(st, [Vector2(0, 0.02), Vector2(0.15 * side, 0.04), Vector2(0.17 * side, 0.12), Vector2(0.07 * side, 0.17), Vector2(0, 0.10)], c2)
	return st.commit()

func _body() -> ArrayMesh:
	# two crossed flat shapes, so the body is visible from above and from the side
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(0.12, 0.08, 0.06)
	_poly(st, [Vector2(0, -0.10), Vector2(0.022, -0.04), Vector2(0.018, 0.10), Vector2(0, 0.13), Vector2(-0.018, 0.10), Vector2(-0.022, -0.04)], dark)
	var m := st.commit()
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the second shape: the same polygon turned on its side (x -> y)
	var pts := [Vector2(0, -0.10), Vector2(0.022, -0.04), Vector2(0.018, 0.10), Vector2(0, 0.13), Vector2(-0.018, 0.10), Vector2(-0.022, -0.04)]
	for i in range(1, pts.size() - 1):
		for p in [pts[0], pts[i], pts[i + 1]]:
			st2.set_color(dark)
			st2.add_vertex(Vector3(0.0, p.x, p.y))
	st2.commit(m)
	return m

func _ready() -> void:
	var shader := Shader.new()
	shader.code = SHADER
	material.shader = shader

	var cam: Camera3D = get_viewport().get_camera_3d()
	var ground: MeshInstance3D = ground_node
	var radius: float = (ground.mesh as SphereMesh).radius * ground.global_transform.basis.get_scale().x
	var center: Vector3 = ground.global_position
	var up: Vector3 = (cam.global_position - center).normalized()
	var fwd: Vector3 = -cam.global_transform.basis.z
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var right: Vector3 = fwd.cross(up).normalized()

	var spots: Array = []
	var fl = get_node_or_null("../Flowers")
	if fl != null and "tops" in fl:
		spots = fl.tops

	var body := _body()
	for i in COUNT:
		var pal: Array = PALETTES[i % PALETTES.size()]
		var b = Butterfly.new()
		b.setup(_wing(pal[0], pal[1], 1.0), _wing(pal[0], pal[1], -1.0), body, material, spots, 1000 + i * 77)
		b.set_world(center, radius, up, fwd, right)
		add_child(b)
		b.start()

func _process(_delta: float) -> void:
	var height: float = sin(WorldClock.time * TAU)
	var day: float = smoothstep(-0.2, 0.3, height) * (1.0 - 0.3 * Weather.cloud)
	material.set_shader_parameter("light", lerpf(0.3, 1.0, day))

# for tests: let time pass without waiting
func simulate(seconds: float, dt: float = 0.033) -> void:
	var t := 0.0
	while t < seconds:
		for c in get_children():
			c.step(dt)
		t += dt
