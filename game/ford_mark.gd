extends "res://game/props.gd"

const POST_RADIUS := 0.26

var _valley
var site: Vector2
var center: Vector2
var built := false
var _fork: Node3D
var _flint: MeshInstance3D

func setup(m) -> void:
	_valley = m
	var bank: float = m.river(m.ford_x) + m.width(m.ford_x)
	site = m.project(Vector2(m.ford_x, bank + 1.25))
	var away: Vector2 = m.camps[1].direction_to(m.trail[2])
	center = site + away * 1.17 + m.ford.direction_to(site) * 0.52
	var base := pivot(self, m.at(center), -center.direction_to(m.ford).angle() - PI * 0.5)
	_flint = part(base, _flake(), Vector3.ZERO, "fff5d5")
	weather(_flint, "slate", "fff5d5")
	_fork = pivot(base, Vector3.ZERO)
	_frame()
	for i in 4:
		var p := center + Vector2.from_angle(i * 1.58) * 0.21
		var wedge := stone(_fork, _fork.to_local(m.at(p, 0.04)), Vector3(0.32, 0.27, 0.38), "635649")
		wedge.rotation = Vector3(i * 0.21, i, 0.24)
		weather(wedge, "rock", "635649")
	set_built(false)
	_mist(m)

func _exit_tree() -> void:
	if built:
		_valley.unblock(center, POST_RADIUS)

func set_built(value: bool) -> void:
	if value and not built:
		_valley.block(center, POST_RADIUS)
	elif not value and built:
		_valley.unblock(center, POST_RADIUS)
	built = value
	_fork.visible = built
	_flint.position.y = 1.59 if built else 0.1
	_flint.rotation.x = 0.0 if built else -1.26

func _flake() -> ArrayMesh:
	var rim := PackedVector3Array([
		Vector3(-0.15,-0.35,0), Vector3(0.14,-0.31,0.015), Vector3(0.31,-0.09,0),
		Vector3(0.28,0.14,-0.025), Vector3(0.14,0.32,0), Vector3(-0.07,0.38,0.015),
		Vector3(-0.23,0.29,0), Vector3(-0.33,0.045,-0.02), Vector3(-0.3,-0.12,0)
	])
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	for i in rim.size():
		var a := rim[i-1]
		var b := rim[i]
		var front_a := a * 0.71 + Vector3(0.03,0.025,0.088)
		var front_b := b * 0.71 + Vector3(0.03,0.025,0.088)
		var back_a := a * 0.8 + Vector3(-0.025,-0.02,-0.084)
		var back_b := b * 0.8 + Vector3(-0.025,-0.02,-0.084)
		for point in [front_b, front_a, Vector3(-0.08,0.08,0.12), front_a, front_b, b, front_a, b, a,
				a, b, back_a, back_a, b, back_b, back_a, back_b, Vector3(0.065,-0.04,-0.13)]:
			mesh.add_vertex(point)
	mesh.generate_normals()
	return mesh.commit()

func _frame() -> void:
	var crotch := Vector3(0.025,0.94,0.02)
	var left := Vector3(-0.28,1.47,0.015)
	var right := Vector3(0.28,1.43,0.02)
	rod(_fork, Vector3(-0.047,-0.23,0.04), crotch, 0.115, "38251d", 0.91)
	rod(_fork, crotch, left, 0.104, "38251d", 0.84)
	rod(_fork, left, Vector3(-0.37,1.9,-0.01), 0.09, "38251d", 0.57)
	rod(_fork, crotch, right, 0.12, "38251d", 0.82)
	rod(_fork, right, Vector3(0.4,2.13,0.06), 0.1, "38251d", 0.52)
	rod(_fork, Vector3(0.35,1.85,0.04), Vector3(0.52,2.03,0.02), 0.048, "38251d", 0.32)
	var bark := rod(_fork, Vector3(0,1.06,0.073), Vector3(0,1.6,0.14), 0.12, "38251d", 1.82)
	bark.scale = Vector3(1.34,1,0.36)
	for limb in _fork.get_children():
		weather(limb, "wood", "38251d")
	rod(_fork, Vector3(-0.37,1.895,-0.01), Vector3(-0.402,1.96,0), 0.046, "be8c5c", 0.12)
	rod(_fork, Vector3(0.4,2.125,0.06), Vector3(0.39,2.18,0.084), 0.047, "be8c5c", 0.26)
	var loop := TorusMesh.new()
	loop.outer_radius = 0.391
	loop.inner_radius = 0.356
	loop.rings = 28
	loop.ring_segments = 6
	for i in 3:
		var wrap := part(_fork, loop, Vector3(0,1.438 + 0.035*i,0.043), "c29960")
		wrap.scale = Vector3(0.97 + 0.02*i,1,0.47)
		wrap.rotation.z = -0.092 if i == 2 else 0.054
		var tie := part(_fork, loop, Vector3(0.024,0.952 + 0.032*i,0.02), "c29960")
		tie.scale = Vector3(0.37 + 0.045*i,1,0.36)
		tie.rotation.z = 0.075 - 0.048*i
	var knot := Vector3(0.326,1.466,-0.048)
	stone(_fork, knot, Vector3(0.093,0.076,0.072), "ac7a46")
	rod(_fork, knot, Vector3(0.351,1.25,-0.042), 0.016, "c29960", 0.52)
	rod(_fork, knot, Vector3(0.395,1.33,-0.067), 0.014, "ac7a46", 0.42)

func _mist(m) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := 0
	for band: float in [-0.68, -0.21, 0.24, 0.67]:
		for i in range(-10, 11):
			var x: float = m.ford_x + i
			var p: Vector2 = m.project(Vector2(x, m.river(x) + m.width(x) * band))
			for j in 2:
				mesh.set_uv(Vector2(i, j))
				mesh.set_uv2(Vector2(band, 0))
				mesh.add_vertex(Vector3(p.x, m.WATER + j * 1.34, p.y))
			if i > -10:
				for offset in [-2, -1, 0, 0, -1, 1]:
					mesh.add_index(k + offset)
			k += 2
	var vapor := MeshInstance3D.new()
	vapor.mesh = mesh.commit()
	vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/ford_mist.gdshader")
	mat.render_priority = 1
	vapor.material_override = mat
	add_child(vapor)
