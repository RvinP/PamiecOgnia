extends Node3D

enum { HIP, CHEST, HEAD, LEFT_LEG, LEFT_SHIN, LEFT_FOOT, RIGHT_LEG, RIGHT_SHIN, RIGHT_FOOT,
	LEFT_ARM, LEFT_ELBOW, LEFT_HAND, RIGHT_ARM, RIGHT_ELBOW, RIGHT_HAND,
	KNUCKLES, FINGERS, TIPS, THUMB }

const PIGMENT := [Color("b95428"), Color("ad9465"), Color("d9b789"), Color("ded1b3"), Color("921f13"), Color("7e603a"), Color("b18c52")]
const MANTLE := [Color("a46532"), Color("997145"), Color("63574b"), Color("232429"), Color("50332a"), Color("322822"), Color("353e3b")]
const BRASS := Color("bd9554")
const FLINT := Color("636269")
const BONE := Color("d7bc8c")
const CORD := Color("513420")
const HIDE_SHADER := preload("res://game/human_hides.gdshader")
const UPPER_ARM := 31.0
const FOREARM := 32.0
const GRIP := Vector3(-1, -6, 0)
const PORTRAITS := {4: "res://.ai/portraits/slad.res", 5: "res://.ai/portraits/stol.res"}
const RED_HUNTER := "res://.ai/portraits/slad-armed.res"

static var _guard_meshes: Dictionary[Vector2i, ArrayMesh] = {}
static var _local_meshes: Dictionary[String, ArrayMesh] = {}

var _rig := Skeleton3D.new()
var _offset: float
var _still := false
var _armed := false
var _warning := 0.0
var _fall_pose: Array[Quaternion] = []

static func _local_mesh(path: String) -> ArrayMesh:
	if not _local_meshes.has(path):
		var mesh := load(path) as ArrayMesh if ResourceLoader.exists(path) else null
		_local_meshes[path] = mesh if mesh and mesh.get_surface_count() > 0 else null
	return _local_meshes[path]

func setup(clan: int, variation: int, equipped := true) -> void:
	_armed = equipped and clan >= 0
	var fitted := _local_mesh(RED_HUNTER) if _armed and clan == 4 else null
	var portrait := _local_mesh(PORTRAITS[clan]) if not fitted and PORTRAITS.has(clan) else null
	var sculpt := HunterMesh.new()
	sculpt.elder = clan == 5 and variation % 2 == 0
	sculpt.has_portrait = portrait != null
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
		_joint("elbow%d" % side, arm, Vector3.DOWN * UPPER_ARM)
		_joint("wrist%d" % side, arm + 1, Vector3.DOWN * FOREARM)
	if _armed:
		_joint("knuckles", LEFT_HAND, Vector3(-1.5, -6.5, 0))
		_joint("middle_digits", KNUCKLES, Vector3(1.81, -2.00, 0))
		_joint("distal_digits", FINGERS, Vector3(2.48, 0.66, 0))
		_joint("thumb", LEFT_HAND, Vector3(1.05, -2.46, -2.48))
	_rig.reset_bone_poses()
	var figure := MeshInstance3D.new()
	if fitted:
		figure.mesh = fitted
	elif _armed:
		var key := Vector2i(clan, variation)
		if not _guard_meshes.has(key):
			_guard_meshes[key] = sculpt.make(_rig, clan, true)
		figure.mesh = _guard_meshes[key]
	else:
		figure.mesh = sculpt.make(_rig, clan, false)
	figure.skin = _rig.create_skin_from_rest_transforms()
	figure.skeleton = NodePath("..")
	_rig.add_child(figure)
	if portrait:
		var socket := BoneAttachment3D.new()
		_rig.add_child(socket)
		socket.bone_idx = HEAD
		var head := MeshInstance3D.new()
		head.mesh = portrait
		if sculpt.elder:
			head.scale = Vector3(0.94, 1.05, 0.98)
		socket.add_child(head)
	pose("idle", 0.0)

func _joint(label: String, parent: int, pivot: Vector3) -> int:
	var index := _rig.add_bone(label)
	if parent >= 0:
		_rig.set_bone_parent(index, parent)
	_rig.set_bone_rest(index, Transform3D(Basis.IDENTITY, pivot))
	return index

func _turn(joint: int, pitch: float, yaw: float = 0.0, roll: float = 0.0) -> void:
	_rig.set_bone_pose_rotation(joint, Quaternion.from_euler(Vector3(pitch, yaw, roll)))

func pose(action: String, phase: float, dt := 1.0) -> void:
	if _still and action == "dead":
		return
	if action == "fall" and phase == 0.0:
		_fall_pose.clear()
		for joint in range(LEFT_ARM, _rig.get_bone_count()):
			_fall_pose.append(_rig.get_bone_pose_rotation(joint))
		return
	_still = action == "dead"
	var wounded := action == "hurt"
	var down := 1.0 if wounded or _still else 0.0
	if action == "fall":
		down = smoothstep(0.0, 0.7, phase)
	var t := phase + _offset
	var run := 1.0 if action == "chase" else 0.0
	var moving := 1.0 if run > 0.0 or action == "walk" else 0.0
	_warning = move_toward(_warning, 1.0 if action == "warn" else 0.0, dt * 5.5)
	var warn := smoothstep(0.0, 1.0, _warning)
	var ready := 0.0
	var thrust := 0.0
	if action == "stab":
		ready = smoothstep(0.0, 0.16, phase) * (1.0 - smoothstep(0.50, 0.88, phase))
		thrust = smoothstep(0.19, 0.38, phase) * (1.0 - smoothstep(0.41, 0.71, phase))
	var windup := ready - thrust
	warn *= 1.0 - ready
	var stride := t * (5.8 + 3.9 * run)
	var swing := sin(stride) * moving
	var breath := sin(t * (2.1 + run * 1.8)) * (1.0 - down)
	if wounded:
		breath = sin(t * 3.3) + 0.4 * sin(t * 5.2)
	var ground_pitch := -PI * 0.5 if wounded else PI * 0.5
	var collapse := sin(PI * down)
	var hip_y := 91.0 - moving * (3.0 + run * 4.0) - swing * swing * (3.0 + 2.0 * run) - 6.0 * thrust
	_rig.set_bone_pose_position(HIP, Vector3(1.7 * cos(stride) * moving, lerpf(hip_y, 14.0, down) - 12.0 * collapse, -23.0 * thrust))
	_turn(HIP, ground_pitch * down)
	var lean := -0.06 - run * 0.24 - moving * 0.06 - warn * 0.07 - thrust * 0.33 + windup * 0.06
	var twist := -0.08 - 0.14 * swing - windup * 0.6 - thrust * 0.34
	_turn(CHEST, lerpf(lean, 0.0, down) + 0.018 * breath - 0.32 * collapse, twist * (1.0 - down) + down * 0.14, 0.032 * swing)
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
	if _armed:
		var release := maxf(smoothstep(0.0, 0.55, warn), down)
		_turn(KNUCKLES, 0, 0, -0.69 * release)
		_turn(FINGERS, 0, 0, -1.11 * release)
		_turn(TIPS, 0, 0, -1.04 * release)
		_turn(THUMB, 0.12 * release, 1.48 * release, -0.14 * release)
		if down == 0.0:
			_spear_pose(moving, swing, breath, windup, thrust, warn)
			return
	_turn(LEFT_ARM, lerpf(0.04 + swing * (0.45 + 0.31 * run), 0.12, down), -0.15, -0.16 - down * 0.64 - collapse * 0.62)
	_turn(LEFT_ELBOW, lerpf(0.24 + 0.85 * run, 0.1, down), 0.0, 0.15 + down * 0.31)
	_turn(LEFT_HAND, 0, 0, -0.06)
	_turn(RIGHT_ARM, lerpf(-0.2 - swing * 0.23, 0.0 if wounded else 0.12, down), -0.11, 0.22 + 0.18 * down + collapse * 0.62)
	_turn(RIGHT_ELBOW, lerpf(1.38 + 0.28 * run, 0.07, down), 0.0, -0.06)
	if _armed:
		var fallen := Quaternion(Vector3.UP, -0.14)
		var lower := _rig.get_bone_global_pose(RIGHT_ELBOW).basis.get_rotation_quaternion()
		_rig.set_bone_pose_rotation(RIGHT_HAND, lower.inverse() * fallen)
		if not _fall_pose.is_empty():
			var ease := smoothstep(0.0, 0.32, phase)
			for i in _fall_pose.size():
				var joint := LEFT_ARM + i
				_rig.set_bone_pose_rotation(joint, _fall_pose[i].slerp(_rig.get_bone_pose_rotation(joint), ease))
			if ease >= 1.0:
				_fall_pose.clear()
	else:
		_turn(RIGHT_HAND, -0.12)

