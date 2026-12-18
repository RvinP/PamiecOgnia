extends Node3D

enum { PELVIS, RIBS, CRANIUM, JAW, LIP, LID, THIGH, SHANK, FOOT, KNEE, TOES, HALLUX,
	OTHER_THIGH, OTHER_SHANK, OTHER_FOOT, OTHER_KNEE, OTHER_TOES, OTHER_HALLUX,
	ARM, FOREARM, PALM, ELBOW, GRASP, CURL, THUMB }

const FEMUR := 29.5
const TIBIA := 28.5
const HUMERUS := 26.0
const ULNA := 25.5
const SHOULDER := 15.6
const SOCKET := 6.8
const STEP := 0.5

static var _mesh: ArrayMesh
var _rig := Skeleton3D.new()

func _ready() -> void:
	add_child(_rig)
	_rig.scale = Vector3.ONE * 0.01
	_joint("pelvis", -1, Vector3(0, 61, 0))
	_joint("ribs", PELVIS, Vector3(0, 7, 0))
	_joint("cranium", RIBS, Vector3(0, 36, -4.8))
	_joint("jaw", CRANIUM, Vector3(0, 5.3, -1.6))
	_joint("lip", CRANIUM, Vector3.ZERO)
	_joint("lid", CRANIUM, Vector3.ZERO)
	for s in [-1, 1]:
		var leg := _joint("thigh%d" % s, PELVIS, Vector3(SOCKET * s, 0, 0))
		_joint("shank%d" % s, leg, Vector3.DOWN * FEMUR)
		_joint("foot%d" % s, leg + 1, Vector3.DOWN * TIBIA)
		_joint("knee%d" % s, leg, Vector3.DOWN * FEMUR)
		_joint("toes%d" % s, leg + 2, Vector3(0, -3.4, -9))
		_joint("hallux%d" % s, leg + 2, Vector3(-2 * s, -3.1, -6))
	for s in [-1, 1]:
		var arm := _joint("arm%d" % s, RIBS, Vector3(SHOULDER * s, 29, 0))
		_joint("forearm%d" % s, arm, Vector3.DOWN * HUMERUS)
		_joint("palm%d" % s, arm + 1, Vector3.DOWN * ULNA)
		_joint("elbow%d" % s, arm, Vector3.DOWN * HUMERUS)
		_joint("grasp%d" % s, arm + 2, Vector3(0, -7, 0))
		_joint("curl%d" % s, arm + 4, Vector3(0, -4, 0))
		_joint("thumb%d" % s, arm + 2, Vector3(-s, -2.7, -2.1))
	_rig.reset_bone_poses()
	if not _mesh:
		_mesh = Sculpt.new().bake(_rig)
	var figure := MeshInstance3D.new()
	figure.mesh = _mesh
	figure.skin = _rig.create_skin_from_rest_transforms()
	figure.skeleton = NodePath("..")
	_rig.add_child(figure)
	pose("idle", 0.0)

func _joint(label: String, parent: int, at: Vector3) -> int:
	var id := _rig.add_bone(label)
	if parent >= 0:
		_rig.set_bone_parent(id, parent)
	_rig.set_bone_rest(id, Transform3D(Basis.IDENTITY, at))
	return id

func _chain(id: int, reach: Vector3, pole: Vector3, a: float, b: float, parent: Quaternion) -> Quaternion:
	var dir := reach.normalized()
	var along := minf(a, (reach.length_squared() + a * a - b * b) / (2.0 * reach.length()))
	var bend := dir * along + pole.slide(dir).normalized() * sqrt(maxf(0, a * a - along * along))
	var upper := Quaternion(Vector3.DOWN, bend.normalized())
	var lower := Quaternion(Vector3.DOWN, (reach - bend).normalized())
	var hinge := upper.inverse() * lower
	_rig.set_bone_pose_rotation(id, parent.inverse() * upper)
	_rig.set_bone_pose_rotation(id + 1, hinge)
	_rig.set_bone_pose_rotation(id + 3, Quaternion.IDENTITY.slerp(hinge, 0.5))
	return lower

