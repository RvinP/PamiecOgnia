extends Node3D

enum { HIP, CHEST, HEAD, LEFT_LEG, LEFT_SHIN, LEFT_FOOT, RIGHT_LEG, RIGHT_SHIN, RIGHT_FOOT,
	LEFT_ARM, LEFT_ELBOW, LEFT_HAND, RIGHT_ARM, RIGHT_ELBOW, RIGHT_HAND }

const PIGMENT := [Color("b95428"), Color("a49169"), Color("494443"), Color("d0b886"), Color("8e3020"), Color("7e603a")]
const MANTLE := [Color("63412d"), Color("867157"), Color("413c36"), Color("958976"), Color("534134"), Color("342c26")]
const BONE := Color("d7bc8c")
const CORD := Color("513420")
const HIDE_SHADER := preload("res://game/human_hides.gdshader")

var _rig := Skeleton3D.new()
var _offset: float
var _still := false

func setup(clan: int, variation: int) -> void:
	var sculpt := HunterMesh.new()
	sculpt.rng.seed = variation * 1291 + clan * 17 + 239
	_offset = sculpt.rng.randf_range(0, TAU)
	add_child(_rig)
	_rig.scale = Vector3.ONE * sculpt.rng.randf_range(0.0096, 0.0104)
	_joint("hips", -1, Vector3(0, 93, 0))
	_joint("chest", HIP, Vector3(0, 9, 0))
	_joint("head", CHEST, Vector3(0, 47, -4))
	for side in [-1, 1]:
		var leg := _joint("thigh%d" % side, HIP, Vector3(9 * side, 0, 0))
		_joint("calf%d" % side, leg, Vector3(0, -43, 0))
		_joint("ankle%d" % side, leg + 1, Vector3(0, -42, 0))
	for side in [-1, 1]:
		var arm := _joint("shoulder%d" % side, CHEST, Vector3(22 * side, 40, 0))
		_joint("elbow%d" % side, arm, Vector3(0, -31, 0))
		_joint("wrist%d" % side, arm + 1, Vector3(0, -32, 0))
	_rig.reset_bone_poses()
	var figure := MeshInstance3D.new()
	figure.mesh = sculpt.make(_rig, clan)
	figure.skin = _rig.create_skin_from_rest_transforms()
	figure.skeleton = NodePath("..")
	_rig.add_child(figure)
	pose("idle", 0.0)

func _joint(label: String, parent: int, pivot: Vector3) -> int:
	var index := _rig.add_bone(label)
	if parent >= 0:
		_rig.set_bone_parent(index, parent)
	_rig.set_bone_rest(index, Transform3D(Basis.IDENTITY, pivot))
	return index

func _turn(joint: int, pitch: float, yaw: float = 0.0, roll: float = 0.0) -> Quaternion:
	var rotation_local := Quaternion.from_euler(Vector3(pitch, yaw, roll))
	_rig.set_bone_pose_rotation(joint, rotation_local)
	return rotation_local

