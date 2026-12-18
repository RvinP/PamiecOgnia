extends RefCounted

const SIDE := 40
const RING := 2 * SIDE
const INNER := 8
const OUTER := 22
const LOWER_LID := 11.36
const UPPER_LID := 12.24
const LEVELS := [
	0.0, 0.28, 0.65, 1.1, 1.65, 2.1, 2.5, 2.86, 3.15, 3.43, 3.68, 3.88,
	4.06, 4.22, 4.31, 4.38, 4.46, 4.56, 4.73, 4.9, 5.08, 5.3, 5.55, 5.86,
	6.17, 6.45, 6.73, 6.98, 7.16, 7.32, 7.48, 7.64, 7.81, 8.0, 8.24, 8.51,
	8.8, 9.12, 9.48, 9.8, 10.06, 10.3, 10.5, 10.69, 10.87, 11.06, 11.21,
	11.31, LOWER_LID, UPPER_LID, 12.32, 12.47, 12.65, 12.8, 12.98, 13.2,
	13.46, 13.76, 14.05, 14.4, 14.8, 15.2, 15.48, 15.7, 15.95, 16.3,
	16.55, 16.8, 17.35, 18.0, 19.1, 20.2, 21.2, 22.0, 22.75, 23.5, 24.0, 24.35, 24.49
]
const PROFILE := [
	Vector4(0, 1.15, 7.9, -5.7), Vector4(0.65, 3.8, 8.86, -1.7),
	Vector4(1.65, 5.03, 9.18, 1.72), Vector4(2.86, 5.92, 9.08, 3.64),
	Vector4(4.06, 6.37, 9.31, 5.68), Vector4(5.86, 6.71, 9.52, 7.6),
	Vector4(7.81, 7.19, 9.56, 8.75), Vector4(10, 7.8, 9.6, 9.6),
	Vector4(11.06, 7.8, 9.65, 9.72), Vector4(12.47, 7.8, 9.74, 9.87),
	Vector4(14.4, 8, 10.1, 10.1), Vector4(18, 7.8, 9.5, 10.1),
	Vector4(22, 6.4, 7.4, 9.4), Vector4(24, 3, 4, 6), Vector4(24.5, 0, -1, 1)
]
const IRIS := [Color("617061"), Color("98753d"), Color("57412c"), Color("84542f"), Color("655030"), Color("705f42"), Color("85918b")]

var points: PackedVector3Array
var normals: PackedVector3Array
var tints: PackedColorArray
var uv: PackedVector2Array
var triangles: PackedInt32Array
var origin: Vector3
var skin: Color
var hair: Color
var rng: RandomNumberGenerator
var start: int
var kin: int
var jaw: float
var cheek: float
var hollow: float
var age: float
var brow: float
var scowl: float
var eye: float
var span: float
var opening: float
var cant: float
var bridge: float
var reach: float
var bend: float
var mouth: float
var lip: float
var frown: float
var skew: float
var elder: bool

static func build(m, clan: int) -> void:
	var head = new()
	head._model(m, clan)

