extends Node3D

const AMBER := Color("ffad50")
const READY := Color("c4ffda")

const OPEN := 4.5

var _vessel: Node3D = preload("res://game/chronopod.scn").instantiate()
var _hatch: AudioStreamPlayer = _vessel.get_node(^"Hatch")
var _steel := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _lamp := OmniLight3D.new()

func _ready() -> void:
	_steel.shader = preload("res://game/chronopod_steel.gdshader")
	_glass.shader = preload("res://game/chronopod_frost.gdshader")
	for part: MeshInstance3D in _vessel.find_children("*", "MeshInstance3D", true, false):
		if part.name.ends_with("Glass"):
			part.material_override = _glass
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			part.material_override = _steel
	add_child(_vessel)
	_lamp.position = Vector3(-0.19,1.98,-0.36)
	_lamp.omni_range = 1.65
	add_child(_lamp)
	advance(0.0)

func wake() -> void:
	_hatch.play()

func elapsed(t: float) -> float:
	return maxf(t, _hatch.get_playback_position())

func advance(t: float) -> void:
	var drain := smoothstep(1.5,2.35,t)
	var unlock := smoothstep(1.62,2.27,t)
	var lift := smoothstep(2.28,2.71,t)
	var slide := smoothstep(2.67,OPEN,t)
	var distance := 0.838*slide + 0.018*lift
	_vessel.get_node(^"Port").position = Vector3(-distance,0,-0.091*lift)
	_vessel.get_node(^"Starboard").position = Vector3(distance,0,-0.091*lift)
	_vessel.get_node(^"Port/PortDog").rotation.z = -PI*0.5*unlock
	_vessel.get_node(^"Starboard/StarboardDog").rotation.z = PI*0.5*smoothstep(1.5,2.12,t)
	var flutter := sin(t*47.0)*(1.0-drain)*0.035
	_vessel.get_node(^"Port/PortNeedle").rotation.z = lerpf(0.18,3.8,drain)+flutter
	_vessel.get_node(^"Starboard/StarboardNeedle").rotation.z = lerpf(-0.36,3.8,drain)-flutter
	var tint := AMBER.lerp(READY,smoothstep(2.16,2.4,t))
	_steel.set_shader_parameter("signal_tint",tint)
	_glass.set_shader_parameter("thaw",smoothstep(0.45,2.65,t))
	_lamp.light_color = tint.lerp(Color.WHITE,0.61)
	_lamp.light_energy = (0.32+0.29*smoothstep(0.0,1.22,t))*(1.0-0.8*slide)
