extends RefCounted

const RIVERS := ["Zakole", "Kamienny jar", "Rozlewisko"]
const CLANS := ["Żar", "Bród", "Krzemień", "Echo", "Czerwony Ślad", "Ostatni Stół"]
const WATER := -0.075
var world_seed: int
var aramis: bool
var perch: Vector2
var shape: int
var angle: float
var stretch: Vector2
var ford_x: float
var phase: float
var start: Vector2
var floor_height: float
var fire: Vector2
var ford: Vector2
var wound: Vector2
var branch: Vector2
var camps: Array[Vector2] = []
var trail: Array[Vector2] = []
var blocks: Dictionary = {}

func _init(value: int, early := false) -> void:
	world_seed = value
	aramis = early
	var rng := RandomNumberGenerator.new()
	rng.seed = value ^ 4400000 if early else value
	var roll := rng.randf()
	shape = 0 if roll < 0.5 else (1 if roll < 0.8 else 2)
	angle = rng.randf_range(-PI, PI)
	stretch = Vector2(rng.randf_range(0.92, 1.17), rng.randf_range(0.94, 1.18))
	phase = rng.randf_range(-PI, PI)
	ford_x = rng.randf_range(-9.0, 9.0)
	var side := 1.0 if rng.randf() > 0.5 else -1.0
	start = project(Vector2(rng.randf_range(-8, 8), 46))
	fire = project(Vector2(rng.randf_range(-6, 6), 28))
	ford = project(Vector2(ford_x, river(ford_x)))
	wound = project(Vector2(side * rng.randf_range(8, 21), rng.randf_range(-41, -32)))
	branch = start.lerp(fire, 0.65) + (fire - start).normalized().orthogonal() * 1.65
	camps = [fire + project(Vector2(-6, -2)), project(Vector2(ford_x - side * 9, 14)),
		project(Vector2(side * 33, 17)), project(Vector2(-side * 29, -23)),
		project(Vector2(-side * 28, 24)), project(Vector2(side * 29, -19))]
	trail = [start, fire, project(Vector2(ford_x, 14)), ford, project(Vector2(ford_x, -14)), wound]
	floor_height = terrain_height(start)
	var forward := start.direction_to(fire)
	if aramis:
		perch = start + forward * 7.0
		block(perch, 0.35)
	var right := forward.orthogonal()
	for sign_x: int in [-1, 1]:
		var wall := start + right * 1.29 * sign_x
		block(wall + forward * 1.03, 0.5)
		block(wall, 0.43)
		block(wall - forward * 0.8, 0.43)
	for offset in [-0.74, 0.0, 0.74]:
		block(start - forward * 1.14 + right * offset, 0.29)

func project(point: Vector2) -> Vector2:
	return (point * stretch).rotated(angle)

func local(point: Vector2) -> Vector2:
	return point.rotated(-angle) / stretch

func river(x: float) -> float:
	match shape:
		0: return 5.2 * sin(x * 0.105 + phase) + sin(0.25 * x)
		1: return 2.4 * sin(x * 0.145 + phase) + 1.7 * sin(x * 0.062)
		_: return 3.6 * cos(0.09 * x + phase)

func width(x: float) -> float:
	return (3.7 if shape == 0 else (2.6 if shape == 1 else 7.3)) + sin(x * 0.33 + phase) * 0.62

func edge(point: Vector2) -> float:
	var q := local(point)
	var a := q.angle()
	return q.length() - 61.0 - 4.0 * sin((3 + shape) * a + phase) - 3.0 * cos(7 * a + phase)

func height_at(point: Vector2) -> float:
	var distance := point.distance_squared_to(start)
	if aramis and distance < 144.0:
		if distance <= 64.0:
			return floor_height
		return lerpf(floor_height, terrain_height(point), smoothstep(64.0, 144.0, distance))
	if distance < 5.76:
		return floor_height
	var height := terrain_height(point)
	return lerpf(floor_height, height, smoothstep(5.76, 25.0, distance)) if distance < 25.0 else height

func terrain_height(point: Vector2) -> float:
	var q := local(point)
	var bank := absf(q.y - river(q.x)) - width(q.x)
	var channel := maxf(-2.2, bank * 0.51)
	if bank < 0:
		return maxf(channel, -0.26 - smoothstep(1.7, 3.8, absf(q.x - ford_x)) * 2.0)
	var ground := 1.25 + 0.53 * sin(q.x * 0.21 + phase) + 0.53 * sin(q.y * 0.18 - q.x * 0.066)
	var rise := smoothstep(38, 63, q.length()) * (4.0 + 1.9 * sin(q.x * 0.41))
	if aramis:
		rise *= 0.38
	elif shape == 1:
		rise += 5.0 * smoothstep(13, 30, absf(q.x)) * smoothstep(0, 10, bank)
	return ground * smoothstep(0, 8, bank) + rise

func at(point: Vector2, up := 0.0) -> Vector3:
	return Vector3(point.x, height_at(point) + up, point.y)

func on_trail(point: Vector2, margin: float) -> bool:
	for i in range(trail.size() - 1):
		if Geometry2D.get_closest_point_to_segment(point, trail[i], trail[i+1]).distance_squared_to(point) < margin * margin:
			return true
	return false

func block(point: Vector2, radius: float) -> void:
	_change_block(point, radius, true)

func unblock(point: Vector2, radius: float) -> void:
	_change_block(point, radius, false)

func _change_block(point: Vector2, radius: float, enable: bool) -> void:
	var r := radius + 0.36
	var extent := Vector2.ONE * r
	var low := Vector2i(((point - extent) / 4.0).floor())
	var high := Vector2i(((point + extent) / 4.0).floor())
	var obstacle := Vector3(point.x, point.y, r*r)
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var cell := Vector2i(x, y)
			if enable:
				if not blocks.has(cell):
					blocks[cell] = []
				blocks[cell].append(obstacle)
			elif blocks.has(cell):
				blocks[cell].erase(obstacle)

func walkable(point: Vector2) -> bool:
	if edge(point) > 0.0 or height_at(point) < -0.48:
		return false
	var cell := Vector2i((point / 4.0).floor())
	if blocks.has(cell):
		for b: Vector3 in blocks[cell]:
			if point.distance_squared_to(Vector2(b.x, b.y)) < b.z:
				return false
	return true