func _model(m, clan: int) -> void:
	points = m.points
	normals = m.normals
	tints = m.tints
	uv = m.uv
	triangles = m.triangles
	origin = m.origin
	skin = Color(m.skin, 0.0)
	hair = Color(m.hair, 0.86)
	rng = m.rng
	start = points.size()
	kin = clan
	var i := clan + 1
	elder = m.elder
	jaw = [-0.14, -0.5, 0.58, -0.34, 0.63, 0.34, 0.63][i] + rng.randf_range(-0.15, 0.15)
	cheek = [0.42, 0.84, 0.58, 0.98, 0.7, 1.04, 1.17][i]
	hollow = [0.23, 0.6, 0.34, 0.19, 0.31, 0.95, 1.04][i]
	age = [0.35, 1.0, 0.51, 0.29, 0.56, 0.82, 0.62][i]
	brow = [0.47, 0.75, 1.27, 0.85, 1.21, 1.58, 1.74][i]
	scowl = [-0.07, -0.13, 0.26, 0.16, 0.19, 0.29, 0.38][i]
	eye = [3.12, 3.19, 3.42, 3.27, 3.36, 3.08, 3.52][i] + rng.randf_range(-0.07, 0.07)
	span = [1.52, 1.43, 1.55, 1.58, 1.45, 1.41, 1.62][i]
	opening = [0.78, 0.72, 0.8, 0.85, 0.75, 0.64, 0.69][i]
	cant = [-0.12, -0.08, 0.01, 0.18, 0.06, 0.1, 0.16][i]
	bridge = [0.86, 1.05, 1.28, 0.99, 1.17, 1.24, 1.32][i]
	reach = [1.09, 0.93, 0.89, 0.96, 1.08, 1.17, 1.0][i]
	bend = [0.05, -0.14, 0.23, 0.06, -0.14, -0.29, 0.14][i]
	mouth = [2.69, 2.74, 3.14, 2.82, 2.85, 2.94, 3.19][i]
	lip = [0.87, 0.73, 0.98, 1.06, 0.94, 0.78, 0.82][i]
	frown = [0.13, 0.22, 0.35, -0.04, 0.21, 0.33, 0.17][i]
	skew = rng.randf_range(-0.12, 0.12)
	if elder:
		age = 1.19
		jaw = -0.3
		hollow = 1.38
		bend = -0.51
		skew = 0.18
	_skull()
	for s in [-1, 1]:
		_eye(s)
		_brow(s)
		_ear(s)
	if kin == 3:
		_beard()
	elif kin == -1 or kin == 5:
		_stubble()
	var bones: PackedInt32Array = m.bones
	var weights: PackedFloat32Array = m.weights
	var bone: int = m.bone
	bones.resize(points.size() * 4)
	weights.resize(points.size() * 4)
	for j in range(start * 4, points.size() * 4, 4):
		bones[j] = bone
		weights[j] = 1.0
		for k in range(j + 1, j + 4):
			bones[k] = 0
			weights[k] = 0.0
	assert(points.size() - start < 12000)

func _vertex(p: Vector3, color: Color, tex: Vector2, normal := Vector3.ZERO) -> void:
	points.append(p)
	normals.append(normal)
	tints.append(color)
	uv.append(tex)

func _triangle(a: int, b: int, c: int) -> void:
	triangles.append(a)
	triangles.append(b)
	triangles.append(c)

func _grid(base: int, width: int, height: int, wrap := false, flip := false) -> void:
	for row in height:
		for col in width:
			var a := base + row * width + col
			var left := a - 1 if col > 0 else (a + width - 1 if wrap else a)
			var right := a + 1 if col + 1 < width else (a - width + 1 if wrap else a)
			var down := a - width if row > 0 else a
			var up := a + width if row + 1 < height else a
			var n := (points[up] - points[down]).cross(points[right] - points[left]).normalized()
			normals[a] = -n if flip else n
			if up == a or right == a:
				continue
			if flip:
				_triangle(a, up, right)
				_triangle(right, up, right + width)
			else:
				_triangle(a, right, up)
				_triangle(right, right + width, up)

