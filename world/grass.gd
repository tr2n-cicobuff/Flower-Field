extends Node3D

const COUNT := 3500
const MIN_DIST := 1.5
const MAX_DIST := 8.0
const DIST_POWER := 1.0
const SPREAD := 1.1
const YAW_SPREAD := 1.0
const HEIGHT_MIN := 0.25
const HEIGHT_MAX := 0.1
const WIDTH_MIN := 0.05
const WIDTH_MAX := 0.10
const LEAN := 0.25

const BASE_COLOR := Color(0.10, 0.27, 0.08)
const TIP_COLOR := Color(0.46, 0.72, 0.22)
const GROUND_COLOR := Color(0.247, 0.478, 0.188)

const GRASS_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base_color : source_color = vec3(0.1, 0.27, 0.08);
uniform vec3 tip_color : source_color = vec3(0.46, 0.72, 0.22);
uniform vec3 ground_color : source_color = vec3(0.247, 0.478, 0.188);
uniform vec3 haze_color : source_color = vec3(0.75, 0.82, 0.9);
uniform float haze_width = 0.2;
uniform float haze_strength = 1.0;
uniform float fade_start = 4.0;
uniform float fade_end = 8.0;
uniform float wind = 0.3;
varying vec3 v_up;
varying vec3 v_tint;
varying float v_grad;
varying float v_dist;

void vertex() {
	float h = length(MODEL_MATRIX[1].xyz);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = wp.x * 0.9 + wp.z * 0.6;
	float s = sin(TIME * 1.7 + phase) + 0.5 * sin(TIME * 3.1 + phase * 1.7);
	float amp = (0.04 + 0.3 * wind) * h * UV.y * UV.y;
	vec3 world_off = vec3(1.0, 0.0, 0.2) * s * amp;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(world_off, 0.0)).xyz;
	v_up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	v_tint = COLOR.rgb;
	v_grad = UV.y;
	v_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_up);
	float rim = (1.0 - smoothstep(0.0, haze_width, dot(n, VIEW))) * haze_strength;
	vec3 col = mix(base_color, tip_color, v_grad) * v_tint;
	col = mix(col, ground_color, smoothstep(fade_start, fade_end, v_dist));
	ALBEDO = col * (1.0 - rim);
	EMISSION = haze_color * rim;
	NORMAL = n;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

var material := ShaderMaterial.new()

@onready var ground_node = $"../Ground"

func _ready():
	var shader := Shader.new()
	shader.code = GRASS_SHADER
	material.shader = shader
	material.set_shader_parameter("fade_start", MAX_DIST * 0.5)
	material.set_shader_parameter("fade_end", MAX_DIST)
	set_palette(BASE_COLOR, TIP_COLOR, GROUND_COLOR)

	var gm: ShaderMaterial = ground_node.ground_material
	var hw = gm.get_shader_parameter("haze_width")
	if hw is float:
		material.set_shader_parameter("haze_width", hw)
	var hs = gm.get_shader_parameter("haze_strength")
	if hs is float:
		material.set_shader_parameter("haze_strength", hs)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _make_blade()
	mm.instance_count = COUNT
	_scatter(mm)

	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)

func set_palette(base: Color, tip: Color, ground: Color):
	material.set_shader_parameter("base_color", base)
	material.set_shader_parameter("tip_color", tip)
	material.set_shader_parameter("ground_color", ground)

func _make_blade() -> ArrayMesh:
	var verts := PackedVector3Array([
		Vector3(-0.5, 0.0, 0.0),
		Vector3(0.5, 0.0, 0.0),
		Vector3(-0.35, 0.5, 0.0),
		Vector3(0.35, 0.5, 0.0),
		Vector3(0.0, 1.0, 0.0),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(0.0, 0.5),
		Vector2(1.0, 0.5),
		Vector2(0.5, 1.0),
	])
	var normals := PackedVector3Array()
	for i in verts.size():
		normals.append(Vector3(0.0, 0.0, 1.0))
	var indices := PackedInt32Array([0, 1, 2, 1, 3, 2, 2, 3, 4])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _scatter(mm: MultiMesh):
	var cam: Camera3D = get_viewport().get_camera_3d()
	var ground: MeshInstance3D = ground_node
	var radius: float = (ground.mesh as SphereMesh).radius * ground.global_transform.basis.get_scale().x
	var center: Vector3 = ground.global_position

	var up: Vector3 = (cam.global_position - center).normalized()
	var fwd: Vector3 = -cam.global_transform.basis.z
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var right: Vector3 = fwd.cross(up).normalized()

	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in COUNT:
		var d: float = MIN_DIST + (MAX_DIST - MIN_DIST) * pow(rng.randf(), DIST_POWER)
		var phi: float = rng.randf_range(-SPREAD, SPREAD)
		var theta: float = d / radius
		var dir: Vector3 = fwd * cos(phi) + right * sin(phi)
		var n: Vector3 = (up * cos(theta) + dir * sin(theta)).normalized()
		var pos: Vector3 = center + n * radius

		var yaw: float = rng.randf_range(-YAW_SPREAD, YAW_SPREAD)
		var side: Vector3 = right * cos(yaw) + fwd * sin(yaw)
		var y_axis: Vector3 = (n + side * rng.randf_range(-LEAN, LEAN)).normalized()
		var x_axis: Vector3 = (side - y_axis * side.dot(y_axis)).normalized()
		var z_axis: Vector3 = x_axis.cross(y_axis).normalized()

		var w: float = rng.randf_range(WIDTH_MIN, WIDTH_MAX)
		var h: float = rng.randf_range(HEIGHT_MIN, HEIGHT_MAX)
		var basis := Basis(x_axis * w, y_axis * h, z_axis)
		mm.set_instance_transform(i, Transform3D(basis, pos))

		var v: float = rng.randf_range(0.75, 1.15)
		mm.set_instance_color(i, Color(v * rng.randf_range(0.95, 1.1), v, v * rng.randf_range(0.85, 1.05)))

func _process(_delta):
	material.set_shader_parameter("wind", Weather.wind)
	var gm: ShaderMaterial = ground_node.ground_material
	var hc = gm.get_shader_parameter("haze_color")
	if hc is Color:
		material.set_shader_parameter("haze_color", hc)
