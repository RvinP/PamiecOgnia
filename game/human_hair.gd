extends RefCounted

enum { TRAVELER = -1, ZAR, BROD, KRZEMIEN, ECHO, SLAD, STOL }

const PIGMENT := [Color("433932"), Color("211d1b"), Color("372820"), Color("2b231e"), Color("29201c"), Color("1c191a"), Color("2d231e")]
const PART := [-0.75, 0.4, 1.6, -0.25, -1.2, -0.65, -3.25]
const VOLUME := [1.4, 1.85, 1.15, 0.9, 0.42, 2.35, 0.1]
const WAVE := [0.63, 1.0, 0.72, 0.4, 0.46, 1.88, 0.21]
const FALL := [5.1, 1.55, 2.0, 3.9, 7.8, -0.85, 5.6]
const ASH := Color("ada499")

static func build(m, clan: int) -> void:
	var base: Color = PIGMENT[clan].lerp(m.hair, 0.15)
	_undercoat(m, clan, base.darkened(0.27))
	_nape(m, clan, base)
	for side in [-1.0, 1.0]:
		_sweep(m, clan, side, base)
		var temple := base.lerp(ASH, 0.42) if clan == ZAR else base
		_lock(m, [Vector3(7.1 * side, 17.5, -4.1), Vector3(7.9 * side, 15, -3.6),
			Vector3(7.85 * side, 12, -3.25), Vector3(7.35 * side, 9.6, -3.85)], 0.83, temple)
	match clan:
		TRAVELER:
			for i in 5:
				var h := float(i)
				_lock(m, [Vector3(-3.3, 19.4 + h * 0.7, -7.5 + h * 0.62), Vector3(-1.6, 20.7 + h * 0.86, -10.0 + h * 0.85),
					Vector3(1.5, 19.9 + h, -10.35 + h * 0.8), Vector3(4.5, 18.5 + h * 1.02, -9.45 + h * 0.8),
					Vector3(6.6, 16.25 + h * 0.85, -7.7 + h), Vector3(7.8, 15.5 + h * 0.52, -4.1 + h)], 1.05, base)
			_lock(m, [Vector3(-3.4, 21, -8), Vector3(-2, 19.4, -10.4), Vector3(0.7, 17.3, -10.55), Vector3(3.2, 16.1, -9.6)], 0.44, base)
		ZAR:
			for side in [-1.0, 1.0]:
				_lock(m, [Vector3(-0.9, 19.4, -8.7), Vector3(3.4 * side, 20.7, -9.55), Vector3(7.2 * side, 19.1, -7.05),
					Vector3(9.4 * side, 17.3, -3.7), Vector3(10.2 * side, 13.9, 0.7)], 0.52, base.lerp(ASH, 0.56))
		BROD:
			_lock(m, [Vector3(-2, 21, -7), Vector3(-6, 21.3, -8.1), Vector3(-9, 17, -6.2), Vector3(-8.8, 12.3, -6.6),
				Vector3(-10.2, 8.5, -5.9), Vector3(-9.7, 4.3, -6.7), Vector3(-10.8, 1.7, -5.6)], 0.76, base)
		KRZEMIEN:
			_lock(m, [Vector3(1.8, 20, -8), Vector3(-1.2, 21.4, -10.2), Vector3(-6.1, 19.5, -8.6),
				Vector3(-8.6, 16.3, -6.1), Vector3(-10.6, 15.1, -3.3), Vector3(-11.1, 11.6, -1)], 1.08, base.lightened(0.05))
		ECHO:
			_lock(m, [Vector3(0, 20, -8), Vector3(2.4, 19.6, -9.9), Vector3(5.8, 18.7, -8.1),
				Vector3(8.7, 15.6, -5), Vector3(9.3, 9.5, -3.9), Vector3(8.5, 6, -5.3)], 0.67, base.lerp(ASH, 0.18))
		SLAD:
			_tied_tail(m, base)
			_lock(m, [Vector3(1.6, 21, -8.1), Vector3(4.4, 18.9, -9.4), Vector3(5.3, 15, -9.7),
				Vector3(6.6, 12.6, -8.1), Vector3(6.5, 8.9, -8.4)], 0.51, base, 1.4)
		STOL:
			_lock(m, [Vector3(-0.1, 22, -7.5), Vector3(-2.6, 20, -10.4), Vector3(-3.2, 17.2, -10.5),
				Vector3(-5.3, 15.2, -9.4), Vector3(-6.7, 12.5, -7.6)], 0.68, base)
			_lock(m, [Vector3(3.8, 21.7, -6.8), Vector3(6.9, 19.2, -8), Vector3(6.7, 16.2, -8.5),
				Vector3(7.9, 12.6, -7.1), Vector3(7.25, 8.3, -7.7)], 0.46, base)
			for side in [-1.0, 1.0]:
				for i in 7:
					var f: float = m.rng.randf_range(0.0, 2.6)
					var tint := base.lerp(ASH, 0.31) if m.elder and i % 2 == 0 else base
					var end: float = m.rng.randf_range(-0.8, 8.15)
					_lock(m, [Vector3(side * 2, 21.2, -8), Vector3(side * (4.6 + f), 18.6 + f, -10.1),
						Vector3(side * (5.4 + f), 14.1 + f, -10.9 + f), Vector3(side * (7.4 + f), 11.6, -8.1),
						Vector3(side * (6.2 + f), 8.8, -9.2), Vector3(side * (7.6 + f), end, -7.1)], 0.21 + 0.14 * f, tint, 1.57)

