extends Camera3D

const DROPS := 700
const DROP_LIFETIME := 1.0
const SPEED_MIN := 18.0
const SPEED_MAX := 24.0
const DROP_WIDTH := 0.025
const DROP_LENGTH := 0.35
const DROP_ALPHA := 0.45
const OFFSET := Vector3(0.0, 7.0, -10.0)

var rain: GPUParticles3D
var rain_material := StandardMaterial3D.new()

@onready var sky: ProceduralSkyMaterial = $"../WorldEnvironment".environment.sky.sky_material

func _ready():
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y

	var quad := QuadMesh.new()
	quad.size = Vector2(DROP_WIDTH, DROP_LENGTH)
	quad.material = rain_material

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14.0, 0.5, 6.0)
	pm.direction = Vector3(0.0, -1.0, 0.0)
	pm.spread = 0.0
	pm.initial_velocity_min = SPEED_MIN
	pm.initial_velocity_max = SPEED_MAX
	pm.gravity = Vector3(0.0, -10.0, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.0

	rain = GPUParticles3D.new()
	rain.amount = DROPS
	rain.lifetime = DROP_LIFETIME
	rain.preprocess = DROP_LIFETIME
	rain.process_material = pm
	rain.draw_pass_1 = quad
	rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	rain.top_level = true
	rain.emitting = false
	add_child(rain)

func _process(_delta):
	rain.global_position = global_position + OFFSET
	var r: float = Weather.rain
	rain.emitting = r > 0.02
	rain.amount_ratio = clampf(r, 0.0, 1.0)
	var c: Color = sky.sky_horizon_color.lightened(0.35)
	rain_material.albedo_color = Color(c.r, c.g, c.b, DROP_ALPHA * r)