func _skull() -> void:
	var radial := PackedVector2Array()
	var corner := asin((eye + span) / 7.8)
	for c in range(-SIDE, SIDE):
		var a := absi(c)
		var angle: float
		if a <= INNER:
			angle = asin((eye - span) * a / (INNER * 7.8))
		elif a <= OUTER:
			angle = asin((eye + span * (float(a - INNER) / (OUTER - INNER) * 2.0 - 1.0)) / 7.8)
		elif a <= 32:
			var t := (a - OUTER) / 10.0
			angle = lerpf(corner, PI * 0.5, t * (0.57 + 0.43 * t))
		else:
			angle = PI * 0.5 + (a - 32) * PI / 16.0
		radial.append(Vector2(signi(c) * sin(angle), cos(angle)))
	var section := 1
	for y: float in LEVELS:
		while y > PROFILE[section].x:
			section += 1
		var lo: Vector4 = PROFILE[section - 1]
		var hi: Vector4 = PROFILE[section]
		var r := lo.lerp(hi, inverse_lerp(lo.x, hi.x, y))
		var lower := smoothstep(0.0, 2.0, y) * (1.0 - smoothstep(4.0, 10.0, y))
		var width := r.y + (jaw * 0.8 - 0.28) * lower - hollow * 0.34 * _bell((y - 6.8) / 1.65)
		var muzzle := lerpf(0.76, 1.55, smoothstep(5.5, 10.0, y))
		for d in radial:
			var x := d.x * width
			var z := lerpf(r.w, -r.z, 0.5 + 0.5 * d.y)
			var p := Vector3(x, y, z)
			var color := skin.darkened(rng.randf_range(-0.021, 0.021) + 0.15 * (1.0 - smoothstep(0.0, 2.0, y)))
			if d.y > 0.0 and y < 18.0:
				var fade := smoothstep(0.0, 0.53, d.y) * smoothstep(0.0, 0.9, y)
				var a := absf(x)
				var s := signf(x)
				var malar := _bell((a - 4.89) / 2.11) * _bell((y - 9.05 - 0.24 * (a - 4.89)) / 1.75)
				var gaunt := _bell((a - 4.86) / 1.38) * _bell((y - 6.08 - 0.42 * (a - 4.86)) / 1.86)
				var plane := d.x * d.x * (1.0 - smoothstep(12.6, 17.8, y))
				p.z -= fade * (muzzle * plane + cheek * malar - hollow * gaunt)
				p.x += s * fade * (0.38 * malar - hollow * 0.29 * gaunt)
				p.x += skew * lower
				color = color.lerp(Color(0.68, 0.31, 0.21, 0), 0.19 * malar)
				color = color.darkened(0.21 * hollow * gaunt + 0.09 * _bell((a - 6.3) / 1.1) * _bell((y - 12.42) / 2.25))
				_vertex(origin + p, color, Vector2(x, y - z * 0.32))
				if y < 8.0:
					_lower_face(x, y, fade)
				if y >= 6.45 and y < 14.8:
					_nose(x, y, fade)
				if y > 8.8:
					_orbit(x, y, fade)
				if kin == 2 or kin >= 4:
					_mark(x, y)
			else:
				_vertex(origin + p, color, Vector2(x + 0.61 * z, y - 0.39 * z))
	_grid(start, RING, LEVELS.size(), true)
	var crown := points.size() - RING
	for col in range(1, RING - 1):
		_triangle(start, start + col + 1, start + col)
		_triangle(crown, crown + col, crown + col + 1)

func _bell(t: float) -> float:
	return exp(-t * t)

