extends Node3D

const COUNT := 180
const RADIUS := 80.0

const STAR_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform float night = 0.0;
varying float bright;
void vertex() {
	POINT_SIZE = COLOR.g > 0.5 ? 2.0 : 1.0;
	bright = COLOR.a;
}
void fragment() {
	ALBEDO = vec3(0.9, 0.95, 1.0);
	ALPHA = bright * night;
}
"""

var material := ShaderMaterial.new()

func _ready():
	var shader := Shader.new()
	shader.code = STAR_SHADER
	material.shader = shader

	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for i in COUNT:
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.05, 1.0), rng.randf_range(-1.0, -0.1)).normalized()
		verts.append(dir * RADIUS)
		var big := 1.0 if rng.randf() < 0.12 else 0.0
		colors.append(Color(1.0, big, 1.0, rng.randf_range(0.4, 1.0)))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)

	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = material
	add_child(inst)

func _process(_delta):
	var height := sin(WorldClock.time * TAU)
	var night: float = (1.0 - smoothstep(-0.45, -0.05, height)) * (1.0 - Weather.cloud * 0.9)
	material.set_shader_parameter("night", night)
