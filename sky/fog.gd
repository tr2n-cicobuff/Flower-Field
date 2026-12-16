extends WorldEnvironment

const MAX_DENSITY := 0.08

@onready var sky: ProceduralSkyMaterial = environment.sky.sky_material

func _ready():
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_sky_affect = 0.0

func _process(_delta):
	var fog_color: Color = sky.sky_horizon_color
	environment.fog_light_color = fog_color
	environment.fog_density = Weather.fog * MAX_DENSITY
