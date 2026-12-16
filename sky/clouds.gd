extends Node3D

const HEIGHT := 25.0
const SIZE := 600.0
const NOISE_SCALE := 0.02
const THRESHOLD_CLEAR := 0.60
const THRESHOLD_FULL := 0.30
const DRIFT_BASE := 0.003
const DRIFT_WIND := 0.012

const CLOUD_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float threshold = 0.5;
uniform float noise_scale = 0.02;
uniform vec2 offset = vec2(0.0);
uniform vec2 sun_dir = vec2(0.0, -1.0);
uniform float lit_strength = 1.0;
uniform vec3 light_color : source_color = vec3(1.0);
uniform vec3 shade_color : source_color = vec3(0.7);
uniform vec3 lit_color : source_color = vec3(1.0);
varying vec3 wpos;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.0 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wpos.xz * noise_scale + offset;
	float n = fbm(p);
	float n_sun = fbm(p + sun_dir * 0.05);
	float alpha = smoothstep(threshold, threshold + 0.02, n);
	float dist = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	alpha *= 1.0 - smoothstep(40.0, 160.0, dist);
	float thick = floor(smoothstep(threshold, threshold + 0.3, n) * 3.0) / 2.0;
	thick = min(thick, 1.0);
	vec3 col = mix(light_color, shade_color, thick);
	float edge = smoothstep(0.01, 0.05, n - n_sun);
	col = mix(col, lit_color, edge * lit_strength);
	ALBEDO = col;
	ALPHA = alpha;
}
"""

var material := ShaderMaterial.new()
var _offset := Vector2.ZERO

@onready var sky: ProceduralSkyMaterial = $"../WorldEnvironment".environment.sky.sky_material

func _ready():
	var shader := Shader.new()
	shader.code = CLOUD_SHADER
	material.shader = shader
	material.set_shader_parameter("noise_scale", NOISE_SCALE)

	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)

	var inst := MeshInstance3D.new()
	inst.mesh = plane
	inst.material_override = material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	position = Vector3(0.0, HEIGHT, 0.0)

func _process(delta):
	var d: float = delta * (0.0 if WorldClock.paused else WorldClock.speed)
	var wind: float = Weather.wind
	_offset += Vector2(1.0, 0.25) * (DRIFT_BASE + DRIFT_WIND * wind) * d

	var angle: float = WorldClock.time * TAU
	var sun3 := Vector3(-cos(angle), sin(angle), -1.0).normalized()
	var sun2 := Vector2(sun3.x, sun3.z).normalized()
	var height: float = sin(angle)
	var lit: float = smoothstep(-0.1, 0.3, height) * (1.0 - Weather.cloud * 0.6)

	var c: float = clampf(0.25 + Weather.cloud * 0.75, 0.0, 1.0)
	var horizon: Color = sky.sky_horizon_color
	var top: Color = sky.sky_top_color

	material.set_shader_parameter("offset", _offset)
	material.set_shader_parameter("sun_dir", sun2)
	material.set_shader_parameter("lit_strength", lit)
	material.set_shader_parameter("threshold", lerpf(THRESHOLD_CLEAR, THRESHOLD_FULL, c))
	material.set_shader_parameter("light_color", horizon.lightened(0.15))
	material.set_shader_parameter("shade_color", horizon.lerp(top, 0.4).darkened(0.12))
	material.set_shader_parameter("lit_color", horizon.lightened(0.55))