func pose(action: String, phase: float) -> void:
	var perch := action == "perch"
	var climb := action == "climb"
	var run := action == "run"
	var t := phase if action == "idle" or perch else 0.0
	var breath := sin(t * 3.1) + 0.27 * sin(t * 5.3)
	var stride := TAU * phase / STEP if run else 0.0
	var swing := cos(stride - 1.22) if run else 0.0
	var grip := smoothstep(0.06, 0.28, phase) * (1.0 - smoothstep(0.87, 1.0, phase)) if climb else 0.0
	var drop := 240.0 * smoothstep(0.24, 1.0, phase) - 7.0 * sin(phase * TAU * 3.0) if climb else 0.0
	var branch := 1.0 if perch else (1.0 - smoothstep(0.04, 0.26, phase) if climb else 0.0)
	var low := 1.0 - grip if perch or climb else 0.0
	if action == "rise":
		low = 1.0 - smoothstep(0.04, 0.91, phase)
	var wind := smoothstep(0.0, 0.92, phase) if action == "coil" else 0.0
	var hit := 0.0
	var follow := 0.0
	if action == "swipe":
		wind = 1.0 - smoothstep(0.08, 0.59, phase)
		hit = (1.0 - wind) * (1.0 - smoothstep(0.61, 1.0, phase))
		follow = smoothstep(0.56, 0.76, phase) * (1.0 - smoothstep(0.76, 1.0, phase))
	var flinch := smoothstep(0.0, 0.15, phase) * (1.0 - smoothstep(0.21, 1.0, phase)) if action == "recoil" else 0.0
	var hip := Vector3(3.0 * wind - 3.4 * hit - 4.0 * flinch, 61 + 0.24 * breath - 30 * low - 15 * grip - 9 * wind - 6 * hit - 7 * flinch, 6 * low + 3 * wind - 13 * hit)
	var pitch := -0.13 - 0.012 * breath - 0.54 * low - 0.08 * wind - 0.48 * hit + 0.32 * flinch
	var twist := -0.08 - 0.66 * wind + 0.74 * hit + 0.37 * follow + 0.51 * flinch
	if run:
		hip = Vector3(-2.2 * swing, 54.5 - 1.8 * cos(2 * (stride - 1.22)), -2.0)
		pitch = -0.36 + 0.026 * sin(2 * stride)
		twist = 0.23 * sin(stride - 1.22)
	var chest := Quaternion.from_euler(Vector3(pitch, twist, -0.091 * wind + 0.095 * hit + 0.14 * flinch + 0.052 * swing))
	_rig.set_bone_pose_position(PELVIS, hip)
	_rig.set_bone_pose_rotation(RIBS, chest)
	var gaze := 0.2 - 0.51 * branch - 0.39 * grip + 0.23 * low + 0.11 * hit + 0.23 * flinch
	var scan := 0.084 * sin(t * 1.38) + 0.057 * sin(t * 2.71) + 0.46 * flinch - 0.12 * wind
	var head := Quaternion.from_euler(Vector3(gaze + 0.022 * breath, scan, 0.048 * sin(t * 1.85) - 0.13 * wind + 0.21 * flinch))
	_rig.set_bone_pose_rotation(CRANIUM, chest.inverse() * head)
	var snarl := 0.74 * wind + hit + 0.54 * flinch + (0.26 if run else 0.0)
	var blink := 1.0 - smoothstep(0.015, 0.108, absf(fposmod(t + 0.85, 3.58) - 1.79))
	_rig.set_bone_pose_position(LID, Vector3.DOWN * (0.96 * blink + 0.28 * wind + 0.7 * flinch))
	_rig.set_bone_pose_position(LIP, Vector3.UP * 1.07 * snarl)
	_rig.set_bone_pose_rotation(JAW, Quaternion(Vector3.RIGHT, -0.018 - 0.011 * breath - 0.31 * snarl))
	for i in 2:
		var s := 2.0 * i - 1.0
		var leg := THIGH + i * 6
		var arm := ARM + i * 7
		var step := fposmod(drop + i * 25.0, 50.0)
		var slide := step - 50.0 * smoothstep(26.0, 50.0, step)
		var release := sin(PI * smoothstep(26.0, 50.0, step))
		var foot := Vector3(s * (10.4 + 3.2 * low - 7.0 * branch + 5.6 * wind), 5.1 - branch, s * (5.5 + 6.5 * wind + 8.6 * hit) - 4.0 * hit)
		var ankle := -0.07 * branch
		if run:
			var cycle := fposmod(phase / STEP + i * 0.5, 1.0)
			var air := clampf((cycle - 0.39) / 0.61, 0, 1)
			var lift := sin(PI * air)
			foot = Vector3(s * 7.6, 5.1 + 21.0 * lift, 155.0 * (cycle - 0.195 - smoothstep(0, 1, air)))
			ankle = -0.77 * lift * (1.0 - air)
		else:
			foot = foot.lerp(Vector3(13 * s, 8.5 + slide, 11 - 7 * release), grip)
			ankle -= 0.25 * grip
		var knee_pole := Vector3(s * (0.11 + 0.64 * low + 0.83 * grip), 0, -1)
		var shin := _chain(leg, foot - hip - Vector3(s * SOCKET, 0, 0), knee_pole, FEMUR, TIBIA, Quaternion.IDENTITY)
		var sole := Quaternion.from_euler(Vector3(ankle, -s * (0.115 + 0.17 * low), 0))
		_rig.set_bone_pose_rotation(leg + 2, shin.inverse() * sole)
		_rig.set_bone_pose_rotation(leg + 4, Quaternion(Vector3.RIGHT, -0.36 * branch - 0.17 * grip))
		_rig.set_bone_pose_rotation(leg + 5, Quaternion.from_euler(Vector3(-0.49 * branch - 0.13 * grip, -s * 0.2 * branch, 0)))
		var shoulder := hip + Vector3.UP * 7 + chest * Vector3(SHOULDER * s, 29, 0)
		var wrist := hip + Vector3(s * (21 + 0.74 * breath), -9 + s * 3 + 0.7 * breath, -20 + 4 * s)
		var palm_pitch := 0.28 - 0.08 * s
		var pole := Vector3(0.98 * s, -0.58, 0.87)
		if run:
			var drive := s * sin(stride - 1.22)
			wrist = hip + Vector3(21 * s, 8 + 13 * drive, -29 - 22 * drive)
			palm_pitch = 0.92 + 0.67 * drive
		else:
			wrist = wrist.lerp(Vector3(s * (20.5 - 7 * branch), 16 + 1.2 * s + breath, -24 - 5 * s), low)
			step = fposmod(step + 19.0, 50.0)
			slide = step - 50.0 * smoothstep(26.0, 50.0, step)
			release = sin(PI * smoothstep(26.0, 50.0, step))
			wrist = wrist.lerp(Vector3(s * (26.5 + 11 * release), 86 + slide, 21 - 5 * release), grip)
			pole = pole.lerp(Vector3(1.7 * s, -0.92, -0.55), grip)
			palm_pitch = lerpf(palm_pitch, -2.43 + 0.18 * release, grip)
			wrist += (Vector3(24, 42, 24) if i else Vector3(2, 20, -23)) * wind
			wrist += (Vector3(-26, 54, -55) if i else Vector3(-14, 11, 33)) * hit
			wrist += (Vector3(-30, -10, 7) if i else Vector3(-5, 2, 0)) * follow
			wrist += Vector3(9 * s, 29 - 8 * s, -6) * flinch
			palm_pitch += (1.58 * wind + 1.51 * hit if i else 0.85 * wind - 0.65 * hit) + 1.24 * flinch
		var lower := _chain(arm, wrist - shoulder, pole, HUMERUS, ULNA, chest)
		var palm := Quaternion.from_euler(Vector3(palm_pitch, s * (0.12 + 0.21 * grip) + 0.46 * follow, -s * (0.14 + 0.21 * low)))
		_rig.set_bone_pose_rotation(arm + 2, lower.inverse() * palm)
		var curl := 0.33 + 0.051 * breath + 0.35 * low + 0.57 * grip * (1 - release) - 0.29 * hit - 0.2 * wind
		_rig.set_bone_pose_rotation(arm + 4, Quaternion(Vector3.BACK, -s * curl))
		_rig.set_bone_pose_rotation(arm + 5, Quaternion(Vector3.BACK, -s * (0.18 + curl)))
		_rig.set_bone_pose_rotation(arm + 6, Quaternion(Vector3.UP, -s * curl * 0.64))