func _lower_face(x: float, y: float, fade: float) -> void:
	var a := absf(x)
	var u := a / mouth
	var width := 1.0 - smoothstep(0.7, 1.06, u)
	var center := _bell(a / 2.47)
	var pad := _bell((y - 1.6) / 1.05) * center
	var recess := _bell((y - 3.11) / 0.38) * _bell(a / 1.78)
	var corner := _bell((u - 1.0) / 0.17) * _bell((y - 4.29) / 0.51)
	var fold := a - 1.89 - (7.42 - y) * (0.59 - 0.048 * (7.42 - y))
	var crease := _bell(fold / (0.2 + age * 0.09)) * _bell((y - 5.96) / 1.93)
	var jowl := _bell((fold - 0.59) / 0.65) * _bell((y - 4.62) / 2.06)
	var philtrum := _bell((y - 5.9) / 0.76) * (0.13 * _bell((a - 0.45) / 0.23) - 0.1 * _bell(a / 0.26))
	var seam := _bell((y - 4.38) / 0.088) * (1.0 - smoothstep(0.88, 1.1, u))
	var upper := _bell((y - 4.73) / 0.345) * width
	var bottom := _bell((y - 4.04) / 0.35) * width
	var bow := 0.064 * _bell((a - 0.58) / 0.42) - 0.027 * _bell(a / 0.33)
	var dy := bow - frown * u * u + x * skew * 0.38
	var p := points[-1]
	p.y += (dy - (y - 4.38) * (1.0 - lip + 0.33 * u * u)) * _bell((y - 4.38) / 1.4) * (1.0 - smoothstep(0.97, 1.47, u))
	p.z -= fade * (pad * (0.46 + jaw * 0.34 - 0.1 * _bell(a / 0.34)) - recess * 0.25)
	p.z -= fade * (0.6 * _bell((y - 5.19) / 2.19) * _bell(a / 3.19) + philtrum - 0.22 * corner)
	p.z -= lip * (0.33 * upper + 0.42 * bottom - 0.073 * seam)
	p.z += fade * ((0.09 + age * 0.16) * crease - jowl * age * 0.29)
	points[-1] = p
	var color := tints[-1].darkened(0.15 * recess + 0.23 * corner + (0.11 + 0.16 * age) * crease)
	if kin == 3 or kin == 5 or kin == -1:
		var jawline := 2.25 + 0.126 * a * a + 1.04 * _bell(a / 1.3)
		var chin := 1.0 - smoothstep(jawline - 0.6, jawline + 0.94, y)
		var moustache := _bell((y - 5.89 + 0.14 * a * a) / 0.77) * (1.0 - smoothstep(2.5, 3.54, a))
		var shadow := 0.74 if kin == 3 else (0.51 if kin == 5 else 0.39)
		color = color.lerp(Color(hair, 0.0), maxf(chin, moustache) * shadow * (1.0 - 0.63 * width * _bell((y - 4.38) / 0.7)))
	color = color.lerp(Color(skin.r * 0.76, skin.g * 0.56, skin.b * 0.7, 0), upper)
	color = color.lerp(Color(skin.r * 0.94, skin.g * 0.71, skin.b * 0.87, 0), bottom)
	tints[-1] = color.lerp(Color(0.125, 0.055, 0.049, 0), seam * 0.96)

func _nose(x: float, y: float, fade: float) -> void:
	var a := absf(x - bend * _bell((y - 9.38) / 1.86)) / bridge
	if a > 3.9:
		return
	var root := smoothstep(7.0, 8.44, y) * (1.0 - smoothstep(8.35, 14.7, y))
	var ridge := root * _bell(a / (0.89 + 0.15 * root))
	var tip := _bell(a / 1.01) * _bell((y - 8.24) / 0.84)
	var wing := _bell((a - 1.37) / 0.59) * _bell((y - 7.93) / 0.65)
	var base := _bell((a - 1.97) / 0.22) * _bell((y - 7.86) / 0.7)
	var septum := _bell(a / 0.41) * _bell((y - 7.48) / 0.44)
	var nostril := _bell((a - 1.04) / 0.45) * _bell((y - 7.48 - 0.25 * (a - 1.04)) / 0.206)
	var p := points[-1]
	p.z -= fade * (reach * (2.1 * ridge + 0.97 * tip + 0.71 * septum) + 1.14 * wing - 0.19 * base - 0.48 * nostril)
	p.y -= 0.13 * septum + 0.18 * tip
	points[-1] = p
	var color := tints[-1].lerp(Color(0.66, 0.29, 0.21, 0), 0.23 * (tip + wing))
	color = color.darkened(0.22 * base + 0.12 * wing + 0.21 * _bell((y - 7.29) / 0.29) * _bell(a / 1.82))
	tints[-1] = color.lerp(Color(0.102, 0.042, 0.036, 0), smoothstep(0.12, 0.84, nostril))

func _arch(x: float) -> float:
	var t := (absf(x) - eye) / 2.19
	return 13.38 + 0.24 * _bell((t - 0.39) / 0.69) - 0.21 * t * t + scowl * (t - 0.83) + signf(x) * (skew + 0.07)