static func _sweep(m, clan: int, side: float, base: Color) -> void:
	var rng: RandomNumberGenerator = m.rng
	var part: float = PART[clan]
	var wave: float = WAVE[clan]
	for i in 12:
		var f := (i + rng.randf_range(-0.18, 0.18)) / 11.0
		var brow := pow(1.0 - minf(f, 1.0), 2.7)
		var volume: float = VOLUME[clan] + rng.randf_range(-0.24, 0.38)
		var ripple := wave * rng.randf_range(-1.2, 1.2)
		var lift := volume * 0.62 + ripple * 0.52
		var tint := base
		if clan == ZAR and i < 7:
			tint = base.lerp(ASH, rng.randf_range(0.14, 0.58))
		elif (clan == ECHO or clan == KRZEMIEN) and i == 3:
			tint = base.lerp(ASH, 0.17)
		var path: Array[Vector3] = [
			Vector3(part * (1.0 - f * 0.77) - side * 0.21, 24.63 - 5.55 * brow - part * part * 0.044, -8.5 + 12 * f),
			Vector3(lerpf(part, side * 7.8, 0.51) + ripple, 25.6 - 5.35 * brow + lift - f * f * 0.97, -9.96 + 14.1 * f),
			Vector3(side * (7.48 - brow + volume * 0.7), 22.72 - 4.92 * brow + lift - f * f, -8.1 + f * 13.6 + ripple),
			Vector3(side * (8.85 - 0.89 * brow + volume), 18.15 - 2.81 * brow + ripple, -5.6 + f * 11.4 - ripple)]
		var z := -4.25 + f * 10.1
		if clan == SLAD:
			path.append(Vector3(8.25 * side, 15.55 + f * 2.6, 3.3 + f * 4.2))
			path.append(Vector3(5.95 * side, 15.65 + f * 1.5, 8.6 + f))
			path.append(Vector3(0.92 * side, 15.15 + f, 11.65))
		elif clan == TRAVELER or (clan == KRZEMIEN and side > 0 and i < 7):
			path.append(Vector3(side * (8.61 - 0.62 * f + volume), 15.22 + ripple, z + 1.7))
			path.append(Vector3(side * (8.1 - f), 14.51 - 5.75 * smoothstep(0.36, 0.89, f) + ripple, z + 3.18))
		else:
			var end: float = FALL[clan] + rng.randf_range(0.0, 3.35)
			if clan == ZAR or clan == KRZEMIEN:
				end += brow * 4.6
			var spread := 9.05 + volume * 0.86 - 1.1 * f * f
			path.append(Vector3(side * (spread + ripple), 13.68, z + ripple))
			path.append(Vector3(side * (spread - ripple * 0.55), lerpf(13.68, end, 0.42), z + 0.77 - ripple))
			path.append(Vector3(side * (spread + ripple * 0.7), lerpf(13.68, end, 0.77), z + 1.2 + ripple))
			path.append(Vector3(side * (spread - 0.42 + ripple), end, z + 1.38 - ripple))
		_lock(m, path, rng.randf_range(1.02, 1.56), tint, wave)

