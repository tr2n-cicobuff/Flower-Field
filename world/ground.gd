extends MeshInstance3D

const HAZE_WIDTH := 0.2
const HAZE_STRENGTH := 0.0   # pale haze on the grass edge: 0 = none, 1 = as before
const HAZE_MIX := 0.25

const GROUND_SHADER := """
shader_type spatial;
uniform vec3 ground_color : source_color = vec3(0.247, 0.478, 0.188);
uniform vec3 haze_color : source_color = vec3(0.75, 0.82, 0.90);
uniform float haze_width = 0.2;
uniform float haze_strength = 1.0;
void fragment() {
	float rim = (1.0 - smoothstep(0.0, haze_width, dot(NORMAL, VIEW))) * haze_strength;
	ALBEDO = ground_color * (1.0 - rim);
	EMISSION = haze_color * rim;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

var ground_material := ShaderMaterial.new()

@onready var sky: ProceduralSkyMaterial = $"../WorldEnvironment".environment.sky.sky_material

func _ready():
	var shader := Shader.new()
	shader.code = GROUND_SHADER
	ground_material.shader = shader
	ground_material.set_shader_parameter("haze_width", HAZE_WIDTH)
	ground_material.set_shader_parameter("haze_strength", HAZE_STRENGTH)
	material_override = ground_material

func _process(_delta):
	var haze := sky.sky_horizon_color.lerp(sky.sky_top_color, HAZE_MIX)
	ground_material.set_shader_parameter("haze_color", haze)