func _orbit(x: float, y: float, fade: float) -> void:
	var a := absf(x)
	var s := signf(x)
	var u := (a - eye) / span
	var arch := _arch(x)
	var socket := _bell(u / 1.37) * _bell((y - 11.87) / 1.31)
	var rim := _bell((y - arch) / 0.92) * _bell((a - 2.79) / 3.11)
	var furrow := _bell((a - 0.42 - 0.21 * (y - 14.0)) / 0.17) * _bell((y - 14.09) / 0.96)
	var p := points[-1]
	p.z += fade * ((0.91 + 0.29 * brow) * socket - brow * rim + (0.07 + age * 0.12) * furrow)
	var shadow := 0.34 * socket + 0.26 * furrow
	if absf(u) < 1.85 and y < 13.76:
		var top := y > 11.8
		var v := y - (UPPER_LID if top else LOWER_LID)
		var arching := pow(maxf(0.0, 1.0 - u * u), 0.72)
		var height := 0.025 + 0.458 * opening * arching * (1.0 + s * skew * 0.4)
		var angle := cant * u + s * 0.051 - 0.064 * _bell((u + 0.88) / 0.25)
		var line := angle + (height * (1.02 - 0.26 * u) if top else -height * (0.98 + 0.21 * u))
		var across := 1.0 - smoothstep(1.0, 1.59, absf(u))
		p.y += across * (line + (-0.44 if top else 0.44)) * _bell(v / 0.95)
		var lid := _bell(u / 0.99) * _bell(v / (0.69 if top else 0.6))
		var roll := _bell((v - (0.12 if top else -0.13)) / 0.13) * across
		var fold := _bell((v - (0.49 if top else -0.5)) / 0.12) * _bell(u / 1.07)
		var bag := _bell((v + 0.76) / 0.28) * _bell((u + 0.11) / 1.09) if not top else 0.0
		var tired := 0.94 if kin == -1 else age
		p.z -= lid * 1.02 + roll * 0.105 - fold * 0.1 + tired * bag * 0.16
		shadow += fold * (0.13 + 0.1 * age) + bag * tired * 0.11
		shadow += across * _bell(v / 0.079) * (0.54 if top else 0.22)
	if y > 14.4:
		var line := y - 0.14 * cos(x * 1.35) - 0.055 * a
		var wrinkle := (_bell((line - 15.41) / 0.165) + _bell((line - 16.35) / 0.19)) * _bell(a / 4.46)
		p.z += age * wrinkle * 0.093
		shadow += 0.19 * age * wrinkle
	elif a > eye + span:
		var dx := a - eye - span
		var ray := y - 11.79 - cant
		var crease := (_bell((ray + dx * 0.53) / 0.13) + _bell((ray - dx * 0.32) / 0.15)) * _bell((dx - 0.76) / 0.73)
		p.z += age * crease * 0.109
		shadow += age * crease * 0.22
	points[-1] = p
	tints[-1] = tints[-1].darkened(shadow * fade)