static func _nape(m, clan: int, base: Color) -> void:
	var rng: RandomNumberGenerator = m.rng
	var wave: float = WAVE[clan]
	for i in 28:
		var upper := i >= 16
		var f := (i - 16.0) / 11.0 if upper else i / 15.0
		var a := lerpf(-1.13, 1.13, f) + rng.randf_range(-0.055, 0.055)
		var out := Vector3(sin(a), 0, cos(a))
		var along := Vector3(out.z, 0, -out.x)
		var wobble := along * rng.randf_range(-1.45, 1.45) * wave
		var volume: float = VOLUME[clan] * 0.83 + rng.randf_range(-0.22, 0.34)
		var radius := out * Vector3(8.91 + volume, 0, 10.97 + volume)
		var tint := base.lerp(ASH, 0.19) if clan == ZAR and i % 4 == 1 else base
		var path: Array[Vector3]
		if clan == SLAD and not upper:
			path = [Vector3(0, 6.2, 0) + radius * 0.69, Vector3(0, 8.2, 0) + radius * 0.88,
				Vector3(0, 11.6, 0.7) + radius * 0.95, Vector3(5.1 * out.x, 13.7, 11.2 - absf(out.x) * 1.7),
				Vector3(1.18 * out.x, 15.2, 11.53)]
		else:
			var drift := along * (1.72 if clan == TRAVELER else 0.72)
			path = [Vector3(PART[clan] * 0.21, 24.54, 2.4) + out * 1.65 - drift,
				Vector3(0, 24.54 + volume * 0.55, 2.5) + out * 5.0 - drift + wobble,
				Vector3(0, 21.54, 1.0) + radius * 0.88 - drift * 0.72,
				Vector3(0, 17.39, 0.48) + radius - wobble * 0.64]
			if clan == SLAD:
				path.append(Vector3(4.5 * out.x, 16.7, 11.75 - absf(out.x) * 1.65))
				path.append(Vector3(1.2 * out.x, 15.78, 11.61))
			elif upper:
				for j in range(1, 4):
					path[j] += (out + Vector3.UP) * 0.64
				path.append(Vector3(0, 14.26, 0.1) + radius + out * 0.78 + wobble + drift * 0.72)
				path.append(Vector3(0, rng.randf_range(9.2, 13.05), 0) + radius + out * wave + drift - wobble * 0.5)
			else:
				var end: float = FALL[clan] + rng.randf_range(-0.25, 2.1)
				var taper := 0.68 if clan == TRAVELER else 0.95
				path.append(Vector3(0, 12.3, 0) + radius + wobble)
				path.append(Vector3(0, lerpf(12.3, end, 0.51), 0) + radius * lerpf(1, taper, 0.33) - wobble)
				path.append(Vector3(0, end, 0) + radius * taper + wobble + drift * 0.51)
		_lock(m, path, rng.randf_range(1.2, 1.93), tint, wave)

static func _tied_tail(m, base: Color) -> void:
	for i in 10:
		var angle := TAU * i / 10.0
		var x := sin(angle)
		var z := cos(angle)
		var end: float = m.rng.randf_range(2.1, 4.8)
		_lock(m, [Vector3(x, 15.4 + z, 10.9), Vector3(1.12 * x, 15.58 + z, 13.8),
			Vector3(1.93 * x, 14.55 + z, 15.2 + z), Vector3(2.5 * x + 0.51, 10.2, 16.1 + z * 1.8),
			Vector3(2.68 * x + 0.89, 6.86, 15.8 + z * 2.15), Vector3(2.33 * x + 1.24, end, 15.1 + z * 2.49)],
			1.05, base, 0.55, Vector3(x, z * 0.4, z))
	var start: int = m.points.size()
	for j in 3:
		var p := Vector3(0, 15.52, 11.92 + j * 0.49)
		m._taper(p, p + Vector3(0.08, 0.06, 0.54), 1.71, 1.63, Color("733e28").darkened(j * 0.09), 14)
	for i in range(start, m.points.size()):
		var tint: Color = m.tints[i]
		tint.a = 0.16
		m.tints[i] = tint

static func _lock(m, path: Array[Vector3], width: float, tint: Color, wave := 0.6, facing := Vector3.ZERO) -> void:
	var rng: RandomNumberGenerator = m.rng
	var dye := tint.darkened(rng.randf_range(-0.16, 0.12))
	var offset := rng.randf_range(0, 20)
	var stray := rng.randf_range(0.64, 1.15) * (-1 if rng.randi() % 2 else 1)
	var wisp := rng.randf_range(0.023, 0.083)
	var reach := rng.randf_range(0.24, 1.2) * (wave + 0.3)
	var steps := (path.size() - 1) * 2
	var last := path[0]
	var across := Vector3.ZERO
	var length := 0.0
	for row in steps + 1:
		var j := mini(row >> 1, path.size() - 2)
		var a := path[maxi(0, j - 1)]
		var b := path[j]
		var c := path[j + 1]
		var d := path[mini(j + 2, path.size() - 1)]
		var u := row * 0.5 - j
		var p := b.cubic_interpolate(c, a, d, u)
		var tangent := (b.cubic_interpolate(c, a, d, u + 0.01) - p).normalized()
		var outward := Vector3(p.x, maxf(0, p.y - 14.6), p.z - 0.5).normalized() if facing == Vector3.ZERO else facing
		var right := tangent.cross(outward).normalized()
		if right.dot(across) < 0:
			right = -right
		across = (right + across * 0.46).slide(tangent).normalized()
		var normal := across.cross(tangent)
		length += p.distance_to(last)
		last = p
		var t := float(row) / steps
		var span := width * (0.46 + 0.54 * smoothstep(0, 0.27, t)) * (1.0 - 0.975 * smoothstep(0.58, 1, t))
		var shade := dye.darkened(0.35 * (1 - smoothstep(0.0, 0.39, t)) - 0.07 * t)
		var start: int = m.points.size()
		for col in 5:
			var x := col * 0.5 - 1.0
			var pos := p + span * (across * x + normal * (0.18 - 0.56 * x * x))
			var n := (normal + across * (0.75 * x)).normalized()
			_vertex(m, pos, n, shade.darkened(0.24 * x * x), Vector2(offset + x * width, length))
		var lift := sin(PI * t)
		var tip := p + across * (stray * (span + wave * lift * 0.53)) + normal * (lift * reach - 0.09)
		for col in 2:
			var edge := wisp * (2 * col - 1)
			_vertex(m, tip + across * edge * (1 - 0.91 * t), normal, shade.lightened(0.055), Vector2(offset + edge, length))
		if row:
			_stitch(m, start, 7, 5)
			_stitch(m, start + 5, 7, 2)

