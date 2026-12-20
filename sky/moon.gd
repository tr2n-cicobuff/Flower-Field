extends MeshInstance3D

# Луна должна быть дальше всех деревьев (они стоят на 75-125), иначе она рисуется перед ними.
# Диск и ореол увеличиваются во столько же раз, поэтому на экране размер тот же.
const DISTANCE := 1500.0
const BASE_DISTANCE := 60.0
const LUNAR_DAYS := 8.0
const START_PHASE := 0.5
const HALO_SIZE := 16.0

const MOON_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform float phase = 0.5;
uniform float dark_alpha = 0.0;
uniform float presence = 1.0;
uniform vec3 lit_color : source_color = vec3(0.95, 0.95, 0.85);
uniform vec3 dark_color : source_color = vec3(0.12, 0.15, 0.25);
void fragment() {
	float a = (phase - 0.5) * TAU;
	vec3 l = vec3(-sin(a), 0.0, cos(a));
	float lit = smoothstep(0.0, 0.1, dot(NORMAL, l));
	ALBEDO = mix(dark_color, lit_color, lit);
	ALPHA = mix(dark_alpha, 1.0, lit) * presence;
}
"""

var moon_material := ShaderMaterial.new()
var halo_material := StandardMaterial3D.new()

func _ready():
	scale = Vector3.ONE * (DISTANCE / BASE_DISTANCE)
	var shader := Shader.new()
	shader.code = MOON_SHADER
	moon_material.shader = shader
	material_override = moon_material

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64

	halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo_material.albedo_texture = tex
	halo_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	halo_material.albedo_color = Color(0.7, 0.8, 1.0, 0.0)
	halo_material.render_priority = -1

	var quad := QuadMesh.new()
	quad.size = Vector2(HALO_SIZE, HALO_SIZE)
	quad.material = halo_material
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	add_child(halo)

func _process(_delta):
	var angle := WorldClock.time * TAU
	var phase := fmod(WorldClock.days / LUNAR_DAYS + START_PHASE, 1.0)
	var moon_angle := angle + PI
	var dir := Vector3(-cos(moon_angle), sin(moon_angle), -1.0).normalized()
	position = dir * DISTANCE

	var dark := 1.0 - smoothstep(-0.2, 0.3, sin(angle))
	var fullness := (1.0 - cos(phase * TAU)) * 0.5
	var presence: float = smoothstep(0.02, 0.12, fullness) * (1.0 - Weather.cloud * 0.85)

	moon_material.set_shader_parameter("phase", phase)
	moon_material.set_shader_parameter("dark_alpha", dark * 0.3)
	moon_material.set_shader_parameter("presence", presence)
	halo_material.albedo_color = Color(0.7, 0.8, 1.0, dark * (0.06 + 0.14 * fullness) * presence)
