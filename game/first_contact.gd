extends Node3D

signal hit(damage: int)
signal call_out(at: Vector3, pitch: float)

const Valley := preload("res://game/valley.gd")
const STRIKE := 0.48
const CLEARANCE_SQUARED := 0.58
var actor := preload("res://game/ramidus.gd").new()
var valley: Valley
var forward: Vector2
var facing: Vector2
var point: Vector2
var target: Vector2
var action := "perch"
var phase := 0.0

func setup(m: Valley) -> void:
	valley = m
	forward = m.start.direction_to(m.perch)
	facing = -forward
	point = m.perch - forward * 0.82
	add_child(actor)
	_place(2.4)
	actor.pose(action, 0.0)

func _place(height := 0.0) -> void:
	actor.position = valley.at(point, height)
	actor.rotation.y = atan2(-facing.x, -facing.y)

func _begin(next: String) -> void:
	action = next
	phase = 0.0

func clear_step(next: Vector2) -> bool:
	var offset := next - valley.start
	return offset.dot(forward) <= 4.65 and absf(offset.cross(forward)) <= 2.45 and next.distance_squared_to(point) > CLEARANCE_SQUARED

func _outside(player: Vector2) -> bool:
	return (player - valley.start).dot(forward) >= 1.8

func hint(player: Vector2, look: Vector2) -> String:
	if action == "flee" or action == "recoil":
		return "Ucieka. Kapsuła znowu odlicza."
	var delta := point - player
	if delta.dot(look) < delta.length() * 0.56:
		return "Obróć się w " + ("prawo" if look.cross(delta) > 0.0 else "lewo")
	if not _outside(player):
		return "W    Wyjdź z kapsuły"
	match action:
		"perch", "climb": return "Spójrz na gałąź przed sobą."
		"rise": return "Staje na dwóch nogach…"
		"run", "coil": return "A / D    Zejdź z linii ataku"
	if delta.length() > 2.8:
		return "W    Podejdź na zasięg włóczni"
	return "Wyceluj w tułów    ·    LPM    Odeprzyj atak"

func strike(player: Vector2, look: Vector2, pitch: float) -> void:
	if not _outside(player) or (action != "swipe" and action != "recover"):
		return
	var delta := point - player
	if delta.length_squared() > 2.8 * 2.8 or delta.dot(look) <= 0.0 or absf(delta.cross(look)) > 0.49:
		return
	var aim := atan2(-0.74, delta.length())
	if absf(pitch - aim) > 0.41:
		return
	_begin("recoil")
	call_out.emit(actor.position + Vector3.UP, 1.47)

func advance(dt: float, player: Vector2) -> bool:
	var outside := _outside(player)
	if not outside and (action == "coil" or action == "swipe" or action == "recover"):
		_begin("run")
	var previous := phase
	phase += dt
	var height := 0.0
	var pose := action
	var t := phase
	match action:
		"perch":
			height = 2.4
			if outside:
				_begin("climb")
				call_out.emit(actor.position, 0.83)
		"climb":
			t = minf(1.0, phase / 1.92)
			var arc := sin(PI * smoothstep(0.0, 0.92, t))
			point = valley.perch - forward.rotated(arc * 1.27) * lerpf(0.82, 0.48, smoothstep(0.0, 0.27, t))
			height = 2.4 * (1.0 - smoothstep(0.24, 1.0, t)) + 0.07 * sin(PI * t * 6.0)
			facing = valley.perch.direction_to(point)
			if t >= 1.0:
				_begin("rise")
		"rise":
			t = minf(1.0, phase / 1.45)
			facing = facing.slerp(point.direction_to(player), dt * 3.0)
			if t >= 1.0:
				_begin("run")
		"run":
			facing = point.direction_to(player)
			if not outside:
				var retreat := maxf(0.0, 4.1 - (point - valley.start).dot(forward))
				point += forward * minf(retreat, 3.1 * dt)
				pose = "run" if retreat > 0 else "idle"
				t = -phase
			else:
				var gap := point.distance_to(player)
				point += facing * clampf(gap - 1.95, 0.0, 3.1 * dt)
				if gap <= 1.96:
					target = point + facing * maxf(0.0, gap - 1.02)
					_begin("coil")
					call_out.emit(actor.position + Vector3.UP, 1.0)
		"coil":
			t = minf(1.0, phase / 0.93)
			if t >= 1.0:
				_begin("swipe")
		"swipe":
			t = minf(1.0, phase / 0.8)
			var next := point.move_toward(target, dt * 2.55)
			if next.distance_squared_to(player) > CLEARANCE_SQUARED:
				point = next
			if previous < STRIKE and phase >= STRIKE:
				var delta := player - point
				if delta.length_squared() < 2.25 and delta.dot(facing) > 0 and absf(delta.cross(facing)) < 0.67:
					hit.emit(25)
			if t >= 1.0:
				_begin("recover")
		"recover":
			pose = "idle"
			if phase >= 1.85:
				_begin("run")
		"recoil":
			t = minf(1.0, phase / 0.65)
			if t >= 1.0:
				var side := forward.orthogonal()
				if (point - valley.start).dot(side) < 0.0:
					side = -side
				target = valley.perch + forward * 0.36 + side * 3.4
				_begin("flee")
		"flee":
			pose = "run"
			facing = facing.rotated(clampf(facing.angle_to(point.direction_to(target)), -dt * 10, dt * 10))
			point = point.move_toward(target, dt * 3.1)
			if phase >= 1.65 or point.distance_squared_to(target) < 0.1:
				return true
	_place(height)
	actor.pose(pose, t)
	return false