func pose(action: String, phase: float) -> void:
	if _still and action == "dead":
		return
	_still = action == "dead"
	var wounded := action == "hurt"
	var down := 1.0 if wounded or _still else 0.0
	if action == "fall":
		down = smoothstep(0.0, 0.7, phase)
	var t := phase + _offset
	var run := 1.0 if action == "chase" else 0.0
	var moving := 1.0 if run > 0.0 or action == "walk" else 0.0
	var warn := 1.0 if action == "warn" else 0.0
	var ready := 0.0
	var thrust := 0.0
	if action == "stab":
		ready = 1.0 - smoothstep(0.50, 0.88, phase)
		thrust = smoothstep(0.19, 0.38, phase) * (1.0 - smoothstep(0.41, 0.71, phase))
	var windup := ready - thrust
	var stride := t * (5.8 + 3.9 * run)
	var swing := sin(stride) * moving
	var breath := sin(t * (2.1 + run * 1.8)) * (1.0 - down)
	if wounded:
		breath = sin(t * 3.3) + 0.4 * sin(t * 5.2)
	var ground_pitch := -PI * 0.5 if wounded else PI * 0.5
	var collapse := sin(PI * down)
	var hip_y := 91.0 - moving * (3.0 + run * 4.0) - swing * swing * (3.0 + 2.0 * run) - 6.0 * thrust
	_rig.set_bone_pose_position(HIP, Vector3(1.7 * cos(stride) * moving, lerpf(hip_y, 14.0, down) - 12.0 * collapse, -9.0 * thrust))
	var hips := _turn(HIP, ground_pitch * down)
	var lean := -0.06 - run * 0.24 - moving * 0.06 - warn * 0.07 - thrust * 0.33 + windup * 0.06
	var twist := -0.08 - 0.14 * swing - windup * 0.48 + thrust * 0.63
	var chest := _turn(CHEST, lerpf(lean, 0.0, down) + 0.018 * breath - 0.32 * collapse, twist * (1.0 - down) + down * 0.14, 0.032 * swing)
	_rig.set_bone_pose_position(CHEST, Vector3(0, 9.0 + 0.48 * breath, -0.48 * breath))
	var scan := sin(t * 0.74) * 0.19 * (1.0 - moving) * (1.0 - warn) * (1.0 - ready)
	_turn(HEAD, lerpf(-lean * 0.8 - 0.04, 0.10, down) + 0.018 * breath - 0.09 * warn, lerpf(scan - twist * 0.83, -1.12, down), -0.04 + 0.09 * down)
	for i in 2:
		var side := 2 * i - 1
		var leg := LEFT_LEG + 3 * i
		var lift := maxf(0, cos(stride) * side) * (10.0 + run * 18.0) * moving
		var reach := side * (swing * (27.0 + 14.0 * run) - (1.0 - moving) * (7.0 + 16.0 * thrust))
		var height := hip_y - 8.0 - lift
		var bend := acos(clampf((height * height + reach * reach - 43 * 43 - 42 * 42) / (2 * 43.0 * 42.0), -1.0, 1.0))
		var knee := lerpf(bend, 0.14 + 0.23 * i, down) + collapse * 0.9
		var thigh := lerpf(atan2(reach, height) + 0.49 * bend, 0.12 + 0.10 * i, down) + collapse * 0.62
		_turn(leg, thigh, 0, side * (0.055 + down * 0.12))
		_turn(leg + 1, -knee)
		_turn(leg + 2, lerpf(knee - thigh - 0.022 * lift, -1.05 if wounded else -0.19, down), -0.10 * side)
	var stop := warn * (0.96 + 0.07 * sin(t * 4.2))
	_turn(LEFT_ARM, lerpf(0.04 + swing * (0.45 + 0.31 * run) + stop * 1.03 + windup * 0.82 - thrust * 0.5, 0.12, down), -0.15, -0.16 - 0.30 * stop - down * 0.64 - collapse * 0.62)
	_turn(LEFT_ELBOW, lerpf(0.24 + 0.85 * run + 0.25 * stop + 0.38 * ready, 0.1, down), 0.0, 0.15 + down * 0.31)
	_turn(LEFT_HAND, stop * 1.43, -1.32 * stop, -0.06)
	var upper := lerpf(-0.2 - swing * 0.23 + warn * 0.34 - 0.66 * windup + 2.14 * thrust, 0.12, down)
	var shoulder := _turn(RIGHT_ARM, upper, -0.11, 0.22 + 0.31 * windup + 0.18 * down + collapse * 0.62)
	var elbow := _turn(RIGHT_ELBOW, lerpf(1.38 + 0.28 * run - 1.17 * thrust, 0.07, down), 0.0, -0.06)
	var shaft := Quaternion.from_euler(Vector3(lerpf(0.95 - 0.38 * moving - 0.58 * warn - 0.9 * ready + 0.035 * breath, 0.0, down), 0.10 + ready * 0.12 - 0.24 * down, 0))
	_rig.set_bone_pose_rotation(RIGHT_HAND, (hips * chest * shoulder * elbow).inverse() * shaft)