class Sculpt extends "res://game/human.gd".HunterMesh:
	const HIDE := Color("61463b")
	const COAT := Color("3e3028")
	const GUARD := Color("826b50")
	const NAIL := Color("836958")
	const FUR := 0.86
	const EYE := 1.0
	const SKULL := [
		Vector4(-2.6, 0.32, 10.4, -9.8), Vector4(-2.37, 2.5, 12.35, -6.6),
		Vector4(-1.83, 4.03, 13.5, -4.5), Vector4(-1.05, 5.1, 14.0, -2.4),
		Vector4(-0.18, 5.5, 14.19, -0.8), Vector4(0.36, 5.71, 14.25, 0.25),
		Vector4(0.72, 5.84, 14.55, 0.7), Vector4(1.06, 5.9, 14.79, 1),
		Vector4(1.31, 5.92, 14.75, 1.23), Vector4(1.49, 5.93, 14.51, 1.4),
		Vector4(1.53, 5.94, 14.5, 1.45), Vector4(1.57, 5.94, 14.5, 1.5),
		Vector4(1.62, 5.95, 14.5, 1.55), Vector4(1.75, 5.96, 14.9, 1.63),
		Vector4(2.06, 6.0, 14.97, 1.83), Vector4(2.42, 6.06, 14.7, 2.12),
		Vector4(3, 6.15, 14.29, 2.65), Vector4(3.72, 6.24, 13.65, 3.67),
		Vector4(4.56, 6.28, 12.89, 4.87), Vector4(5.35, 6.36, 12.31, 5.55),
		Vector4(6.23, 6.7, 11.6, 6.36), Vector4(7.21, 7.1, 11.0, 7.35),
		Vector4(8.15, 7.19, 10.86, 7.88), Vector4(9.8, 7.15, 10.92, 8.52),
		Vector4(10.73, 7.18, 11.04, 8.72), Vector4(11.62, 7.11, 10.47, 8.71),
		Vector4(12.58, 6.94, 9.41, 8.47), Vector4(13.8, 6.62, 8.22, 8.0),
		Vector4(15.06, 6.05, 6.69, 7.35), Vector4(16.37, 5.08, 5.17, 6.0),
		Vector4(17.25, 3.76, 3.42, 4.64), Vector4(17.84, 2.0, 1.36, 2.69),
		Vector4(18.03, 0.24, -0.46, 0.88)]
	const FACE_ROWS := [4.75, 4.94, 5.08, 5.21, 5.34, 5.48, 5.65, 5.85, 6.12, 6.37, 6.68, 6.97, 7.26, 7.52, 7.69, 7.91, 8.14, 8.31, 8.44, 8.54, 9.5, 9.6, 9.74, 9.91, 10.12, 10.34, 10.56, 10.8, 11.05, 11.32, 11.6, 11.89, 12.18, 12.42, 12.74, 13.0, 13.42]
	const HEAD_COLS := 128
	var secondary: int
	var mix_weight: float

	func bake(skeleton: Skeleton3D) -> ArrayMesh:
		rig = skeleton
		rng.seed = 440018
		_trunk()
		for i in 2:
			var side := 2 * i - 1
			_limb(THIGH + 6 * i, side, false)
			_limb(ARM + 7 * i, side, true)
			_foot(THIGH + 6 * i + 2, side)
			_hand(ARM + 7 * i + 2, side)
		_face()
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
		material.shader = preload("res://game/human_hides.gdshader")
		mesh.surface_set_material(0, material)
		return mesh

	func _pair(first: int, second := 0, share := 0.0) -> void:
		bone = first
		secondary = second
		mix_weight = share

	func _vertex(point: Vector3, normal: Vector3, tint: Color, tag: float) -> void:
		points.append(origin + point)
		normals.append(normal)
		uv.append(Vector2(point.x + 0.44 * point.z, point.y - 0.38 * point.z))
		tint.a = tag
		tints.append(tint)
		bones.append(bone)
		bones.append(secondary)
		bones.append(0)
		bones.append(0)
		weights.append(1.0 - mix_weight)
		weights.append(mix_weight)
		weights.append(0)
		weights.append(0)

	func _bell(x: float) -> float:
		return exp(-x * x)

	func _close(start: int, cols: int) -> void:
		var end := points.size() - cols
		_surface(start, (points.size() - start) / cols, cols, true)
		for i in range(1, cols - 1):
			_triangle(start, start + i + 1, start + i)
			_triangle(end, end + i, end + i + 1)

	func _tufts(start: int, density: float, length: float) -> void:
		for k in range(start, points.size()):
			if tints[k].a < 0.8 or rng.randf() > density:
				continue
			var n := normals[k]
			var fall := Vector3(rng.randf_range(-0.38, 0.38), -1.0, rng.randf_range(-0.1, 0.53))
			if n.y > 0.48:
				fall.z += 1.3
			var side := n.cross(fall).normalized()
			var drift := side.cross(n)
			var span := length * rng.randf_range(0.46, 1.38)
			var root := points[k] - origin + side * rng.randf_range(-0.36, 0.36) - n * 0.11
			var mid := root + (drift * 0.43 + n * 0.34) * span
			var tip := root + (drift + n * rng.randf_range(0.08, 0.43) + side * rng.randf_range(-0.24, 0.24)) * span
			var w := side * rng.randf_range(0.053, 0.18) * span
			var shade := tints[k].darkened(rng.randf_range(-0.29, 0.15))
			var b := points.size()
			_pair(bones[k * 4], bones[k * 4 + 1], weights[k * 4 + 1])
			_vertex(root - w, n, shade.darkened(0.31), FUR)
			_vertex(root + w, n, shade.darkened(0.25), FUR)
			_vertex(mid - 0.65 * w, (n - w).normalized(), shade, FUR)
			_vertex(mid + 0.65 * w, (n + w).normalized(), shade, FUR)
			_vertex(tip, n, shade.lerp(GUARD, rng.randf_range(0.02, 0.34)), FUR)
			_triangle(b, b + 1, b + 2)
			_triangle(b + 1, b + 3, b + 2)
			_triangle(b + 2, b + 3, b + 4)

	func _trunk() -> void:
		_attach(PELVIS)
		var outline := [Vector4(-7, 3.5, 3.4, 0.4), Vector4(-5.3, 9.3, 7.2, 0.9),
			Vector4(-1.8, 12.5, 9.5, 1.3), Vector4(2.7, 13.7, 10.2, 1.0),
			Vector4(7.4, 13, 9.4, 0.3), Vector4(11.1, 12.2, 9.5, -0.46),
			Vector4(16, 12.8, 10.2, -0.64), Vector4(21, 14.2, 10.8, -0.2),
			Vector4(25, 15.2, 10.65, 0.25), Vector4(29.5, 15.8, 10.3, 0.6),
			Vector4(34, 16.4, 9.8, 0.88), Vector4(36.8, 16.65, 8.57, 0.9),
			Vector4(39, 13.2, 7.7, 0.7), Vector4(41.8, 8.25, 7.25, -0.84),
			Vector4(44.3, 6.6, 6.0, -2.62), Vector4(48, 5.8, 5.1, -3.8)]
		_coat(outline, PELVIS, 0, 56, 3)

	func _limb(id: int, s: int, upper: bool) -> void:
		_attach(id)
		var outline := [Vector4(-53, 1.65, 2.08, 0), Vector4(-50.7, 1.94, 2.49, 0),
			Vector4(-47.9, 2.06, 2.5, -0.2), Vector4(-43, 2.7, 3.16, -0.1),
			Vector4(-36.1, 3.78, 4.28, 0), Vector4(-31.8, 4.08, 4.39, 0.38),
			Vector4(-28.5, 3.45, 3.67, 0.34), Vector4(-26, 3.46, 3.92, 0.5),
			Vector4(-23.3, 3.29, 3.63, 0.26), Vector4(-19.6, 3.64, 4.4, -0.1),
			Vector4(-14.6, 4.45, 5.13, -0.41), Vector4(-10.2, 4.22, 4.7, 0),
			Vector4(-7, 4.69, 4.94, 0.26), Vector4(-2.3, 5.89, 6.19, 0.2),
			Vector4(1.7, 5.85, 5.95, 0.4), Vector4(4.46, 4.29, 4.68, 0.37), Vector4(5.77, 1.2, 1.36, 0.1)] if upper else [
			Vector4(-60, 2.23, 2.41, 0), Vector4(-58, 2.46, 3.47, 0.2),
			Vector4(-55, 2.33, 3.18, 0.43), Vector4(-50, 2.72, 3.46, 0.36),
			Vector4(-43, 4.06, 4.76, 0.86), Vector4(-38.3, 4.56, 5.06, 1.11),
			Vector4(-34, 4.01, 4.67, 0.47), Vector4(-31.4, 3.98, 4.33, -0.15),
			Vector4(-29.5, 4.49, 4.48, -0.49), Vector4(-27, 4.25, 4.46, -0.11),
			Vector4(-22.2, 4.92, 5.58, -0.23), Vector4(-15.2, 6.36, 6.92, -0.03),
			Vector4(-9.8, 6.87, 7.59, 0.22), Vector4(-4, 7.07, 8.14, 0.61),
			Vector4(0, 6.99, 7.86, 0.78), Vector4(4.8, 5.56, 6.11, 0.7), Vector4(7.3, 3.1, 3.6, 0.8)]
		_coat(outline, id, s, 26, 2)

	func _coat(outline: Array, id: int, s: int, cols: int, subdivisions: int) -> void:
		var start := points.size()
		var trunk := id == PELVIS
		var arm := id >= ARM
		var hinge := HUMERUS if arm else FEMUR
		var extent := hinge + (ULNA if arm else TIBIA)
		for row in (outline.size() - 1) * subdivisions + 1:
			var j := mini(row / subdivisions, outline.size() - 2)
			var r: Vector4 = outline[j]
			r = r.cubic_interpolate(outline[j + 1], outline[maxi(0, j - 1)], outline[mini(j + 2, outline.size() - 1)], float(row) / subdivisions - j)
			var y := r.x
			for c in cols:
				var a := TAU * (float(c) / cols - 0.5)
				var x := sin(a)
				var z := -cos(a)
				var p := Vector3(x * r.y, y, z * r.z + r.w)
				var rough := rng.randf_range(-0.074, 0.074)
				var light := 0.0
				var bare := 0.0
				if trunk:
					var ridge := _bell((absf(x) - 0.42) / 0.34)
					if z < 0:
						var pec := _bell((y - 31 - 1.2 * absf(x)) / 4.85)
						var abdomen := _bell((y - 17.5) / 7.5)
						p.z -= ridge * (1.97 * pec + 0.58 * abdomen * (1 + 0.34 * cos(y * 1.34)))
						p.z -= ridge * 0.64 * _bell((y - 36.1 - absf(x) * 2.7) / 0.77)
						bare = (0.61 * abdomen + 0.83 * pec) * (1.0 - smoothstep(0.31, 0.87, absf(x)))
					else:
						p.z += 1.5 * ridge * _bell((y - 33.2) / 7.3) - 0.86 * _bell(x / 0.12)
					light = (0.14 + 0.38 * maxf(z, 0) + 0.18 * absf(x)) * _bell((y - 36) / 11.3)
					if y > 39:
						_pair(RIBS, CRANIUM, 0.66 * smoothstep(39, 48, y))
					else:
						_pair(PELVIS, RIBS, smoothstep(-1, 15, y))
				else:
					var outside := s * x
					p.x += s * (0.81 * _bell((y + 3.7) / 6.1) + 0.47 * _bell((y + hinge + 8) / 5.6))
					p.z += z * 0.47 * _bell((outside - 0.52) / 0.42) * _bell((y + 13) / 8.6)
					light = (0.54 if arm else 0.19) * _bell((y + 2.5) / 9.2) * (0.78 + 0.21 * outside)
					bare = 1.0 - smoothstep(0.4, 8.4, y + extent + rough * 14)
					if y > -9:
						_pair(id, RIBS if arm else PELVIS, smoothstep(-9, 5, y) * (0.65 - outside * 0.34))
					elif y < -extent + 5:
						_pair(id + 1, id + 2, smoothstep(-5, 2, -y - extent))
					else:
						_pair(id if y >= -hinge else id + 1, id + 3, 1.0 - smoothstep(0, 6, absf(y + hinge)))
				p += Vector3(x, 0, z) * rough
				var shade := COAT.lerp(GUARD, light).lerp(HIDE, bare)
				shade = shade.darkened(rough * 1.5 + 0.058 * sin(8 * a + y * 0.36) + 0.031 * cos(17 * a - y * 0.19))
				_vertex(p, Vector3.ZERO, shade, FUR if bare < 0.67 else 0.0)
				uv[-1] = Vector2(a * (12.0 if trunk else 4.8) + 0.23 * sin(a * 3 + y * 0.16), y)
		_close(start, cols)
		_tufts(start, 0.64 if trunk else 0.49, 2.34 if trunk else 1.53)

	func _foot(id: int, s: int) -> void:
		_attach(id)
		_pair(id)
		_loft(Vector3.ZERO, [Vector4(-4, 0.62, 0.89, -2.3), Vector4(-3.1, 2.1, 1.91, -2.48),
			Vector4(-1.8, 2.69, 2.62, -2.35), Vector4(0.2, 2.84, 3.17, -1.9),
			Vector4(2.8, 3.09, 2.7, -2.15), Vector4(5.9, 3.7, 2.21, -2.77),
			Vector4(8.65, 3.55, 1.84, -3.15), Vector4(10.33, 2.6, 1.34, -3.45)], HIDE, 20, 0, Basis(Vector3.RIGHT, -PI * 0.5))
		_pair(id + (HALLUX - FOOT))
		_sweep([Vector4(-1.61 * s, -2.97, -5, 1.48), Vector4(-3.48 * s, -3.22, -6.91, 1.64),
			Vector4(-5.26 * s, -3.64, -8.97, 1.32), Vector4(-6.48 * s, -3.77, -11.2, 1.21),
			Vector4(-6.72 * s, -3.81, -12.56, 1.2), Vector4(-6.69 * s, -3.92, -13.1, 0.54)], HIDE, 0, Vector3.UP, 0.91, 12)
		_sweep([Vector4(-6.33 * s, -2.73, -11.23, 0.33), Vector4(-6.6 * s, -2.69, -11.97, 0.75), Vector4(-6.7 * s, -2.94, -12.9, 0.53)], NAIL, 0, Vector3.UP, 0.23, 10)
		_pair(id + (TOES - FOOT))
		for j in 4:
			var x := (j * 1.62 - 1.88) * s
			var z := -16.7 + 0.32 * j * j
			var end := x + s * (j - 1.5) * 0.38
			_sweep([Vector4(x, -3.38, -8.3, 1.06), Vector4(x, -3.37, -10.73, 0.95),
				Vector4(end, -3.52, z + 2.28, 0.75), Vector4(end, -3.81, z + 1.24, 0.87),
				Vector4(end, -4.09, z + 0.4, 0.76), Vector4(end, -4.15, z, 0.38)], HIDE, 0, Vector3.UP, 1.08, 10)
			_sweep([Vector4(end, -2.98, z + 1.63, 0.38), Vector4(end, -2.99, z + 1, 0.56), Vector4(end, -3.42, z + 0.25, 0.37)], NAIL, 0, Vector3.UP, 0.26, 8)

	func _hand(id: int, s: int) -> void:
		_attach(id)
		_pair(id)
		_loft(Vector3.ZERO, [Vector4(-8.1, 1.07, 2.62, 0.22), Vector4(-7.3, 1.38, 3.69, 0.17),
			Vector4(-5.52, 1.56, 3.85, 0.16), Vector4(-3.44, 1.77, 3.55, -0.25),
			Vector4(-1, 1.95, 2.78, -0.11), Vector4(1.72, 1.99, 2.51, 0)], HIDE, 18)
		for j in 4:
			var z := (j - 1.5) * 1.75
			var end := -16.8 + 0.72 * (j - 1.23) * (j - 1.23)
			var spread := (j - 1.5) * 0.59
			var r := 0.92 - 0.039 * j
			_sweep([Vector4(1.35 * s, -1.2, z * 0.52, 0.15), Vector4(1.69 * s, -4.4, z * 0.74, 0.19), Vector4(1.02 * s, -7.46, z, 0.29)], HIDE.lightened(0.042), 0, Vector3.RIGHT, 0.78, 7)
			var start := points.size()
			_sweep([Vector4(0.34 * s, -6.2, z * 0.88, 1.08 * r), Vector4(0.44 * s, -7.62, z, 1.14 * r),
				Vector4(0.35 * s, -8.36, z + spread * 0.11, r), Vector4(0.18 * s, -10.3, z + spread * 0.44, r * 0.89),
				Vector4(0.1 * s, -11.14, z + spread * 0.56, r), Vector4(-0.08 * s, -11.82, z + spread * 0.7, 0.92 * r),
				Vector4(-0.31 * s, end + 2.38, z + spread * 0.91, 0.82 * r), Vector4(-0.54 * s, end + 1.51, z + spread, 0.89 * r),
				Vector4(-0.98 * s, end + 0.58, z + spread, 0.76 * r), Vector4(-1.14 * s, end, z + spread, 0.34 * r)], HIDE, 0, Vector3.BACK, 1, 12)
			_sweep([Vector4(0.27 * s, end + 1.82, z + spread, 0.28), Vector4(0.16 * s, end + 1.16, z + spread, 0.54), Vector4(-0.36 * s, end + 0.26, z + spread, 0.38)], NAIL, 0, Vector3.RIGHT, 0.27, 12)
			_hinge(start, id + 2, 1)
			_hinge(start, id + 3, 4)
		_pair(id + 4)
		_sweep([Vector4(-0.65 * s, -1.87, -1.48, 1.39), Vector4(-1.21 * s, -3.44, -2.82, 1.43),
			Vector4(-2.14 * s, -4.84, -3.7, 1.14), Vector4(-2.86 * s, -6.37, -4.37, 0.96),
			Vector4(-3.27 * s, -7.61, -4.48, 1.03), Vector4(-3.27 * s, -8.76, -4.28, 0.84),
			Vector4(-3.17 * s, -9.22, -4.08, 0.4)], HIDE, 0, Vector3.RIGHT, 1, 12)
		_sweep([Vector4(-3.23 * s, -7.45, -5.46, 0.4), Vector4(-3.3 * s, -8.16, -5.37, 0.64), Vector4(-3.25 * s, -9.04, -4.82, 0.44)], NAIL, 0, Vector3.BACK, 0.21, 9)

	func _face() -> void:
		_attach(CRANIUM)
		var start := points.size()
		for i in 19:
			_section(SKULL[i])
		var section := 19
		for y: float in FACE_ROWS:
			while SKULL[section].x < y:
				section += 1
			var a: Vector4 = SKULL[section - 1]
			var b: Vector4 = SKULL[section]
			_section(a.lerp(b, inverse_lerp(a.x, b.x, y)))
		for i in range(27, SKULL.size()):
			_section(SKULL[i])
		_close(start, HEAD_COLS)
		_tufts(start, 0.19, 1.08)
		var lower_lid := start + (19 + FACE_ROWS.find(8.54)) * HEAD_COLS + HEAD_COLS / 2
		for s in [-1, 1]:
			_eye(lower_lid, s)
			_ear(s)
			_teeth(s)

	func _section(r: Vector4) -> void:
		var y := r.x
		for c in range(-64, 64):
			var u := absi(c)
			var a := c * PI / 92.0 if u <= 46 else signi(c) * (PI * 0.5 + (u - 46) * PI / 36.0)
			var x := sin(a) * r.y
			var z := lerpf(r.w, -r.z, 0.5 + 0.5 * cos(a))
			var p := Vector3(x, y, z)
			var d := absf(x)
			var fade := smoothstep(0.0, 0.51, cos(a))
			var hairline := 12.64 + 0.92 * _bell((d - 3.3) / 1.9) + 0.18 * sin(2.61 * x)
			var temple := 5.84 + 0.76 * _bell((y - 9.7) / 2.18) - 0.95 * _bell((y - 3.7) / 2.3)
			var coat := maxf(smoothstep(hairline - 0.78, hairline + 0.62, y), smoothstep(temple - 0.82, temple + 0.77, d))
			coat = maxf(coat, 1.0 - smoothstep(-0.2, 0.45, cos(a)))
			var shade := HIDE.lerp(Color("80604e"), 0.18 + 0.46 * _bell((y - 3.5) / 3.2))
			_pair(CRANIUM)
			if y < 5.8:
				var lower := 1.0 - smoothstep(1.54, 4.94, y)
				_pair(CRANIUM, JAW, lower * smoothstep(-2, 7, -z))
			if fade > 0 and y < 13.81:
				var plane := _bell((d - 4.7) / 1.8) * _bell((y - 7.31 - 0.24 * (d - 4.7)) / 1.62)
				var hollow := _bell((d - 4.79) / 1.08) * _bell((y - 4.53) / 1.77)
				p.z -= fade * (1.59 * plane - 1.02 * hollow + 0.86 * sin(a) * sin(a))
				p.x += signf(x) * fade * (0.32 * plane - 0.32 * hollow)
				shade = shade.darkened(0.22 * hollow)
				if y < 6.62:
					var lips := 1.0 - smoothstep(3.43, 4.7, d)
					var corner := _bell((d - 4.01) / 0.5) * _bell((y - 1.56) / 0.91)
					var groove := d - 2.29 - (5.35 - y) * 0.49
					var fold := _bell(groove / 0.24) * _bell((y - 3.61) / 1.84)
					var muzzle := _bell((d - 2.11) / 1.04) * _bell((y - 3.7) / 1.63)
					var seam := _bell((y - 1.55) / 0.17) * lips
					var roll := _bell((y - 1.59) / 0.81) * lips
					var philtrum := _bell(d / 0.31) * _bell((y - 3.9) / 1.26)
					p.z += fade * (0.26 * fold + 0.34 * corner - 0.4 * muzzle + 0.12 * philtrum)
					p.y -= fade * (0.12 * corner + 0.026 * d * d * _bell((y - 1.55) / 1.05) - 0.017 * x)
					if y > 1.51 and y < 1.6:
						p.z += 4.55 * lips
					if y > 1.54:
						_pair(CRANIUM, LIP, lips * (1.0 - smoothstep(1.9, 4.6, y)))
					shade = shade.lerp(Color("543133"), roll).darkened(0.27 * fold + 0.32 * corner + 0.14 * philtrum)
					shade = shade.lerp(Color("1d0e0e"), seam)
				if y > 4.0 and y < 11.6:
					var bridge := _bell(d / 1.13) * _bell((y - 7.14) / 2.83)
					var wing := _bell((d - 1.45) / 0.83) * _bell((y - 5.71) / 0.74)
					var nose := _bell(d / 1.29) * _bell((y - 5.72) / 0.71)
					var nostril := _bell((d - 1.15) / 0.58) * _bell((y - 5.25 - 0.26 * (d - 1.15)) / 0.28)
					var septum := _bell(d / 0.43) * _bell((y - 5.18) / 0.38)
					p.z -= 0.93 * bridge + 1.38 * wing + 0.89 * nose + 0.64 * septum - 0.73 * nostril
					shade = shade.darkened(0.18 * wing + 0.12 * nose).lerp(Color("170f10"), smoothstep(0.08, 0.7, nostril))
				if y > 6.37:
					var dx := (d - 3.07) / 1.63
					var socket := _bell(dx / 1.26) * _bell((y - 9.02) / 1.38)
					var arch := 10.77 + 0.22 * dx - 0.31 * dx * dx + signf(x) * 0.062
					var brow := _bell((d - 2.82) / 3.28) * _bell((y - arch) / 0.82)
					var furrow := _bell((d - 0.54 - (y - 11.5) * 0.18) / 0.24) * _bell((y - 11.63) / 0.94)
					var crease := _bell((y - 12.16 - 0.14 * sin(d * 1.35)) / 0.17) * _bell(d / 3.52)
					p.z += fade * (1.47 * socket - 1.36 * brow + 0.19 * furrow + 0.097 * crease)
					shade = shade.darkened(0.26 * socket + 0.28 * furrow + 0.18 * crease + 0.069 * brow)
					if absf(dx) < 1.63 and y < 11.05:
						var upper := y > 9.02
						var v := y - (9.5 if upper else 8.54)
						var across := 1.0 - smoothstep(0.97, 1.56, absf(dx))
						var arching := pow(maxf(0, 1 - dx * dx), 0.69)
						var open := 0.023 + 0.478 * arching
						var tilt := 0.071 * dx + signf(x) * 0.021
						var line := tilt + (open * (1 - 0.17 * dx) if upper else -open * (1 + 0.18 * dx))
						var lid := _bell(dx / 1.07) * _bell(v / 0.61)
						var fold := _bell((v - (0.37 if upper else -0.44)) / 0.12) * across
						var edge := _bell((v - (0.11 if upper else -0.11)) / 0.12) * across
						p.y += (line + (-0.48 if upper else 0.48)) * _bell(v / 0.94) * across
						p.z -= 0.71 * lid + 0.13 * edge - 0.13 * fold
						shade = shade.darkened(0.18 * fold + 0.34 * _bell(v / 0.094) * across)
						if upper:
							_pair(CRANIUM, LID, arching * _bell(v / 0.71))
			var hair_tint := COAT.lerp(GUARD, 0.29 * _bell((y - 7.4) / 3.5))
			shade = shade.lerp(hair_tint, coat).darkened(rng.randf_range(-0.027, 0.027) + 0.17 * (1 - smoothstep(-2.6, 0.56, y)))
			_vertex(p, Vector3.ZERO, shade, FUR if coat > 0.53 else 0.0)
			if coat > 0.53:
				uv[-1] = Vector2(6.7 * a, y - 0.41 * p.z)

	func _eye(lid: int, s: int) -> void:
		var start := points.size()
		var first := lid + (6 if s > 0 else -21)
		for j in 15:
			var v := j / 14.0
			for i in 46:
				var k := first + mini(i / 3, 14)
				var u := float(i) / 3.0 - (k - first)
				var bottom := points[k].lerp(points[k + 1], u)
				k += HEAD_COLS
				var top := points[k].lerp(points[k + 1], u)
				var p := bottom.lerp(top, v) - origin
				var x := p.x - s * 3.03
				var y := p.y - 9.04
				var radius := sqrt(x * x + y * y)
				var pupil := 1.0 - smoothstep(0.31, 0.38, radius)
				var iris := 1.0 - smoothstep(0.61, 0.73, radius)
				var iris_tint := Color("9b602e").darkened(0.61 * smoothstep(0.44, 0.66, radius) + 0.13 * sin(atan2(y, x) * 27))
				var shade := Color("937968").lerp(iris_tint, iris).lerp(Color("120f0c"), pupil)
				shade = shade.darkened(0.4 * smoothstep(0.44, 1, v) + 0.21 * (1 - smoothstep(0, 0.24, v)))
				var glint := _bell((x + 0.21) / 0.093) * _bell((y - 0.14) / 0.094)
				p.z -= 0.021 + v * (1 - v) * _bell(x / 1.13) * (0.55 + 0.15 * iris)
				_pair(CRANIUM, LID, v * lerpf(weights[k * 4 + 1], weights[(k + 1) * 4 + 1], u))
				_vertex(p, Vector3.ZERO, shade.lerp(Color("fff1d2"), glint), EYE)
		_surface(start, 15, 46, false)

	func _ear(s: int) -> void:
		_pair(CRANIUM)
		var start := points.size()
		var center := Vector3(7.08 * s, 7.92, -0.63)
		var outward := Vector3(0.71 * s, 0, -0.704)
		var across := Vector3(0.704 * s, 0, 0.71)
		for ring in [Vector3(0.01, 0.31, 0.58), Vector3(0.28, 0.4, 0.41), Vector3(0.43, 0.72, 0.11),
			Vector3(0.56, 0.82, 0.0), Vector3(0.68, 0.59, 0.25), Vector3(0.77, 0.71, 0.24),
			Vector3(0.83, 1.01, 0), Vector3(0.95, 0.94, 0.03), Vector3(1, 0.65, 0.12),
			Vector3(0.94, 0.29, 0.26), Vector3(0.64, -0.19, 0.29), Vector3(0.01, -0.46, 0.39)]:
			for i in 30:
				var a := -s * TAU * i / 30
				var x: float = ring.x * cos(a)
				var y: float = ring.x * sin(a)
				var scoop := _bell((y + 0.21) / 0.36) * _bell((x + 0.32) / 0.31)
				var p := center + across * (1.99 * x * (1 + 0.17 * y) + 0.45 * y) + Vector3.UP * 2.88 * y
				p += outward * (ring.y - 0.42 * scoop)
				_vertex(p, Vector3.ZERO, Color("795142").darkened(ring.z + 0.19 * scoop), 0)
		_close(start, 30)

	func _teeth(s: int) -> void:
		for i in 4:
			var x := s * (0.49 + 0.94 * i)
			var canine := i == 2
			var z := -13.49 + 0.119 * x * x
			var enamel := Color("c2a678").darkened(0.055 * i + rng.randf_range(0, 0.054))
			_pair(CRANIUM)
			_loft(Vector3(x, 0, z), [Vector4(1.28 if canine else 1.76, 0.15 if canine else 0.37, 0.19, 0.02),
				Vector4(1.89, 0.44, 0.36, 0), Vector4(2.29, 0.487, 0.42, 0.03), Vector4(2.96, 0.39, 0.33, 0.21)], enamel, 9)
			_pair(JAW)
			_loft(Vector3(x * 0.94, 0, z + 0.44), [Vector4(0.23, 0.38, 0.32, 0.2), Vector4(1.07, 0.46, 0.36, 0.05),
				Vector4(1.43, 0.43, 0.35, 0), Vector4(1.64 if canine else 1.52, 0.22 if canine else 0.31, 0.21, 0.09)], enamel.darkened(0.11), 9)
