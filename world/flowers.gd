extends Node3D

const Meshes := preload("flower_meshes.gd")

const TOTAL := 50
const MIN_DIST := 1.8
const MAX_DIST := 6.8
const SPREAD := 1.1
const SIZE_MIN := 0.85
const SIZE_MAX := 1.15
const LEAN := 0.12

# [mesh name, share of all flowers]
const KINDS := [
	["daisy", 0.20],
	["cornflower", 0.20],
	["poppy", 0.15],
	["dandelion", 0.20],
	["clover", 0.15],
	["fireweed", 0.10],
]

const FLOWER_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform float wind = 0.3;
uniform float day = 1.0;
uniform vec3 haze_color : source_color = vec3(0.75, 0.82, 0.9);
uniform float haze_width = 0.2;
uniform float haze_strength = 1.0;
uniform float night_dim = 0.45;   // brightness of the petals at night (1.0 = as in the day)
varying vec3 v_up;
varying vec3 v_col;

void vertex() {
	float h = UV.x;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = wp.x * 0.9 + wp.z * 0.6;
	float s = sin(TIME * 1.5 + ph) + 0.5 * sin(TIME * 2.7 + ph * 1.7);
	float amp = (0.03 + 0.25 * wind) * h * h;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(vec3(1.0, 0.0, 0.2) * s * amp, 0.0)).xyz;
	v_up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	v_col = COLOR.rgb;
}

void fragment() {
	float rim = (1.0 - smoothstep(0.0, haze_width, dot(normalize(v_up), VIEW))) * haze_strength;
	float dim = mix(night_dim, 1.0, day);
	ALBEDO = v_col * (1.0 - rim) * dim;
	EMISSION = haze_color * rim + v_col * 0.6 * day * (1.0 - rim);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

var material := ShaderMaterial.new()
var tops: Array = []   # Vector3: where the top of every flower is (butterflies land there)

@onready var ground_node = $"../Ground"

func _ready():
	var shader := Shader.new()
	shader.code = FLOWER_SHADER
	material.shader = shader

	var gm: ShaderMaterial = ground_node.ground_material
	var hw = gm.get_shader_parameter("haze_width")
	if hw is float:
		material.set_shader_parameter("haze_width", hw)
	var hs = gm.get_shader_parameter("haze_strength")
	if hs is float:
		material.set_shader_parameter("haze_strength", hs)

	var cam: Camera3D = get_viewport().get_camera_3d()
	var ground: MeshInstance3D = ground_node
	var radius: float = (ground.mesh as SphereMesh).radius * ground.global_transform.basis.get_scale().x
	var center: Vector3 = ground.global_position
	var up: Vector3 = (cam.global_position - center).normalized()
	var fwd: Vector3 = -cam.global_transform.basis.z
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var right: Vector3 = fwd.cross(up).normalized()

	var rng := RandomNumberGenerator.new()
	rng.seed = 999
	var total_share := 0.0
	for k in KINDS:
		total_share += k[1]

	for k in KINDS:
		var count: int = int(round(TOTAL * k[1] / total_share))
		if count <= 0:
			continue
		var builder = Meshes.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = builder.call("build_" + String(k[0]))
		mm.instance_count = count
		var top_local: float = mm.mesh.get_aabb().end.y * 0.9
		for i in count:
			var xf: Transform3D = _random_transform(rng, center, radius, up, fwd, right)
			mm.set_instance_transform(i, xf)
			tops.append(xf.origin + xf.basis.y * top_local)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = material
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)

func _random_transform(rng: RandomNumberGenerator, center: Vector3, radius: float, up: Vector3, fwd: Vector3, right: Vector3) -> Transform3D:
	var d: float = rng.randf_range(MIN_DIST, MAX_DIST)
	var phi: float = rng.randf_range(-SPREAD, SPREAD)
	var theta: float = d / radius
	var dir: Vector3 = fwd * cos(phi) + right * sin(phi)
	var n: Vector3 = (up * cos(theta) + dir * sin(theta)).normalized()
	var pos: Vector3 = center + n * radius

	var yaw: float = rng.randf_range(-0.8, 0.8)
	var side: Vector3 = right * cos(yaw) + fwd * sin(yaw)
	var y_axis: Vector3 = (n + side * rng.randf_range(-LEAN, LEAN)).normalized()
	var x_axis: Vector3 = (side - y_axis * side.dot(y_axis)).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	var sc: float = rng.randf_range(SIZE_MIN, SIZE_MAX)
	return Transform3D(Basis(x_axis * sc, y_axis * sc, z_axis * sc), pos)

func _process(_delta):
	var height: float = sin(WorldClock.time * TAU)
	var day: float = smoothstep(-0.2, 0.3, height) * (1.0 - 0.3 * Weather.cloud)
	material.set_shader_parameter("day", day)
	material.set_shader_parameter("wind", Weather.wind)
	var gm: ShaderMaterial = ground_node.ground_material
	var hc = gm.get_shader_parameter("haze_color")
	if hc is Color:
		material.set_shader_parameter("haze_color", hc)
