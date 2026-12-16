extends DirectionalLight3D

const TOP_DAY := Color(0.35, 0.55, 0.85)
const TOP_NIGHT := Color(0.02, 0.03, 0.10)
const HORIZON_DAY := Color(0.75, 0.82, 0.90)
const HORIZON_NIGHT := Color(0.06, 0.07, 0.14)
const HORIZON_SUNSET := Color(0.95, 0.50, 0.25)
const SUN_DAY := Color(1.0, 0.95, 0.85)
const SUN_SUNSET := Color(1.0, 0.55, 0.30)
const AMBIENT_DAY := Color(0.55, 0.65, 0.55)
const AMBIENT_NIGHT := Color(0.08, 0.10, 0.20)
const OVERCAST_DAY := Color(0.55, 0.58, 0.62)
const OVERCAST_NIGHT := Color(0.05, 0.06, 0.09)

@onready var env: Environment = $"../WorldEnvironment".environment
@onready var sky: ProceduralSkyMaterial = env.sky.sky_material

func _ready():
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR

func _process(_delta):
	var angle := WorldClock.time * TAU
	var sun_dir := Vector3(-cos(angle), sin(angle), -1.0).normalized()
	look_at(global_position - sun_dir)

	var height := sin(angle)
	var day := smoothstep(-0.2, 0.3, height)
	var glow := 1.0 - smoothstep(0.0, 0.35, absf(height))
	var cloud: float = Weather.cloud
	var overcast := OVERCAST_NIGHT.lerp(OVERCAST_DAY, day)

	light_energy = clampf(height * 2.0, 0.6, 1.0) * (1.0 - cloud * 0.5)
	light_color = SUN_DAY.lerp(SUN_SUNSET, glow).lerp(overcast, cloud * 0.9)
	env.ambient_light_color = AMBIENT_NIGHT.lerp(AMBIENT_DAY, day).lerp(overcast, cloud * 0.5)
	sky.sun_angle_max = 6.0
	sky.sun_curve = 0.3
	sky.sky_top_color = TOP_NIGHT.lerp(TOP_DAY, day).lerp(overcast, cloud * 0.85)
	var horizon := HORIZON_NIGHT.lerp(HORIZON_DAY, day)
	horizon = horizon.lerp(HORIZON_SUNSET, glow * 0.7 * (1.0 - cloud))
	sky.sky_horizon_color = horizon.lerp(overcast.lightened(0.1), cloud * 0.85)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = sky.sky_horizon_color