static func _undercoat(m, clan: int, base: Color) -> void:
	const SIDES := 52
	const CROWN := [21.86, 23.2, 24.09, 24.77]
	for i in SIDES + 1:
		var a := TAU * i / SIDES - PI
		var angle := absf(a)
		var line := 18.69 + smoothstep(0.14, 0.71, angle) - 3.14 * smoothstep(0.72, 1.13, angle)
		line += 2.66 * smoothstep(1.26, 1.48, angle) - 4.41 * smoothstep(1.03, 1.26, angle)
		line -= 6.86 * smoothstep(1.66, 2.03, angle) + 2.46 * smoothstep(2.01, 2.9, angle)
		line += sin(11 * a) * 0.19 + sin(7 * a) * 0.21
		var tint := base.lerp(ASH, 0.2 * smoothstep(0.3, 1.3, angle) * (1.0 - smoothstep(1.3, 2.3, angle))) if clan == ZAR else base
		var start: int = m.points.size()
		for j in 11:
			var y: float = lerpf(line, 20.25, j / 6.0) if j <= 6 else CROWN[j - 7]
			var shape: Vector3
			if y < 10:
				shape = Vector3(6.1, 7.23, 0.44).lerp(Vector3(7.8, 9.6, 0), (y - 5) / 5)
			elif y < 14.4:
				shape = Vector3(7.8, 9.6, 0).lerp(Vector3(8, 10.1, 0), (y - 10) / 4.4)
			elif y < 18:
				shape = Vector3(8, 10.1, 0).lerp(Vector3(7.8, 9.8, 0.3), (y - 14.4) / 3.6)
			elif y < 22:
				shape = Vector3(7.8, 9.8, 0.3).lerp(Vector3(6.5, 8.5, 1), (y - 18) / 4.0)
			else:
				shape = Vector3(6.5, 8.5, 1).lerp(Vector3(1.3, 2.45, 1), pow((y - 22) / 2.77, 1.53))
			var pad := -0.26 if j == 0 else 0.38 + sin(9 * a + y * 0.24) * 0.078
			var p := Vector3((shape.x + pad) * sin(a), y, shape.z - (shape.y + pad) * cos(a))
			var n := Vector3(sin(a), (y - 14.5) * 0.066 + 2.3 * smoothstep(21.86, 24.86, y), -cos(a)).normalized()
			_vertex(m, p, n, tint, Vector2(a * 9.3 + 0.15 * y, y))
		if i:
			_stitch(m, start, 11, 11)
	var top: int = m.points.size()
	_vertex(m, Vector3(0, 24.97, 1), Vector3.UP, base, Vector2(0, 25))
	for i in SIDES:
		var end := top - (SIDES - i) * 11 - 1
		m._triangle(end, end + 11, top)

static func _stitch(m, start: int, stride: int, count: int) -> void:
	for i in range(start, start + count - 1):
		m._triangle(i - stride, i, i - stride + 1)
		m._triangle(i - stride + 1, i, i + 1)

static func _vertex(m, p: Vector3, n: Vector3, tint: Color, uv: Vector2) -> void:
	tint.a = 0.86
	m.points.append(m.origin + p)
	m.normals.append(n)
	m.uv.append(uv)
	m.tints.append(tint)
	m.bones.append(m.bone)
	m.bones.append(0)
	m.bones.append(0)
	m.bones.append(0)
	m.weights.append(1)
	m.weights.append(0)
	m.weights.append(0)
	m.weights.append(0)