class HunterMesh:
	var rng := RandomNumberGenerator.new()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var triangles := PackedInt32Array()
	var rig: Skeleton3D
	var bone: int
	var origin: Vector3
	var skin: Color
	var hair: Color
	var pelt: Color
	var leather: Color
	var paint: Color

	func make(skeleton: Skeleton3D, clan: int) -> ArrayMesh:
		rig = skeleton
		skin = Color("9d6043").lerp(Color("d09770"), rng.randf())
		hair = Color("241b16").lerp(Color("513a27"), rng.randf())
		pelt = MANTLE[clan].darkened(rng.randf_range(0.0, 0.18))
		leather = Color("805433").lerp(Color("473125"), rng.randf())
		paint = PIGMENT[clan]
		_body(clan)
		_face(clan)
		for i in 2:
			_limbs(i, 2 * i - 1)
		_weapon()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_COLOR] = tints
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = triangles
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := ShaderMaterial.new()
		material.shader = HIDE_SHADER
		mesh.surface_set_material(0, material)
		return mesh

	func _attach(index: int) -> void:
		bone = index
		origin = rig.get_bone_global_rest(bone).origin

	func _triangle(a: int, b: int, c: int) -> void:
		triangles.append(a)
		triangles.append(b)
		triangles.append(c)

	func _loft(base: Vector3, rings: Array, tint: Color, sides := 10, shag := 0.0, frame := Basis.IDENTITY) -> void:
		var start := points.size()
		for row in rings.size():
			var r: Vector4 = rings[row]
			var slope: Vector4 = rings[mini(row + 1, rings.size() - 1)] - rings[maxi(0, row - 1)]
			for col in sides:
				var angle := TAU * col / sides
				var x := sin(angle)
				var z := -cos(angle)
				var grain := rng.randf_range(-1, 1)
				var width := 1.0 + grain * shag * 0.085
				var y := r.x + grain * shag * (2.2 if row == 0 else 0.38)
				var point := origin + base + frame * Vector3(x * r.y * width, y, r.w + z * r.z * width)
				var tangent := Vector3(-z * r.y, 0, x * r.z)
				var normal := Vector3(x * slope.y, slope.x, slope.w + z * slope.z).cross(tangent).normalized()
				points.append(point)
				normals.append(frame * normal)
				uv.append(Vector2(point.x + 0.61 * point.z, point.y - 0.39 * point.z))
				var color := tint.darkened(grain * (0.03 + shag * 0.19))
				color.a = shag
				tints.append(color)
				var cloth := 0.0
				if bone == HIP:
					cloth = smoothstep(1.0, 23.0, 93.0 - point.y) * 0.87
				bones.append(bone)
				bones.append(LEFT_LEG if point.x < 0 else RIGHT_LEG)
				bones.append(0)
				bones.append(0)
				weights.append(1.0 - cloth)
				weights.append(cloth)
				weights.append(0.0)
				weights.append(0.0)
				var a := start + row * sides + col
				var b := start + row * sides + (col + 1) % sides
				if row > 0:
					_triangle(a - sides, b - sides, a)
					_triangle(b - sides, b, a)
				if col > 0 and col < sides - 1:
					if row == 0:
						_triangle(start, b, a)
					elif row == rings.size() - 1:
						_triangle(a - col, a, b)

	func _taper(a: Vector3, b: Vector3, r: float, end: float, tint: Color, sides := 6, shag := 0.0) -> void:
		var axis := (b - a).normalized()
		var right := axis.cross(Vector3.BACK if absf(axis.z) < 0.95 else Vector3.LEFT).normalized()
		_loft(a, [Vector4(0, r, r, 0), Vector4(a.distance_to(b), end, end, 0)], tint, sides, shag, Basis(right, axis, right.cross(axis)))

	func _body(clan: int) -> void:
		_attach(HIP)
		_loft(Vector3.ZERO, [Vector4(-22, 23, 16, -1), Vector4(-8, 21, 14, 1), Vector4(5, 18, 12, 0), Vector4(11, 16, 11, 0)], leather, 20, 0.72)
		for i in 16:
			var angle := TAU * i / 16.0
			var out := Vector3(sin(angle), 0, cos(angle))
			var start := out * Vector3(18, 0, 12)
			var tip := out * Vector3(23, 0, 16) + Vector3(0, rng.randf_range(-28, -16), -1)
			_taper(start, tip, 3.4, 0.5, leather.darkened(rng.randf_range(-0.16, 0.23)), 5, 0.55)
		_attach(CHEST)
		_loft(Vector3.ZERO, [Vector4(-8, 18, 12, 0), Vector4(2, 17, 12, 0), Vector4(16, 18, 12, 0), Vector4(30, 22, 14, -1), Vector4(39, 22, 12, 0), Vector4(45, 12, 10, 0)], leather.lightened(0.08), 16, 0.35)
		_loft(Vector3.ZERO, [Vector4(37, 10, 9, -1), Vector4(46, 7.3, 7.1, -2), Vector4(55, 6, 6, -4)], skin.darkened(0.2))
		_loft(Vector3.ZERO, [Vector4(-6, 19.3, 13.8, 0), Vector4(-2, 18.8, 13.2, 0), Vector4(1, 18.5, 13.3, 0)], CORD, 16, 0.14)
		_taper(Vector3(-16, -5, -8), Vector3(14, 0, -10), 1.25, 0.83, leather.lightened(0.23))
		_loft(Vector3(-14, -7, -10), [Vector4(-9, 4, 3, 0), Vector4(-6, 6, 5, 0), Vector4(2, 4, 3, 0), Vector4(5, 2.7, 2, 0)], leather.darkened(0.22), 9, 0.22)
		_loft(Vector3.ZERO, [Vector4(29, 23, 16, 0), Vector4(36, 28, 17.5, 0), Vector4(42, 26, 15, 0), Vector4(48, 12, 12, -1), Vector4(49, 8, 8, -2)], pelt, 22, 0.91)
		for i in 36:
			var angle := TAU * i / 36.0
			var x := sin(angle)
			var z := cos(angle)
			var length := rng.randf_range(0, 8) + maxf(0, 12 * z) + maxf(0, 6 * x)
			var tip := Vector3(x * 25, 29 - length, z * 17)
			var start := Vector3(x * 24, 40, z * 14)
			_taper(start, tip, rng.randf_range(3, 5), 0.38, pelt.darkened(rng.randf_range(-0.2, 0.26)), 5, 0.92)
		for side in [-1, 1]:
			var knot := Vector3(0, 24, -18.3)
			_taper(Vector3(side * 11, 45, -12), Vector3(side * 8, 36, -18), 0.72, 0.56, CORD)
			_taper(Vector3(side * 8, 36, -18), knot, 0.62, 0.48, CORD)
			for j in 2 + clan % 3:
				var bead := knot + Vector3(side * (1.6 + j * 1.7), 2.6 + j * 2.4, -0.8)
				_taper(bead, bead + Vector3(side * 1.2, -4.7 + 0.5 * j, -0.7), 0.91, 0.15, BONE)
		_taper(Vector3(0, 25.5, -19), Vector3(0, 21, -19.3), 1.9, 0.74, paint)

	func _face(clan: int) -> void:
		_attach(HEAD)
		var beard := rng.randf_range(3.0, 8.0)
		var depth := rng.randf_range(0.94, 1.04)
		_loft(Vector3.ZERO, [Vector4(1, 3.8, 4.6, -4.5), Vector4(3.5, 6.2, 7.1, -2.4), Vector4(7.5, 7.1, 8.9, -0.1), Vector4(10, 7.8, 9.6, 0), Vector4(12, 7.7, 9.1, 0.2), Vector4(14.4, 8, 10.1, 0), Vector4(18, 7.8, 9.8, 0.3), Vector4(22, 6.4, 8.4, 1), Vector4(24, 3, 5, 1)], skin, 22)
		_loft(Vector3.ZERO, [Vector4(7.6, 1.4, 1.2, -9.9), Vector4(8.7, 2, 2.3, -10.6), Vector4(9.4, 1.43, 2.45 * depth, -11), Vector4(13, 1.1, 1.6, -9.2), Vector4(15, 0.95, 1.2, -8.9)], skin.darkened(0.05), 9)
		_loft(Vector3.ZERO, [Vector4(1.4 - beard, 1.9, 2.5, -8), Vector4(1.5, 5.7, 4.6, -6.9), Vector4(5.4, 7.2, 6.3, -4.1), Vector4(7.1, 7.3, 6.6, -2.3)], hair, 16, 0.48)
		_taper(Vector3(-2.7, 5.8, -10.6), Vector3(2.7, 5.8, -10.6), 0.48, 0.49, Color("794437"))
		_taper(Vector3(-2.8, 6.06, -11), Vector3(2.8, 6.06, -11), 0.18, 0.14, Color("301d17"))
		for side in [-1, 1]:
			var s := float(side)
			_loft(Vector3(s * 7.6, 8.4, -0.8), [Vector4(-1, 0.6, 0.8, 0), Vector4(1.1, 1.2, 1.7, 0), Vector4(4.4, 1.35, 1.8, 0), Vector4(5.4, 0.65, 1.2, 0)], skin.darkened(0.08), 7)
			if side > 0 or clan % 2 == 0:
				_taper(Vector3(s * 8.3, 8.1, -1.6), Vector3(s * 8.8, 3, -2), 0.65, 0.21, BONE)
			_taper(Vector3(s * 0.7, 8.3, -11.9), Vector3(s * 1.65, 8.3, -11.35), 0.33, 0.25, Color("44291d"))
			_taper(Vector3(s * 0.12, 7.2, -10.7), Vector3(s * 4.8, 5.6, -9.4), 0.66, 0.91, hair, 7, 0.12)
			var socket := Vector3(s * 3.21, 11.74, -8.47)
			_loft(socket, [Vector4(-1.3, 1.2, 0.55, 0), Vector4(0, 2.49, 1.2, 0), Vector4(1.6, 1.9, 1, 0)], skin.darkened(0.46), 10)
			_loft(socket, [Vector4(-0.48, 0.79, 0.35, -0.91), Vector4(0, 1.67, 0.62, -0.9), Vector4(0.54, 0.83, 0.36, -0.93)], Color("b19a7b"), 10)
			_loft(socket, [Vector4(-0.5, 0.33, 0.24, -1.32), Vector4(0, 0.67, 0.47, -1.32), Vector4(0.59, 0.44, 0.3, -1.32)], Color("221812"), 8)
			_taper(socket + Vector3(-0.19, 0.17, -1.77), socket + Vector3(-0.18, 0.26, -1.78), 0.095, 0.07, BONE, 4)
			_taper(Vector3(s * 0.7, 13, -9.65), Vector3(s * 5.9, 13.9, -6.8), 1.21, 1.13, skin.darkened(0.13), 9)
			_taper(Vector3(s * 0.81, 13.04, -10.75), Vector3(s * 5.8, 13.98, -8.1), 0.55, 0.4, hair, 7, 0.05)
			for j in 1 + clan % 3:
				_taper(Vector3(s * 2.9, 10.0 - j * 0.87, -9.03 + j * 0.18), Vector3(s * 6.5, 9.2 - j * 1.1, -5.3 + j * 0.28), 0.33, 0.24, paint)
			for j in 6:
				var x := s * (0.5 + j * 1.14)
				_taper(Vector3(x, 4.6 + j * 0.29, -10.15 + j * j * 0.106), Vector3(x * 0.73, 1.7 - beard + 0.15 * j * j + rng.randf_range(-1.0, 1.0), -10.3 + 0.12 * j * j), 1.04, 0.22, hair.darkened(rng.randf_range(-0.24, 0.25)), 5, 0.45)
		_loft(Vector3.ZERO, [Vector4(16.7, 8.2, 10.7, 0.3), Vector4(20, 8.5, 10.5, 0.6), Vector4(23.4, 6.7, 8.8, 0.8), Vector4(25.2, 3.4, 4.5, 1)], hair, 16, 0.62)
		var locks := rng.randf_range(0, 8)
		for j in 21:
			var a := -2.32 + j * 0.232
			var arc := Vector3(sin(a), 0, cos(a))
			var crown := Vector3(arc.x * 5, 23, arc.z * 6)
			var temple := Vector3(arc.x * 8.2, 15, arc.z * 10.7)
			var tip := Vector3(arc.x * 9.2, 4 - locks * maxf(0, arc.z) + rng.randf_range(-2, 3), arc.z * 10 + 3)
			var strand := hair.darkened(rng.randf_range(-0.23, 0.18))
			_taper(crown, temple, 1.56, 2.11, strand, 5, 0.48)
			_taper(temple, tip, 2.29, 0.22, strand, 5, 0.58)
		if clan % 2 != 0:
			_loft(Vector3.ZERO, [Vector4(16.2, 9.3, 11.9, 0.35), Vector4(18.5, 9.5, 11.8, 0.6)], paint.darkened(0.2), 18, 0.16)

	func _limbs(i: int, side: int) -> void:
		var leg := LEFT_LEG + 3 * i
		_attach(leg)
		_loft(Vector3.ZERO, [Vector4(-47, 5, 5, 0), Vector4(-40, 6.7, 7.4, -0.6), Vector4(-28, 7.8, 8.7, -1.1), Vector4(-9, 10, 11, 0), Vector4(6, 8, 9, 0)], leather.darkened(0.22), 10, 0.29)
		_attach(leg + 1)
		_loft(Vector3.ZERO, [Vector4(-44, 4.7, 5, 0), Vector4(-32, 5, 5.3, 0), Vector4(-15, 6.7, 7.2, 1.1), Vector4(-7, 6, 6.7, 1.3), Vector4(3, 5.8, 6.2, 0)], leather.darkened(0.09), 10, 0.26)
		_loft(Vector3.ZERO, [Vector4(-39, 6, 6.8, 0), Vector4(-28, 6.5, 6.9, 0), Vector4(-18, 8, 8, 1)], pelt.darkened(0.12), 10, 0.74)
		for j in 3:
			var height := -37 + 6 * j
			var radius := 6.7 + 0.51 * j
			_loft(Vector3.ZERO, [Vector4(height, radius, radius + 0.6, 0.4), Vector4(height + 1.5, radius, radius + 0.5, 0.4)], CORD.lightened(0.18), 10)
		_attach(leg + 2)
		_loft(Vector3.ZERO, [Vector4(-8, 5.8, 12.5, -6), Vector4(-5, 6.7, 13.8, -6), Vector4(-1, 6.4, 11.8, -5), Vector4(2, 5.8, 7.3, -1), Vector4(7, 5.6, 6, 0)], leather.darkened(0.3), 12, 0.09)
		var arm := LEFT_ARM + 3 * i
		_attach(arm)
		_loft(Vector3.ZERO, [Vector4(-34, 3.6, 4, 0), Vector4(-29, 4.6, 5.1, 0.4), Vector4(-19, 5.2, 6.2, -1.1), Vector4(-8, 6.4, 7, 0), Vector4(3, 5.8, 6, 0)], skin.darkened(0.09))
		_loft(Vector3.ZERO, [Vector4(-17, 7.8, 8.1, 0), Vector4(-5, 9.3, 10, 0), Vector4(3, 8.4, 8, 0), Vector4(6, 5.5, 6, 0)], pelt, 12, 0.83)
		_loft(Vector3.ZERO, [Vector4(-22, 5.9, 6.8, -0.86), Vector4(-19, 6.1, 7, -0.91)], paint)
		_attach(arm + 1)
		_loft(Vector3.ZERO, [Vector4(-29, 2.85, 3, 0), Vector4(-21, 3.4, 3.2, 0), Vector4(-10, 4.6, 5, -0.62), Vector4(-3, 4.7, 4.8, 0), Vector4(3, 3.5, 3.6, 0)], skin)
		_loft(Vector3.ZERO, [Vector4(-26, 3.8, 3.6, 0), Vector4(-16, 4.5, 4.6, -0.5), Vector4(-14, 4.8, 4.7, -0.5)], leather, 9, 0.14)
		for j in 3:
			var height := -25 + 4 * j
			var r := 4 + j * 0.46
			_loft(Vector3.ZERO, [Vector4(height, r, r, -0.34), Vector4(height + 1.1, r, r, -0.34)], CORD if j != 1 else paint, 9)
		_attach(arm + 2)
		_loft(Vector3.ZERO, [Vector4(-4, 2.4, 3.8, 0), Vector4(0, 3.2, 4.6, 0), Vector4(5.8, 2.8, 3.2, 0)], skin, 9)
		for j in 4:
			var z := -3.1 + j * 2.03
			var tip := Vector3(1.1, -9.8 + absf(j - 1.4), z * 1.22) if i == 0 else Vector3(-3.3, -2.0, z)
			var knuckle := Vector3(1.6 * side, -3.5, z)
			_taper(Vector3(1.4 * side, 0.4, z), knuckle, 1.22, 1.09, skin, 6)
			_taper(knuckle, tip, 1.08, 0.84, skin.darkened(0.05), 6)
		_taper(Vector3(-side * 1.5, 2, -2.6), Vector3(-side * 3.4, -2.4, -4.6), 1.5, 1.05, skin, 7)

	func _weapon() -> void:
		_attach(RIGHT_HAND)
		_taper(Vector3(0, 0, 78), Vector3(0, 0, -108), 1.52, 1.24, Color("805332"), 9)
		_taper(Vector3(0, 0, -97), Vector3(0, 0, -109), 1.76, 1.82, CORD, 8)
		for i in 6:
			_taper(Vector3(0, 0, -97 - i * 2), Vector3(0, 0, -98.1 - i * 2), 1.9, 1.95, BONE.darkened(0.25), 8)
		_loft(Vector3(0, 0, -107), [Vector4(0, 1.6, 0.94, 0), Vector4(3, 3.65, 1.2, 0), Vector4(8, 2.7, 1.14, 0), Vector4(18, 0.13, 0.12, 0)], Color("696661"), 6, 0.31, Basis(Vector3.RIGHT, -PI * 0.5))