func _mark(x: float, y: float) -> void:
	if kin == 2:
		var a := absf(x)
		var stroke := y - 8.84 - 0.32 * (a - 3.2) + 0.09 * x + 0.069 * sin(x * 4.7)
		var paint := smoothstep(1.67, 2.64, a) * (1.0 - smoothstep(5.85, 7.19, a))
		paint *= (1.0 - smoothstep(0.22, 0.6, absf(stroke))) + 0.48 * _bell((stroke + 0.67) / 0.15)
		tints[-1] = tints[-1].lerp(Color(0.94, 0.81, 0.59, 0), paint * rng.randf_range(0.64, 0.95))
		return
	var dust := rng.randf_range(0.72, 1.0)
	var socket := _bell((absf(x) - eye) / 3.17) * _bell((y - 11.88 - cant * absf(x)) / 2.63)
	var soot := Color(0.061, 0.047, 0.043, 0)
	var rust := Color(0.26, 0.046, 0.031, 0)
	var color := tints[-1].lerp(soot, minf(1.0, 1.32 * socket * dust))
	var side := -x if elder else x
	var path := side - 4.54 + 0.37 * (y - 9.0) - 0.11 * sin(3.57 * y)
	if kin == 4:
		var rake := x + 3.26 + 0.47 * (y - 11.8) + 0.12 * sin(y * 2.7)
		var ochre := _bell(rake / 0.65) + _bell((rake + 1.64) / 0.45) + _bell((rake - 1.38) / 0.42)
		color = color.lerp(rust, ochre * _bell((y - 11.12 + rake * 0.47) / 4.45) * dust)
	else:
		var jawline := y - 4.18 - 0.13 * x * x + 0.14 * sin(5.0 * x)
		color = color.lerp(soot, (1.0 - smoothstep(-0.15, 1.55, jawline)) * dust * 0.85)
		var streak := _bell((side + 3.19 + 0.45 * (y - 4.68) + 0.21 * sin(y * 4.15)) / 1.06)
		color = color.lerp(rust.darkened(0.39), streak * _bell((y - 4.68) / 3.31) * dust)
		var ash := _bell((jawline + 0.55) / 0.68) * smoothstep(2.5, 3.4, absf(x)) * (1.0 - smoothstep(5.2, 6.46, absf(x)))
		color = color.lerp(Color(0.68, 0.61, 0.49, 0), ash * dust * (0.54 + 0.29 * sin(8.7 * x + y)))
		path = side - 3.03 - 0.54 * (y - 6.2) + 0.085 * sin(5.42 * y)
	var length := _bell((y - 8.26) / 3.75)
	var scar := _bell(path / 0.23) * length
	var edge := _bell((path - 0.29) / 0.16) * length
	points[-1].z += 0.174 * scar - 0.114 * edge
	tints[-1] = color.lerp(rust.darkened(0.55), 0.88 * scar).lightened(0.32 * edge)

func _sample(base: int, width: int, x: float, y: float) -> Vector3:
	var u := floori(x)
	var v := floori(y)
	var a := base + v * width + u
	var lower := points[a].lerp(points[a + 1], x - u)
	if y == v:
		return lower
	return lower.lerp(points[a + width].lerp(points[a + width + 1], x - u), y - v)

func _surface(col: float, y: float) -> Vector3:
	var row := LEVELS.bsearch(y)
	if LEVELS[row] == y:
		return _sample(start, RING, SIDE + col, row)
	var t := inverse_lerp(LEVELS[row - 1], LEVELS[row], y)
	return _sample(start, RING, SIDE + col, row - 1 + t)

func _eye(s: int) -> void:
	var base := points.size()
	var iris: Color = IRIS[kin + 1]
	var first := INNER if s > 0 else -OUTER
	var row := LEVELS.bsearch(LOWER_LID)
	var cx := origin.x + s * (eye - 0.034)
	var cy := origin.y + 11.84 + s * 0.051
	var steps := (OUTER - INNER) * 3
	for j in 13:
		var t := j / 12.0
		for i in steps + 1:
			var col := SIDE + first + i / 3.0
			var p := _sample(start, RING, col, row + t)
			var dx := p.x - cx
			var dy := p.y - cy
			var r := sqrt(dx * dx + dy * dy)
			var limbus := 1.0 - smoothstep(0.54, 0.63, r)
			var pupil := 1.0 - smoothstep(0.273, 0.341, r)
			var radius := _bell(dx / 1.22)
			p.z -= 0.023 + t * (1.0 - t) * radius * (0.34 + 0.15 * limbus)
			var sclera := Color("a1907e").lerp(Color("764431"), smoothstep(0.69, 1.54, absf(dx)))
			var pigment := iris.darkened(rng.randf_range(-0.14, 0.12) + 0.56 * smoothstep(0.43, 0.575, r))
			var color := sclera.lerp(pigment, limbus).lerp(Color("140e0b"), pupil)
			color = color.darkened(0.35 * smoothstep(0.54, 1.0, t) + 0.16 * (1.0 - smoothstep(0.0, 0.23, t)))
			var glint := _bell((dx + 0.173) / 0.084) * _bell((dy - 0.136) / 0.087)
			_vertex(p, color.lerp(Color("fff0cc"), glint), Vector2(dx, dy))
	_grid(base, steps + 1, 13)
	for i in 36:
		var u := (i + rng.randf()) / 36.0
		var root := _surface(s * lerpf(INNER + 1.1, OUTER, u), UPPER_LID)
		var length := rng.randf_range(0.16, 0.34) * (0.67 + 0.51 * u)
		_lock(root, Vector3(s * 0.5 * u, 0.13, -0.92) * length, Vector3.FORWARD, 0.022, hair.darkened(0.43))

