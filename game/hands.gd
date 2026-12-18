extends "res://game/props.gd"

const GRIP := preload("res://game/grip.gdshader")

var arm: Node3D
var shaft: Node3D
var risk: Node3D
var axe: Node3D
var _wrist: Node3D

func _ready() -> void:
	arm = pivot(self, Vector3.ZERO)
	shaft = pivot(arm, Vector3.ZERO)
	axe = pivot(arm, Vector3.ZERO)
	risk = pivot(self, Vector3(-0.32, -0.36, -0.56))
	_wrist = pivot(risk, Vector3(0.173, 0.073, 0.013))
	var finish := ShaderMaterial.new()
	finish.shader = GRIP
	var sculpt := Sculpt.new()
	sculpt.glove()
	sculpt.mount(arm, finish)
	sculpt.spear()
	sculpt.mount(shaft, finish)
	sculpt.hatchet()
	sculpt.mount(axe, finish)
	sculpt.hunter()
	sculpt.mount(risk, finish)
	sculpt.dangling_hand()
	sculpt.mount(_wrist, finish)

func tool(use_axe: bool) -> void:
	axe.visible = use_axe
	shaft.visible = not use_axe

func sway(bob: float, stabbing: float, carrying: bool, armed: bool) -> void:
	arm.visible = armed
	risk.visible = carrying
	var breath := sin(Time.get_ticks_msec() * 0.0019)
	if carrying:
		risk.position.y = -0.36 + bob * 0.016 + breath * 0.005
		risk.rotation.z = -bob * 0.035
		_wrist.rotation.z = 0.11 * bob + 0.035 * breath
		_wrist.rotation.x = 0.09 * bob
	if not armed:
		return
	var reach := smoothstep(0.0, 1.0, stabbing)
	var arc := 4.0 * reach * (1.0 - reach)
	var lift := (bob * 0.012 + breath * 0.003) * (1.0 - reach)
	arm.position = Vector3(0.26 + lift * 0.4, -0.22 + lift, -0.47)
	if axe.visible:
		arm.position += Vector3(0.09 * arc - 0.05 * reach, 0.078 * arc + 0.125 * reach, -0.24 * reach)
		arm.rotation = Vector3(0.64 + lift + 0.24 * arc - 0.42 * reach, -0.10 + 0.13 * reach, -0.1 + 0.24 * reach)
	else:
		arm.position += Vector3(-0.09 * reach, 0.10 * reach + 0.024 * arc, -0.46 * reach)
		arm.rotation = Vector3(0.20 + lift - 0.118 * reach, 0.101 + lift * 0.6, -0.15 - 0.19 * reach)

