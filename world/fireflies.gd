extends Node3D

const COUNT := 60
const MIN_DIST := 1.5
const MAX_DIST := 7.0
const SPREAD := 1.1
const HEIGHT_MIN := 0.35
const HEIGHT_MAX := 1.4
const WANDER := 0.5
const WANDER_Y := 0.2
const CORE_SIZE := 1.0
const HALO_SIZE := 7.0

const COMMON := """
uniform float size = 2.0;
uniform float night = 0.0;
uniform float base = 0.0;
uniform float wander = 0.5;
uniform float wander_y = 0.2;
uniform vec3 color : source_color = vec3(1.0, 0.9, 0.35);
varying float glow;

void vertex() {
	vec3 ph = COLOR.rgb * 6.2831;
	float t = TIME;
	vec3 off = vec3(
		sin(t * 0.7 + ph.x) + 0.5 * sin(t * 1.3 + ph.y),
		sin(t * 0.9 + ph.z),
		cos(t * 0.6 + ph.y) + 0.5 * cos(t * 1.1 + ph.z));
	off = off * vec3(wander, wander_y, wander);
	VERTEX += off;
	POINT_SIZE = size;
	float speed = 0.8 + COLOR.a * 1.2;
	float pulse = smoothstep(0.55, 0.95, sin(t * speed + ph.x * 3.0) * 0.5 + 0.5);
	glow = (base + (1.0 - base) * pulse) * night;
}
"""

const CORE_SHADER := "shader_type spatial;\nrender_mode unshaded, depth_draw_never;\n" + COMMON + """
void fragment() {
	ALBEDO = color;
	ALPHA = glow;
}
"""

const HALO_SHADER := "shader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never;\n" + COMMON + """
void fragment() {
	float d = length(POINT_COORD - vec2(0.5)) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
	ALBEDO = color;
	ALPHA = a * glow * 0.45;
}
"""

var core_material := ShaderMaterial.new()
var halo_material := ShaderMaterial.new()

@onready var ground_node = $"../Ground"

func _ready():
	var core_shader := Shader.new()
	core_shader.code = CORE_SHADER
	core_material.shader = core_shader
	core_material.set_shader_parameter("size", CORE_SIZE)
	core_material.set_shader_parameter("base", 0.3)
	core_material.set_shader_parameter("color", Color(1.0, 0.92, 0.4))

	var halo_shader := Shader.new()
	halo_shader.code = HALO_SHADER
	halo_material.shader = halo_shader
	halo_material.set_shader_parameter("size", HALO_SIZE)
	halo_material.set_shader_parameter("base", 0.0)
	halo_material.set_shader_parameter("color", Color(1.0, 0.85, 0.3))

	for m in [core_material, halo_material]:
		m.set_shader_parameter("wander", WANDER)
		m.set_shader_parameter("wander_y", WANDER_Y)

	var mesh := _make_points()
	for m in [halo_material, core_material]:
		var inst := MeshInstance3D.new()
		inst.mesh = mesh
		inst.material_override = m
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.extra_cull_margin = 2.0
		add_child(inst)

func _make_points() -> ArrayMesh:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var ground: MeshInstance3D = ground_node
	var radius: float = (ground.mesh as SphereMesh).radius * ground.global_transform.basis.get_scale().x
	var center: Vector3 = ground.global_position

	var up: Vector3 = (cam.global_position - center).normalized()
	var fwd: Vector3 = -cam.global_transform.basis.z
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var right: Vector3 = fwd.cross(up).normalized()

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for i in COUNT:
		var d: float = rng.randf_range(MIN_DIST, MAX_DIST)
		var phi: float = rng.randf_range(-SPREAD, SPREAD)
		var theta: float = d / radius
		var dir: Vector3 = fwd * cos(phi) + right * sin(phi)
		var n: Vector3 = (up * cos(theta) + dir * sin(theta)).normalized()
		var pos: Vector3 = center + n * (radius + rng.randf_range(HEIGHT_MIN, HEIGHT_MAX))
		verts.append(pos)
		colors.append(Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	return mesh

func _process(_delta):
	var height: float = sin(WorldClock.time * TAU)
	var night: float = (1.0 - smoothstep(-0.30, -0.05, height)) * (1.0 - Weather.rain) * (1.0 - Weather.fog * 0.5)
	visible = night > 0.01
	core_material.set_shader_parameter("night", night)
	halo_material.set_shader_parameter("night", night)