func _brow(s: int) -> void:
	var base := points.size()
	var thickness := 0.18 + brow * 0.1
	var tint := hair.lerp(Color(0.47, 0.39, 0.31, 0.86), 0.43 if kin == 0 else 0.0)
	for j in 3:
		for i in 25:
			var t := i / 24.0
			var col := s * (4 + 22 * t)
			var x := _surface(col, 13.46).x - origin.x
			var h := thickness * (1.0 - 0.89 * smoothstep(0.56, 1.0, t)) * (0.39 + 0.61 * smoothstep(0.0, 0.14, t))
			var p := _surface(col, _arch(x) + (j - 1) * h)
			p.z -= 0.047 + (0.085 if j == 1 else 0.0)
			var shade := tint.lerp(Color(skin, 0.86), 0.43 if j != 1 else 0.07)
			_vertex(p, shade.darkened(rng.randf_range(-0.21, 0.16)), Vector2(j * h, absf(x)))
	_grid(base, 25, 3, false, s < 0)
	for i in 55:
		var col := rng.randf_range(0.05, 22.43)
		var root := _sample(base, 25, col, rng.randf_range(0.04, 1.9))
		var tip := _sample(base, 25, col + 1.36, rng.randf_range(1.06, 1.98))
		tip.y += 0.24 - col * 0.013
		_lock(root, tip - root, Vector3.FORWARD, 0.041, tint.darkened(rng.randf_range(-0.34, 0.19)))

func _ear(s: int) -> void:
	var base := points.size()
	var center := origin + Vector3(s * 7.37, 10.87, -0.27)
	var out := Vector3(s * 0.78, 0.0, -0.625)
	var axis := Vector3(s * 0.625, 0.0, 0.78)
	var rings := [Vector3(0.02, 0.08, 0.6), Vector3(0.29, 0.22, 0.36), Vector3(0.49, 0.68, 0.11),
		Vector3(0.64, 0.51, 0.17), Vector3(0.76, 0.46, 0.25), Vector3(0.89, 0.85, 0.04),
		Vector3(1.0, 0.57, 0.09), Vector3(0.9, 0.2, 0.21), Vector3(0.45, -0.43, 0.31)]
	for ring: Vector3 in rings:
		for i in 22:
			var theta := TAU * i / 22.0
			var v := cos(theta) * ring.x
			var u := sin(theta) * ring.x * (1.0 + v * 0.26)
			var p := center + axis * (u * 1.52 + v * 0.59) + Vector3.UP * v * (2.92 + age * 0.21)
			p += out * (ring.y + 0.28 * _bell((u + 0.48) / 0.25) * _bell((v + 0.12) / 0.19))
			_vertex(p, skin.darkened(ring.z).lerp(Color(0.66, 0.24, 0.16, 0), 0.14), Vector2(u * 1.52, v * 3.0))
	_grid(base, 22, rings.size(), true, s < 0)
	for i in range(1, 21):
		if s > 0:
			_triangle(base, base + i + 1, base + i)
		else:
			_triangle(base, base + i, base + i + 1)

func _lock(root: Vector3, direction: Vector3, out: Vector3, width: float, tint: Color) -> void:
	var base := points.size()
	var across := out.cross(direction).normalized()
	var half := direction.length() * 0.5
	var mid := root + direction * 0.52 + out * (half * 0.14)
	var n := direction.cross(across).normalized()
	var l := (n - across * 0.43).normalized()
	var r := (n + across * 0.43).normalized()
	_vertex(root - across * width, tint.darkened(0.15), Vector2(-width, 0), l)
	_vertex(root + across * width, tint.darkened(0.15), Vector2(width, 0), r)
	_vertex(mid - across * width * 0.71, tint, Vector2(-width * 0.71, half), l)
	_vertex(mid + across * width * 0.71, tint, Vector2(width * 0.71, half), r)
	_vertex(root + direction, tint, Vector2(0, 2.0 * half), n)
	_triangle(base, base + 1, base + 2)
	_triangle(base + 1, base + 3, base + 2)
	_triangle(base + 2, base + 3, base + 4)