class Sculpt:
	const HIDE := Color("754830")
	const SEAM := Color("392319")
	const SINEW := Color("c49b62")
	const SKIN := Color("ac7152")
	const WOOD := Color("a16a3c")
	const FLINT := Color(0.39, 0.41, 0.4, 0.5)

	var _mesh := SurfaceTool.new()
	var _count := 0
	var _rng := RandomNumberGenerator.new()

	func _init() -> void:
		_rng.seed = 1342
		_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)

	func mount(parent: Node3D, finish: Material) -> void:
		_mesh.generate_normals()
		var item := MeshInstance3D.new()
		item.mesh = _mesh.commit()
		item.material_override = finish
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(item)
		_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		_mesh.set_smooth_group(0)
		_count = 0

	func _triangle(a: int, b: int, c: int) -> void:
		_mesh.add_index(a)
		_mesh.add_index(b)
		_mesh.add_index(c)

	func _tube(path: PackedVector3Array, radii: PackedFloat32Array, tint: Color,
			axis := Vector3.BACK, aspect := 1.0, sides := 12, crease := 0.0) -> void:
		for i in path.size():
			var tangent := path[maxi(0, i - 1)].direction_to(path[mini(i + 1, path.size() - 1)])
			var across := tangent.cross(axis).normalized()
			axis = across.cross(tangent)
			for j in sides:
				var a := j * TAU / sides
				var offset := axis * cos(a) * aspect + across * sin(a)
				var color := tint.darkened(crease * pow(absf(cos(a)), 4.0) + _rng.randf_range(-0.06, 0.06))
				color.a = 1.0 if tint == WOOD else 0.0
				_mesh.set_color(color)
				_mesh.add_vertex((path[i] + offset * radii[i]) * 0.001)
			if i:
				var v := _count - sides
				for j in sides:
					var k := v + (j + 1) % sides
					_triangle(v + j, v + j + sides, k)
					_triangle(k, v + j + sides, k + sides)
			_count += sides

	func _cord(path: PackedVector3Array, radius: float, tint: Color, axis := Vector3.BACK) -> void:
		var radii := PackedFloat32Array()
		radii.resize(path.size())
		radii.fill(radius)
		_tube(path, radii, tint, axis, 1.0, 7)

	func _binding(origin: Vector3, direction: Vector3, width: float, pitch: float,
			turns: int, radius: float, tint: Color) -> void:
		var u := direction.cross(Vector3.UP).normalized()
		var v := direction.cross(u)
		var path := PackedVector3Array()
		for i in range(turns * 16 + 1):
			var a := TAU * i / 16.0
			var r := width + 0.7 * sin(a * 2.4)
			path.append(origin + (u * cos(a) + v * sin(a)) * r + direction * (pitch * i / 16.0 + sin(a)))
		_cord(path, radius, tint, direction)

	func glove() -> void:
		_tube([Vector3(29, 26, -6), Vector3(36, 20, -5), Vector3(42, 3, 0),
				Vector3(38, -20, 7), Vector3(37, -37, 19), Vector3(48, -55, 39),
				Vector3(63, -69, 58), Vector3(76, -81, 74)],
			[9, 20, 24, 25, 30, 32, 30, 29], HIDE, Vector3.BACK, 1.64, 18)
		for i in 4:
			var z := -40.0 + 26.0 * i
			var s := 1.0 - 0.08 * absf(i - 1.0)
			var knuckle := 38.0 * s
			_tube([Vector3(44, 5, z * 0.9), Vector3(32, 23, z), Vector3(22, 32, z),
					Vector3(8, knuckle, z), Vector3(1, knuckle, z), Vector3(-5, knuckle - 1, z),
					Vector3(-21, 29, z + 1), Vector3(-29, 22, z + 1), Vector3(-32, 16, z + 1),
					Vector3(-36, 8, z), Vector3(-35, -8, z), Vector3(-30, -19, z - 1),
					Vector3(-20, -27, z - 2), Vector3(-14, -29, z - 3)],
				[16, 17, 15, 16, 14, 15, 14, 15, 12, 13, 12, 12, 9, 1],
				HIDE.lightened(0.05 * s), Vector3.BACK, 0.95 * s, 14, 0.48)
		_tube([Vector3(42, -33, 3), Vector3(21, -37, -17), Vector3(0, -38, -35),
				Vector3(-24, -34, -42), Vector3(-43, -22, -39), Vector3(-52, -7, -31),
				Vector3(-54, 2, -24), Vector3(-52, 13, -15), Vector3(-48, 23, -8),
				Vector3(-43, 29, -5), Vector3(-40, 31, -4)],
			[26, 26, 21, 18, 17, 16, 14, 15, 14, 9, 2], HIDE.lightened(0.09), Vector3.BACK, 1.11, 16)
		_cord([Vector3(-29, -37, -24), Vector3(-50, -23, -22), Vector3(-61, -8, -15),
				Vector3(-63, 3, -10), Vector3(-60, 16, -2), Vector3(-52, 28, 4), Vector3(-42, 33, 3)], 1.9, SEAM)
		for i in 5:
			var y := -16.0 + i * 10
			var x := -63.0 + 0.023 * (y - 2) * (y - 2)
			var z := -11.0 + y * 0.56
			_cord([Vector3(x - 2, y + 1, z - 5), Vector3(x - 1, y + 2, z), Vector3(x + 4, y, z + 3)], 1.1, SINEW, Vector3.UP)
		_cord([Vector3(37, 18, 50), Vector3(21, 30, 51), Vector3(2, 33, 51),
				Vector3(-18, 29, 50), Vector3(-31, 19, 50), Vector3(-36, 7, 49), Vector3(-33, -10, 48)], 1.6, SEAM)
		var wrist := Vector3(61, -69, 57)
		var forearm := Vector3(0.45, -0.49, 0.75).normalized()
		_tube([wrist - forearm * 34, wrist - forearm * 23, wrist - forearm * 18, wrist,
				wrist + forearm * 22, wrist + forearm * 29, wrist + forearm * 38,
				wrist + forearm * 59, wrist + forearm * 125, wrist + forearm * 310, wrist + forearm * 800],
			[32, 44, 46, 42, 45, 50, 49, 53, 65, 81, 91], Color("493426"), Vector3.RIGHT, 1.0, 18)
		_binding(wrist - forearm * 12, forearm, 44, 9, 4, 5, Color("9a6337"))
		_binding(wrist + forearm * 17, forearm, 49, -12, 2, 2.5, SINEW)

	func spear() -> void:
		_tube([Vector3(3, -3, 610), Vector3(4, -2, 280), Vector3(0, 0, 56), Vector3(0, 0, -65),
				Vector3(-3, 1, -320), Vector3(-2, -3, -540), Vector3(4, -2, -840),
				Vector3(3, 1, -1020), Vector3(0, 0, -1280), Vector3(0, 0, -1360)],
			[22, 21, 21, 21, 20, 20, 19, 18, 18, 16], WOOD, Vector3.RIGHT, 1.0, 18)
		_binding(Vector3(0, 0, -64), Vector3.FORWARD, 21, 6, 4, 3.4, SEAM)
		_binding(Vector3(0, 0, -80), Vector3.FORWARD, 24, 4, 2, 2, SINEW)
		_binding(Vector3(0, 0, -1210), Vector3.FORWARD, 19, 13, 10, 7, SEAM)
		_binding(Vector3(0, 0, -1260), Vector3.FORWARD, 26, 9, 8, 4, SINEW)
		_flakes([Vector4(1300, -10, 9, 0), Vector4(1340, -22, 21, 14),
				Vector4(1360, -48, 49, 16), Vector4(1386, -53, 52, 19), Vector4(1415, -46, 49, 17),
				Vector4(1450, -43, 43, 15), Vector4(1490, -34, 32, 13), Vector4(1520, -28, 26, 10),
				Vector4(1550, -19, 22, 8), Vector4(1590, -13, 12, 6), Vector4(1640, -1, 1, 0)],
			Vector3.ZERO, Vector3.FORWARD, Vector3(0.79, 0.61, 0).normalized())

	func hatchet() -> void:
		_tube([Vector3(0, 0, 177), Vector3(0, 0, 175), Vector3(0, 0, 162),
				Vector3(1, 0, 132), Vector3(0, 0, 66), Vector3(0, 0, -50),
				Vector3(4, -3, -173), Vector3(6, -2, -277), Vector3(2, 0, -390),
				Vector3(0, 0, -458), Vector3(0, 0, -564), Vector3(0, 0, -582), Vector3(0, 0, -584)],
			[0, 27, 30, 26, 22, 21, 22, 24, 28, 33, 34, 30, 0], WOOD, Vector3.RIGHT, 0.92, 18)
		_flakes([Vector4(-212, -29, 32, 0), Vector4(-205, -59, 57, 6),
				Vector4(-193, -72, 71, 10), Vector4(-178, -77, 75, 15), Vector4(-161, -76, 71, 20),
				Vector4(-134, -65, 69, 24), Vector4(-110, -61, 61, 26), Vector4(-82, -58, 53, 28),
				Vector4(-56, -55, 50, 27), Vector4(5, -49, 47, 22), Vector4(61, -45, 39, 23),
				Vector4(78, -31, 32, 15), Vector4(85, -21, 21, 0)],
			Vector3(0, 0, -508), Vector3.RIGHT, Vector3.BACK)
		_binding(Vector3(0, 0, -405), Vector3.FORWARD, 30, 10, 5, 6, SEAM)
		_binding(Vector3(0, 0, -411), Vector3.FORWARD, 36, 5, 3, 2.7, SINEW)
		for side in [-1, 1]:
			for i in 4:
				var x := float(side) * (21.0 + i * 7.0)
				var z := i * 3.0
				_cord([Vector3(-x, -18, -442 + z), Vector3(-x, 21, -439 + z),
						Vector3(-x * 0.7, 33, -453), Vector3(x * 0.65, 36 + i, -555),
						Vector3(x, 21, -568 - z), Vector3(x, -19, -569 - z),
						Vector3(x * 0.7, -33, -556), Vector3(-x * 0.7, -35, -456),
						Vector3(-x, -18, -442 + z)], 5, Color("855732") if i < 3 else SINEW, Vector3.RIGHT)

	func _flakes(rows: Array[Vector4], base: Vector3, along: Vector3, span: Vector3) -> void:
		_mesh.set_smooth_group(-1)
		var normal := along.cross(span)
		for side in [-1, 1]:
			for i in rows.size():
				var r := rows[i]
				for j in 7:
					var t := j / 6.0
					var edge := j == 0 or j == 6 or i == 0 or i == rows.size() - 1
					var chip := 0.0 if edge else _rng.randf_range(-1, 1)
					var height := (1.0 - absf(2.0 * t - 1.0)) * (1.0 + chip * 0.24)
					var p := base + along * (r.x + 5.0 * chip) + span * (lerpf(r.y, r.z, t) + 3.0 * chip)
					var color := FLINT.lightened(0.34 if edge else _rng.randf_range(-0.16, 0.14))
					_mesh.set_color(color)
					_mesh.add_vertex((p + normal * (side * r.w * height)) * 0.001)
					var v := _count
					_count += 1
					if i and j:
						if side > 0:
							_triangle(v - 8, v - 7, v)
							_triangle(v - 8, v, v - 1)
						else:
							_triangle(v - 8, v, v - 7)
							_triangle(v - 8, v - 1, v)

	func hunter() -> void:
		_tube([Vector3(-443, -133, -32), Vector3(-327, -68, -34), Vector3(-209, -64, -28),
				Vector3(-144, -65, -12), Vector3(-61, -91, 4), Vector3(56, -139, 5), Vector3(119, -222, 8)],
			[150, 233, 221, 226, 188, 156, 99], Color("543b2c"), Vector3.BACK, 1.15, 20)
		_tube([Vector3(-272, 96, 93), Vector3(-155, 121, 119), Vector3(-59, 119, 108),
				Vector3(0, 112, 78), Vector3(85, 92, 43), Vector3(161, 75, 17), Vector3(189, 71, 10)],
			[59, 64, 57, 52, 44, 34, 29], SKIN, Vector3.BACK, 1.04, 16)
		var axis := Vector3(0.92, -0.22, -0.36).normalized()
		_binding(Vector3(-4, 112, 81), axis, 52, 13, 3, 8, Color("ad8760"))
		_binding(Vector3(31, 104, 67), axis, 49, 13, 2, 8, Color("6c3023"))
		_binding(Vector3(57, 98, 57), axis, 47, 12, 2, 7, Color("a47752"))
		_binding(Vector3(125, 82, 29), axis, 39, 7, 3, 4, SEAM)

	func dangling_hand() -> void:
		_tube([Vector3(-19, 4, 7), Vector3(6, 0, 0), Vector3(38, -8, 0),
				Vector3(66, -22, 5), Vector3(79, -33, 8), Vector3(86, -40, 8)],
			[23, 28, 26, 23, 17, 9], SKIN, Vector3.BACK, 1.65, 16)
		for i in 4:
			var z := i * 19.0 - 25.0
			var x := 114.0 - absf(i - 1.0) * 6
			var tip := Vector3(x - 7, -112 + absf(i - 1.0) * 9, z * 1.18 + 14)
			_tube([Vector3(59, -21, z * 0.74), Vector3(80, -33, z + 5),
					Vector3(x - 9, -57, z + 9), Vector3(x, -67, z + 9),
					Vector3(x, -79, z + 10), tip + Vector3(3, 6, 0), tip],
				[12, 12, 9, 10, 8, 7, 1], SKIN, Vector3.BACK, 0.96, 10, 0.21)
			_tube([tip + Vector3(9, 16, 0), tip + Vector3(9, 11, 0), tip + Vector3(6, 5, 0)],
				[1, 2, 1], Color("be9072"), Vector3.BACK, 2.4, 8)
		_tube([Vector3(10, -5, 18), Vector3(24, -17, 36), Vector3(38, -34, 45),
				Vector3(52, -56, 49), Vector3(61, -62, 47), Vector3(65, -66, 45)],
			[18, 17, 13, 11, 9, 1], SKIN, Vector3.BACK, 1.0, 12)
