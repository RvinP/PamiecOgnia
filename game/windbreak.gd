extends "res://game/props.gd"

const HALF_SPAN := 0.64
const BARK := ["92623d", "ba8650", "895539", "a87242", "c5915c", "9c6741", "764c33"]

var stage: int = 0
var center: Vector2
var _map
var _trail: Vector2
var _lee: Vector2
var _smoke: ShaderMaterial

func setup(m, flame: Node3D) -> void:
	_map = m
	var back: Vector2 = m.fire.direction_to(m.start)
	var hunter: Vector2 = m.fire.direction_to(m.camps[0])
	_trail = m.fire.direction_to(m.trail[2])
	_lee = (_trail - back).normalized().orthogonal()
	var incoming := back.angle_to(hunter)
	var outgoing := hunter.angle_to(_trail)
	var clearance := minf(1.12, (incoming + outgoing) * 0.5)
	var side := back.rotated(maxf(clearance, incoming * 0.5)) if incoming > outgoing else _trail.rotated(-maxf(clearance, outgoing * 0.5))
	center = m.fire + side * 1.44
	position = m.at(center)
	visible = false
	var sheet := _smoke_sheet(flame)
	var quad := sheet.mesh as QuadMesh
	quad.subdivide_depth = 32
	sheet.extra_cull_margin = 6.0
	_smoke = sheet.material_override

func _smoke_sheet(flame: Node3D) -> MeshInstance3D:
	for child in flame.get_children():
		if child is MeshInstance3D and child.material_override is ShaderMaterial and child.material_override.shader == Smoke:
			return child
	plume(flame, Smoke, Vector2(3.2, 3.8) * flame.scale.x, 1.98 * flame.scale.x)
	return flame.get_child(-1)

func set_stage(value: int) -> void:
	stage = value
	visible = stage != 0
	_smoke.set_shader_parameter("wind_direction", Vector2.ZERO if not visible else (_trail if stage == 1 else _lee))
	if not visible:
		return
	if get_child_count() == 0:
		_build()
	var outward: Vector2 = _map.fire.direction_to(center)
	var axis := outward.rotated(PI * 0.5 + (0.51 if stage == 1 else -0.51))
	var rise: float = _map.height_at(center + axis * HALF_SPAN) - _map.height_at(center - axis * HALF_SPAN)
	rotation = Vector3(0, -axis.angle(), atan2(rise, HALF_SPAN * 2.0))

func _build() -> void:
	for side: int in [-1, 1]:
		var x := side * HALF_SPAN
		var tip := Vector3(x, 1.33 + side * 0.056, 0)
		weather(rod(self, Vector3(x, -0.16, 0), tip, 0.061, "60432c", 0.76), "wood", "775238")
		rod(self, tip, tip + Vector3(0.018 * side, 0.055, 0), 0.046, "d1a26d", 0.56)
		var spur := Vector3(x + side * 0.107, 1.32, -0.026)
		weather(rod(self, Vector3(x, 1.17, 0), spur, 0.029, "66432c", 0.52), "wood", "795336")
		var foot := Vector3(x * 0.55, -0.12, -0.33)
		weather(rod(self, foot, Vector3(x, 1.14, -0.058), 0.043, "623c28", 0.63), "wood", "88603e")
		for h: float in [0.135, 1.105]:
			_lash(x, h)
	for h: float in [0.135, 1.105]:
		weather(rod(self, Vector3(-0.71, h, 0), Vector3(0.73, h, 0), 0.031, "875736", 0.78), "wood", "ac794d")
	for i in range(-3, 4):
		var x := i * HALF_SPAN / 4.0
		var tip := Vector3(x + sin(i * 3.7) * 0.009, 1.15 + cos(i * 7.9) * 0.028, 0)
		weather(rod(self, Vector3(x, 0.084, 0), tip, 0.019, "5e3926", 0.76), "wood", "785038")
	for row in 11:
		_strip(row)

func _lash(x: float, h: float) -> void:
	var knot := Vector3(x, h, 0)
	for j in range(-2, 3):
		var p := knot + Vector3.UP * j * 0.018
		var slant := Vector3(0.0015, 0.009, 0.001 * j)
		rod(self, p - slant, p + slant, 0.073 - absf(j) * 0.003, "bd905d" if j % 2 else "daaf72")
	for side: int in [-1, 1]:
		var span := Vector3(0.067, side * 0.065, 0)
		var tie := knot + Vector3(0, 0, 0.059 * side)
		rod(self, tie - span, tie + span, 0.012, "966436")
		rod(self, tie + span, tie + Vector3(-span.x, span.y, 0), 0.01, "d2a261")
	var tuck := knot + Vector3(0.042, 0.014, 0.068)
	rod(self, tuck, tuck + Vector3(0.028, -0.123, 0.018), 0.013, "cb9b60", 0.34)

func _strip(row: int) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	var previous := PackedVector3Array()
	var phase := row * 2.43
	for step in range(-18, 19):
		var x := step * HALF_SPAN / 16.0
		var wave := cos(step * PI * 0.25) * (1.0 if row % 2 else -1.0)
		var z := wave * (0.032 if absi(step) < 15 else 0.073)
		var bow := 0.012 * (1.0 - x * x * 2.0) + 0.004 * sin(phase + step * 0.64)
		var w := 0.038 + 0.003 * sin(phase + step * 1.09)
		if absi(step) == 18:
			x += sin(phase + step) * 0.029
			w *= 0.69
		var ring := PackedVector3Array([Vector3(bow - w, x, z - 0.006), Vector3(bow + w, x, z - 0.006),
			Vector3(bow + w, x, z + 0.006), Vector3(bow - w, x, z + 0.006)])
		if not previous.is_empty():
			for i in 4:
				for point in [previous[i-1], previous[i], ring[i], previous[i-1], ring[i], ring[i-1]]:
					mesh.add_vertex(point)
		previous = ring
	mesh.generate_normals()
	var strip := part(self, mesh.commit(), Vector3.UP * (0.207 + row * 0.083), BARK[row % BARK.size()])
	strip.rotation.z = -PI * 0.5
	weather(strip, "wood", BARK[row % BARK.size()])