func _spear_pose(moving: float, swing: float, breath: float, windup: float, thrust: float, warn: float) -> void:
	var rear := _rig.get_bone_pose_position(HIP) + Vector3(28, 15 + breath + 1.6 * swing, -15 + 3.0 * swing)
	rear += Vector3(2, 3, 24) * windup + Vector3(-5, 7, -31) * thrust + Vector3.FORWARD * 6 * warn
	var pitch := 0.68 - moving * 0.33 + breath * 0.022
	pitch += (0.18 - pitch) * (windup + warn) + (0.07 - pitch) * thrust
	var yaw := 0.63 - 0.26 * windup - 0.47 * thrust - 0.46 * warn
	var axis := Basis.from_euler(Vector3(pitch, yaw, 0)).z
	var chest := _rig.get_bone_global_pose(CHEST)
	var span := 44.0 + windup * 7.0 - thrust * 20.0
	var brace := windup + thrust + warn
	var elbow := Vector3(1, -1.23 + 0.9 * brace, 0.63 - 0.53 * brace - 0.76 * thrust)
	_hold(RIGHT_ARM, chest, rear, axis, elbow)
	_hold(LEFT_ARM, chest, rear - span * axis, axis, Vector3(-1, -0.86, 0.42), warn)

func _hold(arm: int, chest: Transform3D, grip: Vector3, axis: Vector3, pole: Vector3, warn := 0.0) -> void:
	var start := chest * _rig.get_bone_pose_position(arm)
	var half := (grip - start) * 0.5
	var bend := pole.slide(half.normalized()).normalized()
	var forearm := bend * sqrt(maxf(0, UPPER_ARM * UPPER_ARM - half.length_squared())) - half
	var up := forearm.slide(axis).normalized()
	var palm := Basis(up.cross(axis), up, axis)
	var wrist := grip - palm * Vector3(GRIP.x * pole.x, GRIP.y, 0)
	if warn > 0.0:
		var lift := smoothstep(0.18, 1.0, warn)
		wrist = wrist.lerp(chest.origin + Vector3(-31, 41, -43), lift)
		palm = palm.slerp(Basis(Vector3.FORWARD, Vector3.DOWN, Vector3.LEFT), lift)
	var reach := wrist - start
	var along := reach.normalized()
	var projection := (reach.length_squared() + UPPER_ARM * UPPER_ARM - FOREARM * FOREARM) / (2.0 * reach.length())
	var height := sqrt(maxf(0, UPPER_ARM * UPPER_ARM - projection * projection))
	var elbow := along * projection + pole.slide(along).normalized() * height
	var upper := Quaternion(Vector3.DOWN, elbow.normalized())
	var lower := Quaternion(Vector3.DOWN, (reach - elbow).normalized())
	_rig.set_bone_pose_rotation(arm, chest.basis.get_rotation_quaternion().inverse() * upper)
	_rig.set_bone_pose_rotation(arm + 1, upper.inverse() * lower)
	_rig.set_bone_pose_rotation(arm + 2, lower.inverse() * palm.get_rotation_quaternion())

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

	var elder := false
	var has_portrait := false
	var build_width: float
	var torso: Array

	func make(skeleton: Skeleton3D, clan: int, equipped := true) -> ArrayMesh:
		rig = skeleton
		equipped = equipped and clan != -1
		skin = Color("754937").lerp(Color("ae8062"), rng.randf())
		if has_portrait:
			skin = Color("231a17").lerp(skin, 0.11)
		elif clan >= 4:
			skin = skin.lerp(Color("55463e"), 0.48)
		hair = Color("191614").lerp(Color("402c20"), rng.randf())
		pelt = MANTLE[clan].darkened(rng.randf_range(0.0, 0.12))
		leather = Color("865739").lerp(Color("503327"), rng.randf())
		paint = PIGMENT[clan]
		build_width = [0.91, 1.08, 0.96, 1.04, 0.94, 1.0, 1.0][clan]
		_body(clan)
		if not has_portrait:
			_attach(HEAD)
			preload("res://game/human_head.gd").build(self, clan)
			preload("res://game/human_hair.gd").build(self, clan)
		for i in 2:
			_leg(i, clan)
			_arm(i, clan, equipped)
		if equipped:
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

	func _vertex(point: Vector3, normal: Vector3, tint: Color, tag: float) -> void:
		point += origin
		points.append(point)
		normals.append(normal)
		uv.append(Vector2(point.x + 0.61 * point.z, point.y - 0.39 * point.z))
		tint.a = tag
		tints.append(tint)
		var cloth := 0.0
		var share := 0.0
		var joint := CHEST
		var blend := 0.0
		if bone == HIP:
			cloth = smoothstep(1.0, 26.0, 93.0 - point.y) * 0.87
			share = smoothstep(-8.0, 8.0, point.x)
		elif bone == LEFT_ARM or bone == RIGHT_ARM:
			var y := point.y - origin.y
			if y < -25:
				joint = bone + 1
				blend = 0.55 * smoothstep(25.0, 34.0, -y)
			else:
				blend = smoothstep(-10.0, 4.0, y) * (1.0 - smoothstep(16.0, 28.0, absf(point.x)))
		elif bone == LEFT_ELBOW or bone == RIGHT_ELBOW:
			joint = bone - 1
			blend = 0.52 * smoothstep(-6.0, 3.0, point.y - origin.y)
		bones.append(bone)
		bones.append(LEFT_LEG)
		bones.append(RIGHT_LEG)
		bones.append(joint)
		weights.append(1.0 - cloth - blend)
		weights.append(cloth * (1.0 - share))
		weights.append(cloth * share)
		weights.append(blend)

	func _join(start: int, row: int, col: int, sides: int) -> void:
		var a := start + row * sides + col
		var b := start + row * sides + (col + 1) % sides
		_triangle(a - sides, b - sides, a)
		_triangle(b - sides, b, a)

	func _loft(base: Vector3, rings: Array, tint: Color, sides := 10, shag := 0.0, frame := Basis.IDENTITY) -> void:
		var start := points.size()
		var roughness := 0.025 if shag == 0.94 else shag
		for row in rings.size():
			var r: Vector4 = rings[row]
			var slope: Vector4 = rings[mini(row + 1, rings.size() - 1)] - rings[maxi(0, row - 1)]
			for col in sides:
				var angle := TAU * col / sides
				var x := sin(angle)
				var z := -cos(angle)
				var grain := rng.randf_range(-1, 1)
				var width := 1.0 + grain * roughness * 0.085
				var y := r.x + grain * roughness * (2.2 if row == 0 else 0.38)
				var point := base + frame * Vector3(x * r.y * width, y, r.w + z * r.z * width)
				var tangent := Vector3(-z * r.y, 0, x * r.z)
				var normal := Vector3(x * slope.y, slope.x, slope.w + z * slope.z).cross(tangent).normalized()
				_vertex(point, frame * normal, tint.darkened(grain * (0.03 + roughness * 0.19)), shag)
				var a := start + row * sides + col
				var b := start + row * sides + (col + 1) % sides
				if row > 0:
					_join(start, row, col, sides)
				if col > 0 and col < sides - 1:
					if row == 0:
						_triangle(start, b, a)
					elif row == rings.size() - 1:
						_triangle(a - col, a, b)

	func _taper(a: Vector3, b: Vector3, r: float, end: float, tint: Color, sides := 6, shag := 0.0) -> void:
		var axis := (b - a).normalized()
		var right := axis.cross(Vector3.BACK if absf(axis.z) < 0.95 else Vector3.LEFT).normalized()
		_loft(a, [Vector4(0, r, r, 0), Vector4(a.distance_to(b), end, end, 0)], tint, sides, shag, Basis(right, axis, right.cross(axis)))

	func _sweep(path: Array, tint: Color, tag: float, face := Vector3.BACK, depth := 1.0, sides := 7) -> void:
		var start := points.size()
		for row in path.size():
			var p: Vector4 = path[row]
			var d: Vector4 = path[mini(row + 1, path.size() - 1)] - path[maxi(row - 1, 0)]
			var axis := Vector3(d.x, d.y, d.z)
			var slope := d.w / axis.length()
			axis = axis.normalized()
			var right := axis.cross(face).normalized()
			var outward := right.cross(axis)
			for col in sides:
				var a := TAU * col / sides
				var u := sin(a)
				var v := -cos(a)
				var point := Vector3(p.x, p.y, p.z) + p.w * (right * u + outward * v * depth)
				var normal := (right * u + outward * v / depth - axis * slope).normalized()
				_vertex(point, normal, tint.darkened(rng.randf_range(-0.04, 0.05)), tag)
				if row > 0:
					_join(start, row, col, sides)
				if col > 0 and col < sides - 1:
					var root := start + row * sides
					if row == 0:
						_triangle(root, root + col + 1, root + col)
					elif row == path.size() - 1:
						_triangle(root, root + col, root + col + 1)

	func _surface(start: int, rows: int, cols: int, closed: bool) -> void:
		for row in rows:
			var root := start + row * cols
			for col in cols:
				var index := root + col
				var left := (col + cols - 1) % cols if closed else maxi(col - 1, 0)
				var right := (col + 1) % cols if closed else mini(col + 1, cols - 1)
				var across := points[root + right] - points[root + left]
				var up := points[index + (cols if row < rows - 1 else 0)] - points[index - (cols if row > 0 else 0)]
				normals[index] = up.cross(across).normalized()
				if row > 0 and (closed or col < cols - 1):
					_join(start, row, col, cols)

	func _ring(at: Vector3, radius: float, thickness: float, tint: Color, tag: float) -> void:
		var start := points.size()
		for row in 16:
			var a := TAU * row / 16
			var radial := Vector3(sin(a), cos(a), 0)
			for col in 6:
				var b := TAU * col / 6
				var normal := radial * cos(b) + Vector3.FORWARD * sin(b)
				_vertex(at + radial * radius + normal * thickness, normal, tint, tag)
				if row > 0:
					_join(start, row, col, 6)
				else:
					_triangle(start + 90 + col, start + 90 + (col + 1) % 6, start + col)
					_triangle(start + 90 + (col + 1) % 6, start + (col + 1) % 6, start + col)

	func _chest_point(a: float, y: float, lift: float) -> Vector3:
		var section: Vector4 = torso[0]
		for index in range(1, torso.size()):
			var next: Vector4 = torso[index]
			if next.x >= y:
				section = section.lerp(next, (y - section.x) / (next.x - section.x))
				break
			section = next
		var x := sin(a)
		var z := -cos(a)
		var side := absf(x)
		var ridge := smoothstep(0.03, 0.18, side) * (1.0 - smoothstep(0.52, 0.98, side))
		var pec := smoothstep(23.0, 26.0, y - 3.0 * side) * (1.0 - smoothstep(31.0, 40.0, y))
		var belly := smoothstep(0.0, 8.0, y) * (1.0 - smoothstep(20.0, 26.0, y))
		var relief := ridge * (2.25 * pec + belly * (0.82 + 0.33 * cos(y * 1.08 + x)))
		var flank := smoothstep(0.44, 0.89, side) * belly
		relief += flank * (0.68 + 0.32 * sin(y * 1.18 - side * 6.0))
		if z > 0:
			relief = ridge * (0.96 + 1.45 * pec) - 0.47 * (1.0 - smoothstep(0.01, 0.13, side))
		var collar := 0.72 * exp(-pow(y - 38.1 - 2.8 * side, 2)) * ridge
		return Vector3(x * (section.y * build_width + lift + 0.46 * flank), y, section.w + z * (section.z + relief + collar + lift))

	func _body(clan: int) -> void:
		_attach(HIP)
		if clan != -1:
			_skirt(clan)
		else:
			_loft(Vector3.ZERO, [Vector4(-11, 18, 12, 1), Vector4(-3, 19, 13, 1), Vector4(10, 16, 11, 0)], Color("312f29"), 20, 0.23)
		_attach(CHEST)
		torso = [Vector4(-10, 18.3, 12, 0), Vector4(0, 16.9, 11.6, 0), Vector4(7, 15.5, 11, 0),
			Vector4(16, 16.2, 11.9, 0), Vector4(24, 19.8, 12.7, -0.5), Vector4(29, 21, 13.1, -0.7),
			Vector4(35, 23.4, 12.5, -0.1), Vector4(40, 24.6, 10.1, 0), Vector4(43, 20, 8, 0),
			Vector4(46, 10.1, 7, -0.9), Vector4(49, 6.7, 6.1, -2)]
		var jacket := clan == -1
		var wrap := clan == 0 or clan == 2
		var start := points.size()
		for row in 56:
			var y := lerpf(-10.0, 48.5, row / 55.0)
			for col in 64:
				var a := TAU * col / 64
				var crease := sin(7.0 * a + y * 0.15) * 0.35 + sin(1.5 * y + sin(a) * 3.0) * 0.4
				var shade := 0.14 * (1.0 - smoothstep(1.0, 14.0, y)) + 0.12 * smoothstep(36.0, 46.0, y)
				var fabric := jacket or (wrap and y < 36.0 + 2.1 * sin(a))
				var color := pelt.darkened(0.1 - crease * 0.14) if fabric else skin.darkened(0.06 * crease)
				var lift := 1.1 + crease if fabric else 0.0
				_vertex(_chest_point(a, y, lift), Vector3.ZERO, color.darkened(shade), 0.39 if fabric else 0.0)
		_surface(start, 56, 64, true)
		var neck := skin.darkened(0.39 if has_portrait else 0.14)
		_loft(Vector3.ZERO, [Vector4(39, 10, 8, -0.6), Vector4(44, 7.6, 6.8, -1.5), Vector4(49, 6.2, 5.9, -2.7), Vector4(54.5, 6.3, 6, -3.4)], neck, 24)
		for side in [-1, 1]:
			var s := float(side)
			_taper(Vector3(2.4 * s, 40, -8.1), Vector3(5.2 * s, 51, -5.3), 0.76, 0.43, neck, 8)
			if not jacket:
				_sweep([Vector4(0.8 * s, 38, -10.8, 0.15), Vector4(7 * s, 38.8, -10.1, 0.58),
					Vector4(15 * s, 39.9, -7.3, 0.46), Vector4(21 * s, 40, -3, 0.16)], skin.darkened(0.06), 0, Vector3.UP)
		match clan:
			-1:
				_jacket()
			0:
				_sash(1, 1, 6.8, pelt.lightened(0.1), 0.57, true)
				_sash(-1, -1, 2.6, leather, 0.23, true)
			1:
				_sash(1, 1, 5.0, pelt, 0.4)
			2:
				for side in [-1, 1]:
					_sash(side, -side, 3.8, Color("9c7d5e"), 0.61, true)
			3:
				_feathers()
			4:
				_sash(1, 1, 3.4, pelt, 0.5)
			5:
				_sash(-1, -1, 5.6, pelt, 0.68)
				_winter_hide()
		_belt(clan)
		if not jacket:
			_necklace(clan)

	func _skirt(clan: int) -> void:
		var reeds := clan == 1
		var length: float = [36, 27, 38, 29, 25, 32][clan]
		var start := points.size()
		var cols := 96 if reeds else 48
		for row in 8:
			var t := row / 7.0
			for col in cols:
				var a := TAU * col / cols
				var fold := sin(a * 11 + t) * 0.76 + cos(a * 6 - 1.8 * t) * 0.59
				var edge := 6.0 * sin(a + clan * 1.8) + 2.8 * sin(3.0 * a + clan) + rng.randf_range(-2.7, 2.7)
				if reeds:
					fold = 0.8 if col % 2 == 0 else -0.6
					edge = sin(7 * a) + rng.randf_range(-1.3, 1.3)
				var y := lerpf(-length + edge, 9.0, t)
				var radius := (1.0 - t) * 4.0 + fold + sin(t * PI) * 1.7
				radius *= 1.0 - smoothstep(-14.0, -5.0, y)
				var point := Vector3(sin(a) * (18.7 + radius), y, -cos(a) * (12.6 + radius) + 0.5)
				var shade := 0.1 * fold - 0.23 * t + rng.randf_range(-0.07, 0.07)
				_vertex(point, Vector3.ZERO, pelt.darkened(-shade), 0.38 if reeds else 0.52)
		_surface(start, 8, cols, true)
		if reeds:
			for i in 3:
				var y := -6.0 + 2.7 * i
				_loft(Vector3.ZERO, [Vector4(y, 23.2, 17.1, 0.5), Vector4(y + 1.2, 23.0, 17, 0.5)], CORD.lightened(0.18), 28, 0.13)
			return
		for panel in 2:
			start = points.size()
			for row in 6:
				var t := row / 5.0
				for col in 16:
					var u := col / 15.0
					var a := panel * PI + (u - 0.5) * 1.89 + 0.6 * t - 0.38
					var hem := -length + 9.0 * u + 3.8 * sin(5.0 * u + clan) + rng.randf_range(-2, 2)
					var y := lerpf(hem, 8.6, t)
					var fold := 1.1 * sin(u * 18 + t * 1.2) + 0.35 * sin(u * 31)
					var r := 4.4 * (1.0 - t) + 1.8 * sin(t * PI) + fold + 1.3
					r = lerpf(r, 0.32, smoothstep(-14.0, -5.0, y))
					var point := Vector3(sin(a) * (18.7 + r), y, -cos(a) * (12.6 + r) + 0.5)
					_vertex(point, Vector3.ZERO, pelt.lightened(0.09).darkened(0.12 * t - 0.08 * fold), 0.66)
			_surface(start, 6, 16, false)

	func _sash(top: int, bottom: int, half: float, tint: Color, tag: float, over_wrap := false) -> void:
		var reed := tag == 0.4
		var strap := tag < 0.35
		var cols := 19 if reed else 11
		var ends := PackedVector3Array()
		for back in 2:
			var start := points.size()
			for row in 18:
				var t := row / 17.0
				var y := 0.4 + t * 42.0
				var x := lerpf(-bottom * 11.0, top * 12.2, t)
				for col in cols:
					var u := col / float(cols - 1)
					var edge := absf(u - 0.5) * 2.0
					var crease := 0.23 * sin(16 * u + t * 2) + rng.randf_range(-0.17, 0.17)
					if reed:
						crease = 0.54 if col % 2 else -0.23
					elif strap:
						crease *= 0.24
					var offset := (u * 2 - 1) * half
					if not strap and not reed:
						offset += rng.randf_range(-0.66, 0.66) * edge
					var angle := asin(clampf(x / (18.7 * build_width), -0.9, 0.9))
					angle = (PI - angle if back else angle) + offset / 17.5
					var height := 1.45 + crease + (1.24 if strap or over_wrap else 0.0)
					if strap and (top == 1 or over_wrap):
						height += 0.9
					var point := _chest_point(angle, y, height)
					var color := tint.darkened(-0.19 * crease - 0.12 * pow(edge, 5))
					if strap and (col == 1 or col == cols - 2):
						color = color.lightened(0.18 if row % 2 else 0.06)
					_vertex(point, Vector3.ZERO, color, tag)
					if row == 17 and col * 2 == cols - 1:
						ends.append(point)
			_surface(start, 18, cols, false)
		var a := ends[0]
		var b := ends[1]
		_sweep([Vector4(a.x, a.y - 0.6, a.z, half * 0.79), Vector4(a.x, 45, -4, half * 0.89),
			Vector4(a.x, 46, 0, half * 0.86), Vector4(b.x, 45, 4, half * 0.88),
			Vector4(b.x, b.y - 0.6, b.z, half * 0.79)], tint, tag, Vector3.UP, 0.22, 10)
		if reed:
			for t: float in [0.23, 0.29, 0.61, 0.66, 0.92]:
				var angle := asin(lerpf(-11, 12.2, t) / (18.7 * build_width))
				var last := Vector3.ZERO
				for i in 6:
					var point := _chest_point(angle + (i - 2.5) * 0.119, 0.4 + 42.0 * t - (i - 2.5) * 1.16, 2.27)
					if i:
						_taper(last, point, 0.4, 0.42, CORD, 5, 0.12)
					last = point

	func _winter_hide() -> void:
		var side := 1.0 if elder else -1.0
		var shoulder := Vector3(side * 16.8, 0, 0)
		_loft(shoulder, [Vector4(33, 12.3, 12.6, 0), Vector4(41, 13.9, 12.5, 0),
			Vector4(46, 10, 9.4, 0), Vector4(48, 6, 5, 0)], pelt, 26, 0.71)
		for j in 64:
			var a := TAU * j / 64
			var x := sin(a)
			var z := -cos(a)
			var y := rng.randf_range(42, 47)
			var tip := rng.randf_range(24, 35) - 5.0 * z
			var color := pelt.lerp(leather, rng.randf_range(0.0, 0.26)).darkened(rng.randf_range(-0.15, 0.34))
			_sweep([Vector4(shoulder.x + x * 7, y, z * 7, 1.2),
				Vector4(shoulder.x + x * 14, 39, z * 13.7, 2.45),
				Vector4(shoulder.x + x * 15, 35, z * 14.6, 1.68),
				Vector4(shoulder.x + x * 16 + z * 2, tip, z * 15 - x, 0.09)], color, 0.73, Vector3(x, 0, z), 0.36, 5)

	func _feathers() -> void:
		_loft(Vector3.ZERO, [Vector4(29, 23, 15.3, 0), Vector4(36, 27, 16, 0),
			Vector4(41, 24, 14, 0), Vector4(46, 13, 10, 0)], pelt, 28, 0.59)
		for layer in 2:
			var count := 30 - layer * 6
			for i in count:
				var a := (i + layer * 0.4) * TAU / count
				var x := sin(a)
				var z := -cos(a)
				var face := Vector3(x, 0, z)
				var length := rng.randf_range(13, 20) + maxf(0, 7 * z) + absf(x) * 5.0
				var y := 39.5 + layer * 6
				var spread := 25.7 - 10.0 * layer
				var width := rng.randf_range(2.6, 3.9)
				var tip := Vector3(x * 31 + z * 4, y - length, z * 18.8 - x * 4)
				var mid := Vector3(x * 29.0 + z * 1.9, y - length * 0.48, z * (17.7 + layer) - x * 1.9)
				var color := pelt.lerp(Color("564b3e"), rng.randf_range(0, 0.43)).darkened(rng.randf_range(-0.15, 0.28))
				_sweep([Vector4(x * spread, y, z * (14.2 - layer * 4), 1.7),
					Vector4(mid.x, mid.y, mid.z, width), Vector4(tip.x - z, tip.y + 3, tip.z + x, width * 0.68),
					Vector4(tip.x, tip.y, tip.z, 0.22)], color, 0.47, face, 0.14, 8)
				_taper(mid + face * 0.47, tip, 0.17, 0.04, color.lightened(0.1), 4, 0.18)

	func _necklace(clan: int) -> void:
		var drop: float = [26, 30, 25, 23, 29, 23][clan]
		var front := -19.2 if clan == 3 else -17.3
		var knot := Vector3(0, drop, front)
		for side in [-1, 1]:
			var s := float(side)
			var bend := Vector3(s * 7.2, 36, front + 1.1)
			var start := Vector3(s * 8.5, 45, -7)
			_taper(start, bend, 0.46, 0.36, CORD, 6, 0.1)
			_taper(bend, knot, 0.38, 0.42, CORD, 6, 0.1)
			var beads := 6 if clan in [0, 2, 5] else 3
			for i in beads:
				var t := (i + 0.45) / beads
				var point := knot.lerp(bend, t)
				var tint := paint if i % 3 == 1 else BONE.darkened(rng.randf_range(0.03, 0.28))
				_taper(point, point + (bend - knot).normalized() * 1.06, 0.77, 0.64, tint, 7, 0.13)
				if clan == 5 and i % 2 == 0:
					_sweep([Vector4(point.x, point.y, point.z, 0.89), Vector4(point.x, point.y - 2.4, point.z - 0.38, 0.71),
						Vector4(point.x + 0.55 * s, point.y - 4.3, point.z, 0.14)], BONE.darkened(0.18), 0.16, Vector3.RIGHT)
		if clan == 0 or clan == 4:
			_ring(knot + Vector3.DOWN * 2.45, 2.46, 0.68, BONE, 0.16)
			_taper(knot, knot + Vector3.DOWN * 3, 0.49, 1.1, paint, 7, 0.22)
		elif clan == 3:
			_sweep([Vector4(0, drop, front, 1.1), Vector4(0.4, drop - 4, front, 1.8),
				Vector4(-0.1, drop - 7, front, 1.1), Vector4(-1.9, drop - 10, front, 0.21)], BONE, 0.13)
			for i in 3:
				_taper(knot + Vector3(0.2, -2.8 - i * 1.5, -1.3), knot + Vector3(0.2, -2.8 - i * 1.5, -1.85), 0.47, 0.38, CORD, 6, 0.1)
		elif clan == 2:
			_flake(knot, 0.45, Basis(Vector3.RIGHT, PI))
		elif clan == 1:
			_sweep([Vector4(0, drop, front, 0.65), Vector4(0, drop - 5, front, 0.62),
				Vector4(1.3, drop - 6, front, 0.55), Vector4(2.7, drop - 5.6, front, 0.47),
				Vector4(2.5, drop - 3.3, front, 0.07)], BONE, 0.14)

	func _belt(clan: int) -> void:
		_loft(Vector3.ZERO, [Vector4(-5.3, 20.5, 15.2, 0), Vector4(-4.2, 20.6, 15.4, 0),
			Vector4(-0.6, 19.4, 14.8, 0), Vector4(0, 19.2, 14.6, 0)], CORD, 24, 0.18)
		for i in 2:
			var h := -4.7 + 3.7 * i
			_loft(Vector3.ZERO, [Vector4(h, 20.8 - i, 15.6 - i * 0.36, 0),
				Vector4(h + 0.68, 20.7 - i, 15.5 - i * 0.36, 0)], leather.lightened(0.18), 24, 0.12)
		var modern := clan == -1
		var pouch := Vector3(-13.7, -5, -11.9)
		_loft(pouch, [Vector4(-9, 3.5, 2.6, 0), Vector4(-7, 5.2, 4.3, 0), Vector4(-2, 5.5, 4.2, 0),
			Vector4(2, 4.7, 3.5, 0), Vector4(4, 4.1, 2.4, 0)], leather.darkened(0.21), 12, 0.2)
		_loft(pouch + Vector3(0, 0, -1), [Vector4(-4.5, 4.2, 3.9, 0), Vector4(-2, 5.5, 4, 0),
			Vector4(3, 4.8, 3, 0)], leather, 12, 0.17)
		_taper(pouch + Vector3(0, -2, -4.4), pouch + Vector3(0, -2, -5.5), 1, 0.84, BRASS if modern else BONE, 9, 0.94 if modern else 0.12)
		if modern:
			_ring(Vector3(0, -2.5, -15.6), 2.6, 0.45, BRASS, 0.94)
		else:
			_taper(Vector3(-3.6, -3.4, -15.5), Vector3(3.6, -1.6, -15.7), 0.95, 0.66, BONE, 8, 0.18)
		if clan == 2:
			for i in 3:
				_flake(Vector3(7 + 2.8 * i, -3, -14.6 + i), 0.64 - i * 0.07, Basis(Vector3.BACK, 0.26 - i * 0.25))
			_taper(Vector3(5, -1, -16), Vector3(15, -1.2, -13.1), 1.3, 1.1, leather, 7, 0.16)

	func _jacket() -> void:
		for side in [-1, 1]:
			_sash(side, side, 2.15, leather, 0.16)
			var s := float(side)
			for i in 2:
				var angle := 0.08 * s if i == 0 else PI + 0.82 * s
				var last := _chest_point(angle, -7.0, 1.86)
				for j in 17:
					var point := _chest_point(angle, -4.5 + 2.89 * j, 1.86)
					_taper(last, point, 0.28, 0.26, pelt.lightened(0.12), 5, 0.21)
					last = point
			for j in 4:
				var t := 0.22 + 0.17 * j
				var angle := asin(s * lerpf(-11, 12.2, t) / 18.7)
				var point := _chest_point(angle, t * 42.0 + 0.4, 2.83)
				_taper(point, point + Vector3.FORWARD * 0.52, 0.61, 0.52, BRASS, 8, 0.94)
			var pocket := Vector3(11.9 * s, 19, -11)
			_loft(pocket, [Vector4(-7, 3.9, 2.2, 0), Vector4(-6, 5, 3.1, 0),
				Vector4(3, 5.4, 3, 0), Vector4(5, 4.6, 2.2, 0)], pelt.lightened(0.05), 10, 0.29)
			_taper(pocket + Vector3(-4, 2, -2.5), pocket + Vector3(4, 2, -2.5), 0.7, 0.73, pelt.darkened(0.33), 7, 0.23)
		var clasp := Vector3(0, 21, 16.3)
		_taper(clasp + Vector3.FORWARD * 1.3, clasp, 3.7, 3.6, CORD, 14, 0.14)
		_ring(clasp, 2.9, 0.46, BRASS, 0.94)
		_taper(clasp + Vector3.DOWN * 2, clasp + Vector3.UP * 2, 0.82, 0.82, BRASS, 10, 0.94)
		_loft(Vector3.ZERO, [Vector4(41, 15, 10.8, 0), Vector4(44, 12, 9.7, 0),
			Vector4(46.3, 10.7, 8.1, 0)], pelt.darkened(0.19), 22, 0.32)

	func _leg(i: int, clan: int) -> void:
		var leg := LEFT_LEG + 3 * i
		var side := 2 * i - 1
		var boot := clan == -1
		var trouser := Color("44413b") if boot else skin.darkened(0.15)
		var tag := 0.36 if boot else 0.0
		_attach(leg)
		_loft(Vector3.ZERO, [Vector4(-46, 4.6, 4.8, -0.5), Vector4(-43, 5.9, 6.2, -1.1),
			Vector4(-39, 6.3, 6.8, -0.5), Vector4(-34, 6.8, 7.9, -0.8), Vector4(-25, 8.4, 9.6, -1.3),
			Vector4(-15, 9.3, 10.5, -0.65), Vector4(-6, 9.8, 11.3, 0.6), Vector4(6, 8, 9, 0)], trouser, 16, tag)
		if not boot:
			_loft(Vector3.ZERO, [Vector4(-17, 9.7, 11.3, -0.6), Vector4(-9, 10.2, 12.1, 0),
				Vector4(6, 9, 11, 0)], leather.darkened(0.38), 12, 0.24)
		_attach(leg + 1)
		_loft(Vector3.ZERO, [Vector4(-44, 3.9, 4.8, 0), Vector4(-39, 4, 4.2, 0),
			Vector4(-34, 3.6, 4.5, 0.7), Vector4(-27, 4.6, 5.1, 1), Vector4(-18, 5.9, 6.7, 1.5),
			Vector4(-12, 6.3, 7.1, 1.4), Vector4(-6, 5.6, 6.2, 0.4), Vector4(3, 5.1, 5.6, -0.6)], trouser, 14, tag)
		if boot:
			_loft(Vector3.ZERO, [Vector4(-43, 5.1, 5.4, 0), Vector4(-36, 5.7, 6.3, 0), Vector4(-32, 5.1, 5.9, 0.4),
				Vector4(-25, 6.2, 6.5, 1), Vector4(-21, 6.9, 7.6, 1)], CORD, 14, 0.21)
			for j in 4:
				var y := -36 + 3 * j
				_taper(Vector3(-3, y, -5.3), Vector3(3, y + 2, -5.4), 0.35, 0.32, leather.lightened(0.12), 5, 0.15)
				_taper(Vector3(3, y, -5.3), Vector3(-3, y + 2, -5.4), 0.35, 0.32, leather.lightened(0.12), 5, 0.15)
		elif clan == 2 or clan == 5:
			for j in 3:
				var y := -36.0 + 2.6 * j
				_loft(Vector3.ZERO, [Vector4(y, 4.36, 5, 0.7), Vector4(y + 1.8, 4.48, 5.2, 0.7)], leather, 12, 0.19)
		_attach(leg + 2)
		if boot:
			_loft(Vector3.ZERO, [Vector4(-8, 6.2, 13.2, -6.8), Vector4(-6.3, 6.6, 13.6, -6.8),
				Vector4(-5.4, 6.5, 13.5, -6.8)], Color("242220"), 18, 0.09)
			_loft(Vector3.ZERO, [Vector4(-5.8, 6.3, 13.4, -6.7), Vector4(-3.6, 6.4, 13.4, -6.7),
				Vector4(-1.6, 5.8, 11.8, -5.5), Vector4(1, 5.3, 7.4, -1.5), Vector4(7, 5.3, 6, 0)], CORD, 18, 0.15)
		else:
			_loft(Vector3.ZERO, [Vector4(-7.9, 4.5, 9.4, -4.8), Vector4(-6.5, 5.2, 11, -5.4),
				Vector4(-4.3, 5.4, 10.5, -5.2), Vector4(-2.2, 4.6, 8.9, -3.8),
				Vector4(0.5, 4.1, 5.9, -0.9), Vector4(4, 3.6, 4.2, 0)], skin.darkened(0.17), 16)
			for j in 5:
				var x := side * (-3.82 + 1.99 * j)
				var tip := -19.4 + j * 0.26 + 0.12 * j * j
				var r := 1.35 - j * 0.125
				_sweep([Vector4(x * 0.8, -5.9, -11, 1.29), Vector4(x, -6.1, tip + 1, r),
					Vector4(x, -6.37, tip, r * 0.62)], skin.darkened(0.15), 0, Vector3.UP)

	func _arm(i: int, clan: int, equipped: bool) -> void:
		var arm := LEFT_ARM + 3 * i
		var coat := clan == -1
		var bulk := build_width + (0.16 if coat else 0.0)
		var tint := pelt if coat else skin.darkened(0.04)
		var tag := 0.39 if coat else 0.0
		_attach(arm)
		_loft(Vector3.ZERO, [Vector4(-34, 3.5, 3.8, 0.65), Vector4(-31, 4.4, 4.9, 0.8),
			Vector4(-28, 4.5 * bulk, 5.1 * bulk, 0.5), Vector4(-24, 4.9 * bulk, 6.0 * bulk, -0.24),
			Vector4(-20, 5.6 * bulk, 6.75 * bulk, -0.63), Vector4(-16, 5.75 * bulk, 6.87 * bulk, -0.53),
			Vector4(-12, 5.66 * bulk, 6.54 * bulk, -0.24), Vector4(-8, 6.76 * bulk, 7.76 * bulk, -0.33),
			Vector4(-5, 7.23 * bulk, 8.36 * bulk, -0.23), Vector4(-2, 7.46 * bulk, 8.37 * bulk, -0.1),
			Vector4(1, 6.71 * bulk, 7.34 * bulk, 0), Vector4(2.8, 5.43 * bulk, 5.82 * bulk, 0),
			Vector4(4.1, 2.1 * bulk, 2.8 * bulk, 0)], tint, 24, tag)
		if clan == 4 and i == 0:
			_handprint()
		elif coat:
			_loft(Vector3.ZERO, [Vector4(-28, 6, 6.3, 0), Vector4(-26, 6.7, 7.1, 0),
				Vector4(-24, 6.4, 7.6, 0), Vector4(-23, 6.8, 7.9, 0)], pelt.lightened(0.07), 16, 0.42)
		elif clan in [1, 2, 4]:
			for j in 4:
				var y := -22.0 + 1.26 * j
				_loft(Vector3.ZERO, [Vector4(y, 5.9 * bulk, 7.1 * bulk, -0.4),
					Vector4(y + 1, 5.96 * bulk, 7.2 * bulk, -0.4)], leather if j % 2 else paint, 14, 0.14)
		_attach(arm + 1)
		_loft(Vector3.ZERO, [Vector4(-34, 2.6, 3.1, 0), Vector4(-31, 2.9, 3.2, 0),
			Vector4(-26, 2.88, 3.25, 0), Vector4(-20, 3.65, 3.92, -0.24), Vector4(-13, 4.4, 4.9, -0.5),
			Vector4(-7, 5.1, 5.45, -0.6), Vector4(-3, 4.8, 4.97, 0), Vector4(3.3, 3.79, 4.2, 0.4)], tint, 14, tag)
		if coat or i == 1 or clan in [1, 2]:
			_loft(Vector3.ZERO, [Vector4(-29, 3.58, 3.96, 0), Vector4(-24, 3.9, 4.1, -0.22),
				Vector4(-17, 4.73, 4.9, -0.3), Vector4(-12, 5.13, 5.51, -0.55)], leather.darkened(0.24), 14, 0.18)
			for j in 5:
				var y := -28.0 + 3.35 * j
				var r := 3.93 + 0.37 * j
				_loft(Vector3(0, y, -0.3), [Vector4(0, r, r + 0.46, 0), Vector4(1.38, r + 0.13, r + 0.47, 0)],
					leather.lightened(0.19) if j % 2 else CORD, 14, 0.14, Basis(Vector3.BACK, 0.06 if j % 2 else -0.075))
			if coat:
				_taper(Vector3(0, -23, -3.8), Vector3(0, -23, -5.6), 3.08, 2.95, BRASS, 16, 0.94)
				_taper(Vector3(0, -23, -5.6), Vector3(0, -23, -5.9), 2.49, 2.46, Color("242f2d"), 16, 0.17)
				_taper(Vector3(-1, -24.8, -6), Vector3(1, -21.2, -6), 0.43, 0.11, BRASS, 6, 0.94)
		_attach(arm + 2)
		if equipped:
			_grip(2 * i - 1)
		else:
			_open_hand(i == 0)

	func _handprint() -> void:
		var start := points.size()
		for row in 21:
			var y := -17.5 + row * 0.96
			for col in 22:
				var u := (col - 10.5) * 0.72
				var a := -0.76 + u / 7.4
				var r := 5.35 + 1.75 * smoothstep(-16, -3, y) - 0.98 * smoothstep(-2, 2, y)
				var z := -0.41 + 0.32 * smoothstep(-8, 1, y)
				var point := Vector3(sin(a) * r, y, z - cos(a) * (r + 1.09))
				var v := u + 0.19 * (y + 9)
				var palm := 1.0 - Vector2(v / 4.55, (y + 10.2) / 4.05).length()
				var mark := maxf(palm, 1.0 - Vector2((v - 3.8 + (y + 8) * 0.45) / 1.16, (y + 8) / 4.1).length())
				for finger in 4:
					var x := (finger - 1.5) * (2.24 + y * 0.047)
					var length := 3.6 - absf(finger - 1.75) * 0.72
					mark = maxf(mark, 1.0 - Vector2((v - x) / 0.91, (y + 7.1 - length) / length).length())
				var scar := absf(y + 15.0 + 0.49 * u)
				var color := skin.darkened(0.04).lerp(skin.lightened(0.28), 1.0 - smoothstep(0, 0.48, scar))
				color = color.lerp(paint.darkened(rng.randf_range(0.01, 0.38)), smoothstep(-0.15, 0.12, mark))
				_vertex(point, Vector3.ZERO, color, 0)
		_surface(start, 21, 22, false)

	func _open_hand(warning: bool) -> void:
		var frame := Basis(Vector3.UP, 0.32 if warning else -1.22)
		var thumb_side := 1.0 if warning else -1.0
		_loft(Vector3.ZERO, [Vector4(-10, 3.89, 1.31, 0.12), Vector4(-8.4, 4.45, 1.63, 0),
			Vector4(-5, 4.01, 2.1, 0.11), Vector4(-2.4, 3.26, 2.19, 0), Vector4(1.8, 2.75, 2.54, 0)], skin, 14, 0, frame)
		for j in 4:
			var x := thumb_side * (1.5 - j) * 2.09
			var y := -9.2 + absf(j - 1.1) * 0.55
			var length := 8.94 - absf(j - 1.1) * 1.12 - 0.17 * j
			var spread := x * (0.55 if warning else 0.13)
			var curl := 0.69 + j * 0.16 if warning else 2.45 + j * 0.57
			var r := 1.06 - 0.045 * j
			var path := []
			for t: float in [0.0, 0.18, 0.46, 0.56, 0.75, 0.91, 1.0]:
				var point := frame * Vector3(x + spread * t, y - length * t + 0.11 * curl * curl * t * t, curl * t * t - 0.08)
				var radius := r * (1.0 - 0.21 * t + 0.056 * cos(4 * PI * t) - 0.44 * smoothstep(0.89, 1, t))
				path.append(Vector4(point.x, point.y, point.z, radius))
			_sweep(path, skin, 0, frame.z, 0.91, 8)
			var tip: Vector4 = path[5]
			var end := Vector3(tip.x, tip.y, tip.z) - frame.z * (0.69 * r)
			_taper(end + frame.y * 0.76, end, r * 0.59, r * 0.45, skin.lightened(0.16), 6)
			_taper(frame * Vector3(x * 0.49, -2, -1.67), frame * Vector3(x, y, -1.24), 0.54, 0.36, skin.darkened(0.04))
		var thumb := []
		for v in [Vector4(1.7, -3.7, 0.5, 1.9), Vector4(3.1, -5.9, 1.4, 1.66),
			Vector4(5.4, -7.2, 2, 1.22), Vector4(6.7, -8.8, 2.5, 1.14), Vector4(7.2, -10.3, 2.8, 0.48)]:
			var point := frame * Vector3(v.x * thumb_side, v.y, v.z)
			thumb.append(Vector4(point.x, point.y, point.z, v.w))
		_sweep(thumb, skin, 0, frame.z, 1, 8)

	func _hinge(start: int, joint: int, row: int) -> void:
		var parent := rig.get_bone_parent(joint)
		for index in range(start + (row - 1) * 12, points.size()):
			var turn := smoothstep(row - 2, row + 2, floorf((index - start) / 12.0))
			bones[4 * index] = parent
			bones[4 * index + 3] = joint
			weights[4 * index] = 1.0 - turn
			weights[4 * index + 3] = turn

	func _grip(side: int) -> void:
		var s := float(side)
		var radius := 1.53 if side == 1 else 1.34
		var nail_color := skin.lerp(Color("ad8468"), 0.26)
		_sweep([Vector4(0, 2.6, 0, 2.75), Vector4(0, 0.3, 0, 3.2),
			Vector4(0.49 * s, -2.0, -0.17, 3.74), Vector4(1.34 * s, -3.72, -0.15, 4.22),
			Vector4(1.89 * s, -5.31, 0, 4.24), Vector4(1.72 * s, -6.45, 0, 3.91),
			Vector4(1.57 * s, -6.89, 0, 3.53)], skin, 0, Vector3.RIGHT, 0.42, 20)
		for j in 4:
			var z := -3.08 + 2.07 * j
			var r := 1.09 - 0.052 * j
			var shade := skin.darkened(0.026 * j)
			var start := points.size()
			var path := []
			var nail := []
			var length_scale: float = [0.94, 1.0, 0.965, 0.8][j]
			for k in 18:
				var a := (k - 1.35) * 0.245 * length_scale
				var width := r * (0.97 + 0.052 * cos((k - 2) * 1.57) - 0.12 * k / 17.0)
				var ring := radius + width - 0.034
				var x := cos(a) * s
				var y := -sin(a)
				var pad := sqrt(maxf(0.025, 1.0 - pow(maxf(0.0, (k - 15.0) / 2.0), 2)))
				var depth := z + (j - 1.5) * 0.008 * k
				path.append(Vector4(x * ring - s, y * ring - 6, depth, width * pad))
				if k >= 12 and k <= 16:
					var edge := ring + 0.97 * width * pad
					nail.append(Vector4(x * edge - s, y * edge - 6, depth, r * (0.118 - 0.014 * (k - 14) * (k - 14))))
			_sweep(path, shade, 0, Vector3.BACK, 1.01, 12)
			_sweep(nail, nail_color, 0, Vector3.BACK, 4.4, 12)
			if side == -1:
				_hinge(start, KNUCKLES, 2)
				_hinge(start, FINGERS, 6)
				_hinge(start, TIPS, 10)
		var base := points.size()
		_sweep([Vector4(0.06 * s, -0.91, -1.54, 1.43), Vector4(-0.77 * s, -2.21, -2.52, 1.71),
			Vector4(-1.88 * s, -2.97, -3.69, 1.58), Vector4(-3.06 * s, -3.69, -4.25, 1.39),
			Vector4(-4.12 * s, -4.56, -4.08, 1.25), Vector4(-(3.46 + radius) * s, -5.26, -3.36, 1.19),
			Vector4(-(3.76 + radius) * s, -5.89, -2.38, 1.09), Vector4(-(3.71 + radius) * s, -6.32, -1.55, 0.98),
			Vector4(-(3.57 + radius) * s, -6.59, -1.0, 0.73), Vector4(-(3.46 + radius) * s, -6.65, -0.78, 0.23)],
			skin, 0, Vector3.UP, 0.94, 12)
		_sweep([Vector4(-(4.67 + radius) * s, -5.67, -2.74, 0.34), Vector4(-(4.75 + radius) * s, -5.94, -2.15, 0.65),
			Vector4(-(4.65 + radius) * s, -6.28, -1.53, 0.6), Vector4(-(4.46 + radius) * s, -6.47, -1.2, 0.29)],
			nail_color, 0, Vector3.RIGHT, 0.175, 12)
		if side == -1:
			_hinge(base, THUMB, 2)

	func _flake(base: Vector3, size: float, frame: Basis) -> void:
		var rings := [Vector4(0, 1.38, 0.68, 0), Vector4(2.6, 3.25, 1.22, 0.2),
			Vector4(4.5, 3.55, 1.3, 0.07), Vector4(7.6, 2.91, 1.08, -0.08), Vector4(10.3, 2.54, 0.95, 0.04),
			Vector4(13, 1.7, 0.63, -0.09), Vector4(17.8, 0.09, 0.09, 0)]
		for i in rings.size():
			rings[i] *= size
		_loft(base, rings, FLINT, 8, 0.31, frame)
		for side in [-1, 1]:
			for i in range(1, rings.size() - 1):
				var r: Vector4 = rings[i]
				var next: Vector4 = rings[i + 1]
				var a := base + frame * Vector3(side * r.y, r.x, r.w)
				var b := base + frame * Vector3(side * next.y, next.x, next.w)
				_taper(a, b, size * 0.24, size * 0.11, FLINT.lightened(rng.randf_range(0.05, 0.28)), 4, 0.1)

	func _weapon() -> void:
		_attach(RIGHT_HAND)
		var grip := GRIP
		_taper(grip + Vector3.BACK * 58, grip + Vector3.FORWARD * 128, 1.47, 1.22, Color("885833"), 16, 0.12)
		_taper(grip + Vector3.BACK * 11, grip + Vector3.FORWARD * 12, 1.54, 1.52, leather.darkened(0.32), 12, 0.15)
		_taper(grip + Vector3.FORWARD * 116, grip + Vector3.FORWARD * 129, 1.61, 1.72, CORD, 10, 0.14)
		for j in 3:
			var at: Vector3 = grip + Vector3.FORWARD * [116, 6, -10][j]
			var count := 11 if j == 0 else 4
			for i in count:
				var point := at + Vector3.FORWARD * i * 1.13
				var r := 1.86 if j == 0 else 1.69
				_taper(point, point + Vector3.FORWARD * 0.91, r, r + 0.03, BONE.darkened(rng.randf_range(0.2, 0.44)), 10, 0.13)
		_flake(grip + Vector3.FORWARD * 127, 1, Basis(Vector3.RIGHT, -PI * 0.5))
