extends Node3D
# Manager of the birds: builds their meshes and material, puts them in the sky behind the field.
# They sit on the tops of the trees (trees.gd keeps the list in `perches`), so this node must be BELOW Trees in the scene.

const COUNT := 4
const Bird := preload("bird.gd")

# body, wings, tail
const PALETTES := [
	[Color(0.10, 0.10, 0.12), Color(0.14, 0.14, 0.17), Color(0.08, 0.08, 0.10)],
	[Color(0.45, 0.32, 0.22), Color(0.35, 0.24, 0.16), Color(0.30, 0.20, 0.14)],
	[Color(0.80, 0.80, 0.82), Color(0.62, 0.65, 0.72), Color(0.55, 0.58, 0.65)],
	[Color(0.95, 0.80, 0.25), Color(0.30, 0.45, 0.75), Color(0.25, 0.35, 0.60)],
]

const SHADER := """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform float light = 1.0;
uniform vec3 haze_color : source_color = vec3(0.75, 0.82, 0.9);
uniform float fog_start = 12.0;
uniform float fog_density = 0.008;
varying float v_dist;
void vertex() {
	v_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	// flat colours, darker at night, and the same distance haze as the trees have
	vec3 col = floor(COLOR.rgb * light * 6.0 + 0.5) / 6.0;
	float h = (1.0 - exp(-max(v_dist - fog_start, 0.0) * fog_density)) * 0.97;
	ALBEDO = mix(col, haze_color, h);
}
"""

var material := ShaderMaterial.new()

@onready var ground_node = $"../Ground"
@onready var trees_node = $"../Trees"

func _poly(st: SurfaceTool, pts: Array, c: Color, flip: bool = false) -> void:
	# a flat polygon (a fan from the first point): in the XZ plane, or turned on its side (flip) in the YZ plane
	for i in range(1, pts.size() - 1):
		for p in [pts[0], pts[i], pts[i + 1]]:
			st.set_color(c)
			if flip:
				st.add_vertex(Vector3(0.0, p.x, p.y))
			else:
				st.add_vertex(Vector3(p.x, 0.0, p.y))

func _wing(c: Color, side: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_poly(st, [Vector2(0, -0.08), Vector2(0.30 * side, -0.02), Vector2(0.40 * side, 0.10), Vector2(0.22 * side, 0.08), Vector2(0, 0.14)], c)
	return st.commit()

func _body(cb: Color, ct: Color) -> ArrayMesh:
	# the body, the head with a beak and the tail: all flat shapes, the body is crossed so it reads from the side too
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shape := [Vector2(0, -0.14), Vector2(0.05, -0.08), Vector2(0.065, 0.06), Vector2(0.03, 0.18), Vector2(-0.03, 0.18), Vector2(-0.065, 0.06), Vector2(-0.05, -0.08)]
	_poly(st, shape, cb)
	_poly(st, shape, cb, true)
	var head := [Vector2(0, -0.24), Vector2(0.035, -0.19), Vector2(0.03, -0.12), Vector2(-0.03, -0.12), Vector2(-0.035, -0.19)]
	_poly(st, head, cb)
	_poly(st, head, cb, true)
	var beak := Color(0.95, 0.70, 0.20)
	_poly(st, [Vector2(-0.012, -0.235), Vector2(0.012, -0.235), Vector2(0, -0.30)], beak)
	_poly(st, [Vector2(-0.012, -0.235), Vector2(0.012, -0.235), Vector2(0, -0.30)], beak, true)
	_poly(st, [Vector2(-0.045, 0.16), Vector2(0.045, 0.16), Vector2(0.06, 0.38), Vector2(-0.06, 0.38)], ct)
	return st.commit()

func _ready() -> void:
	var shader := Shader.new()
	shader.code = SHADER
	material.shader = shader

	var cam: Camera3D = get_viewport().get_camera_3d()
	var plane: float = trees_node.far_top_y
	for i in COUNT:
		var pal: Array = PALETTES[i % PALETTES.size()]
		var b = Bird.new()
		b.setup(_wing(pal[1], 1.0), _wing(pal[1], -1.0), _body(pal[0], pal[2]), material, trees_node, cam.global_position, plane, 5000 + i * 131)
		add_child(b)
		b.start()

func _process(_delta: float) -> void:
	var height: float = sin(WorldClock.time * TAU)
	var day: float = smoothstep(-0.2, 0.3, height) * (1.0 - 0.3 * Weather.cloud)
	material.set_shader_parameter("light", lerpf(0.3, 1.0, day))
	var gm: ShaderMaterial = ground_node.ground_material
	var hc = gm.get_shader_parameter("haze_color")
	if hc is Color:
		material.set_shader_parameter("haze_color", hc)

# for tests: let time pass without waiting
func simulate(seconds: float, dt: float = 0.033) -> void:
	var t := 0.0
	while t < seconds:
		for c in get_children():
			c.step(dt)
		t += dt