func _ivory(x: float, y: float, tint: Color) -> Color:
	var a := absf(x - origin.x + 0.065 * sin(y * 3.2))
	var d := minf(a, absf(a - 1.33))
	var paint := (1.0 - smoothstep(0.21, 0.43, d)) * smoothstep(-1.09, 0.95, y - origin.y)
	return tint.lerp(Color(0.76, 0.69, 0.55, 0.86), paint * rng.randf_range(0.45, 0.88))

func _beard() -> void:
	var base := points.size()
	for j in 11:
		var t := j / 10.0
		for col in range(-30, 31):
			var u := col / 30.0
			var top := 3.45 + 4.69 * u * u + 0.53 * _bell(u / 0.21)
			var p := _surface(col, lerpf(0.67 + 2.97 * u * u, top, t))
			var depth := (1.0 - smoothstep(0.61, 1.05, t)) * (1.21 + 0.15 * sin(col * 1.61))
			p.y -= (1.0 - t) * (3.32 - 0.85 * u * u) + rng.randf_range(-0.13, 0.13)
			p.x += u * depth * 1.12
			p.z -= depth * (1.47 - u * u) + 0.13 - 1.28 * _bell(t / 0.115)
			var tint := _ivory(p.x, p.y, hair.darkened(rng.randf_range(-0.33, 0.24)))
			_vertex(p, tint, Vector2(u * 9.0, t * 7.0))
	_grid(base, 61, 11)
	for i in 294:
		var x := rng.randf_range(0.02, 59.97)
		var y := rng.randf_range(0.47, 9.99)
		var u := (x - 30.0) / 30.0
		var p := _sample(base, 61, x, y)
		var out := Vector3(u, 0, -1).normalized()
		var end := _sample(base, 61, x, maxf(0.0, y - 2.5))
		end += Vector3(rng.randf_range(-0.22, 0.22) - u * 0.16, rng.randf_range(-0.88, -0.16), -0.14)
		var tint := _ivory(p.x, p.y, hair.darkened(rng.randf_range(-0.48, 0.19)))
		_lock(p + out * 0.031, end - p, out, rng.randf_range(0.047, 0.139), tint)
	for s in [-1, 1]:
		for i in 62:
			var col: float = s * rng.randf_range(0.0, 15.0)
			var p := _surface(col, rng.randf_range(5.88, 6.89) - 0.005 * col * col)
			var travel := Vector3(s * absf(col) * 0.041, origin.y + 4.61 - 0.004 * col * col - p.y, -0.44)
			var tint := _ivory(p.x, p.y, hair.darkened(rng.randf_range(-0.38, 0.21)))
			_lock(p, travel, Vector3.FORWARD, rng.randf_range(0.086, 0.19), tint)

func _stubble() -> void:
	for i in 328:
		var col := rng.randf_range(-29.7, 29.7)
		var u := col / 30.0
		var y := rng.randf_range(0.51 + 1.3 * u * u, 2.85 + 4.88 * u * u)
		if i < 63:
			col *= 0.51
			y = rng.randf_range(5.41, 6.51) - 0.0039 * col * col
		var p := _surface(col, y)
		var out := Vector3(u, 0.0, -1.0).normalized()
		var length := rng.randf_range(0.36, 1.39) if kin == 5 and i >= 63 else rng.randf_range(0.09, 0.26)
		var dir := Vector3(rng.randf_range(-0.24, 0.24) - u * 0.27, -1.0, -0.31)
		_lock(p + out * 0.025, dir * length, out, rng.randf_range(0.021, 0.062), hair.darkened(rng.randf_range(-0.18, 0.29)))
