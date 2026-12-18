extends Node3D

const GROUND = preload("res://game/land_ground.gdshader")
const WATER = preload("res://game/land_water.gdshader")
const WOOD = preload("res://game/land_wood.gdshader")
const LEAF = preload("res://game/land_leaf.gdshader")
const UP := Vector3.UP

var trees: Array[Dictionary] = []
var _trunk_sizes := {}
var _m
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _grain: ImageTexture
var _contact := PackedByteArray()
var _clearings: Array[Vector2] = []
var _batches := {}

func setup(m) -> void:
	_m = m
	_rng.seed = m.world_seed ^ 0x4f616b
	_noise.seed = _rng.randi()
	_noise.frequency = 0.045
	_noise.fractal_octaves = 3
	_clearings.assign(m.camps)
	_clearings.append_array([m.start, m.fire, m.wound, m.branch])
	var pixels := PackedByteArray()
	pixels.resize(128 * 128 * 3)
	for i in pixels.size():
		pixels[i] = _rng.randi() & 255
	var grain := Image.create_from_data(128, 128, false, Image.FORMAT_RGB8, pixels)
	grain.generate_mipmaps()
	_grain = ImageTexture.create_from_image(grain)
	_contact.resize(1024 * 1024)
	var ground := _surface(false)
	_surface(true)
	_woodland()
	_stones()
	_meadow()
	_flush(52.0)
	var contact := Image.create_from_data(1024, 1024, false, Image.FORMAT_R8, _contact)
	_contact.clear()
	contact.generate_mipmaps()
	ground.set_shader_parameter("contact", ImageTexture.create_from_image(contact))
	ground.set_shader_parameter("litter", _litter())

func _material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if shader != LEAF:
		mat.set_shader_parameter("grain", _grain)
	return mat

func _cover(p: Vector2) -> float:
	return smoothstep(-0.27, 0.35, _noise.get_noise_2dv(p) + 0.34 * smoothstep(44, 66, p.length()))

func _trail_distance(p: Vector2) -> float:
	var d := 9.0
	if p.length_squared() < 61 * 61:
		for i in range(_m.trail.size() - 1):
			var nearest := Geometry2D.get_closest_point_to_segment(p, _m.trail[i], _m.trail[i + 1])
			d = minf(d, p.distance_squared_to(nearest))
	return sqrt(d)

func _reserved(p: Vector2, radius: float) -> bool:
	if _m.on_trail(p, 2.4 + radius):
		return true
	for c in _clearings:
		if p.distance_squared_to(c) < (4.4 + radius) * (4.4 + radius):
			return true
	return false

func _axis(water: bool) -> PackedFloat32Array:
	var values := PackedFloat32Array([0.0])
	var v := 0.0
	while v < (106.0 if water else 182.0):
		v += 0.55 if v < 68.0 else (1.25 if v < 88.0 else 3.2)
		values.append(v)
	var full := PackedFloat32Array()
	for i in range(values.size() - 1, 0, -1):
		full.append(-values[i])
	full.append_array(values)
	return full

func _surface(water: bool) -> ShaderMaterial:
	var xs := _axis(water)
	var rows := PackedFloat32Array([0.0, 0.24, 0.48, 0.68, 0.82, 0.92, 0.975, 0.99997])
	if not water:
		rows.append(1.001)
		rows.append(1.21)
		for x in xs:
			if x > 0.0:
				rows.append(1.0 + x)
	var half := rows.size() - 1
	var stride := half * 2 + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(xs.size() * stride)
	normals.resize(verts.size())
	uv.resize(verts.size())
	colors.resize(verts.size())
	for i in xs.size():
		var x := xs[i]
		var width: float = _m.width(x)
		var river: float = _m.river(x)
		for j in stride:
			var k := stride * i + j
			var d := rows[absi(j - half)]
			var offset := signi(j - half) * (d * width if d < 1.0 else width + d - 1.0)
			var q := Vector2(x, river + offset)
			var p: Vector2 = _m.project(q)
			var h: float = _m.height_at(p)
			if water:
				var level: float = _m.WATER
				verts[k] = Vector3(p.x, level, p.y)
				uv[k] = Vector2(x, offset)
				colors[k] = Color(clampf(level - h, 0.0, 1.0), 0.0, 0.0)
			else:
				var rim := smoothstep(82.0, 151.0, q.length())
				if rim > 0.0:
					h += rim * (34.0 + 26.0 * _noise.get_noise_2dv(q * 0.42) + 7.0 * _noise.get_noise_2dv(q * 1.27))
				verts[k] = Vector3(p.x, h, p.y)
				uv[k] = Vector2(absf(offset) - width, _trail_distance(p))
				colors[k] = Color(_cover(p), 0.0, 0.0)
			if i and j:
				indices.append(k - stride - 1)
				indices.append(k - 1)
				indices.append(k)
				indices.append(k - stride - 1)
				indices.append(k)
				indices.append(k - stride)
	for i in xs.size():
		for j in stride:
			var k := stride * i + j
			var dx := verts[k + stride if i + 1 < xs.size() else k] - verts[k - stride if i > 0 else k]
			var dz := verts[k + 1 if j + 1 < stride else k] - verts[k - 1 if j > 0 else k]
			normals[k] = dz.cross(dx).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := _material(WATER if water else GROUND)
	node.material_override = material
	if water:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return material

func _shade(p: Vector2, radius: float) -> void:
	var center := p * 5.0 + Vector2(511.5, 511.5)
	var r := radius * 5.0
	var inv := 1.0 / (r * r)
	for y in range(maxi(0, ceili(center.y - r)), mini(1024, floori(center.y + r) + 1)):
		var dy := y - center.y
		for x in range(maxi(0, ceili(center.x - r)), mini(1024, floori(center.x + r) + 1)):
			var dx := x - center.x
			var weight := maxf(0.0, 1.0 - (dx * dx + dy * dy) * inv)
			var k := y * 1024 + x
			_contact[k] = maxi(_contact[k], int(weight * weight * 255.0))

func _place(mesh: Mesh, point: Vector3, size: Vector3, tile := 42.0, shade_radius := 1.0) -> void:
	var key := Vector2i((Vector2(point.x, point.z) / tile).floor())
	if not _batches.has(mesh):
		_batches[mesh] = {}
	var cells: Dictionary = _batches[mesh]
	if not cells.has(key):
		cells[key] = []
	var basis := Basis(UP, _rng.randf() * TAU).scaled_local(size)
	cells[key].append(Transform3D(basis, point))
	_shade(Vector2(point.x, point.z), size.x * shade_radius)

func detach_tree(index: int) -> Node3D:
	var tree := trees[index]
	if tree.detached:
		return null
	var batch: MultiMesh = tree.batch
	var fallen := MeshInstance3D.new()
	fallen.mesh = batch.mesh
	fallen.transform = tree.pose
	batch.set_instance_transform(tree.slot, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), tree.position))
	tree.detached = true
	return fallen

func _register_tree(batch: MultiMesh, slot: int, transform: Transform3D, size: Vector2) -> void:
	var p := transform.origin
	var radius := size.x * transform.basis.x.length()
	_m.block(Vector2(p.x, p.z), radius)
	trees.append({
		"position": p,
		"pose": transform,
		"radius": radius,
		"height": size.y * transform.basis.y.length(),
		"batch": batch,
		"slot": slot,
		"detached": false,
	})

func _flush(distance := 0.0) -> void:
	for mesh in _batches:
		for transforms in _batches[mesh].values():
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = mesh
			batch.instance_count = transforms.size()
			for i in transforms.size():
				batch.set_instance_transform(i, transforms[i])
				if _trunk_sizes.has(mesh):
					_register_tree(batch, i, transforms[i], _trunk_sizes[mesh])
			var node := MultiMeshInstance3D.new()
			node.multimesh = batch
			if distance > 0.0:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.visibility_range_end = distance
			add_child(node)
	_batches.clear()

func _start(material: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	return st

func _stroke(img: Image, a: Vector2, b: Vector2, width: int, shade: Color) -> void:
	var length := ceili(a.distance_to(b))
	var limit := img.get_width() - width
	for i in length:
		var p := Vector2i(a.lerp(b, float(i) / length))
		if p.x >= width and p.x < limit and p.y >= width and p.y < limit:
			if width == 0:
				img.set_pixelv(p, shade)
			else:
				img.fill_rect(Rect2i(p - Vector2i.ONE * width, Vector2i.ONE * (width * 2 + 1)), shade)

func _leaf(img: Image, base: Vector2, axis: Vector2, radius: float, shade: float) -> void:
	var along := axis / axis.length_squared()
	var across := axis.orthogonal().normalized()
	var tip := base + axis
	var lo := Vector2i((base.min(tip) - Vector2.ONE * radius).max(Vector2.ZERO))
	var hi := Vector2i((base.max(tip) + Vector2.ONE * radius).min(Vector2(img.get_size())))
	for y in range(lo.y, hi.y):
		for x in range(lo.x, hi.x):
			var p := Vector2(x, y) - base
			var t := p.dot(along)
			var s := p.dot(across)
			var width := radius * minf(1.0, minf(t * 3.8, (1.0 - t) * 1.55))
			if absf(s) < width:
				var light := 1.18 if absf(s) < 0.48 else (0.78 if s < 0.0 else 1.0)
				img.set_pixel(x, y, Color(shade * light, 0.0, 0.0))

func _litter() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = _m.world_seed ^ 0x64756666
	var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	for i in 1240:
		var a := Vector2(rng.randf() * 512, rng.randf() * 512)
		var dir := Vector2.RIGHT.rotated(rng.randf() * TAU)
		var shade := rng.randf_range(0.31, 0.94)
		if i < 290:
			var r := rng.randf_range(1.5, 4.4)
			_leaf(img, a, dir * r * 3.2, r, shade)
		else:
			var b := a + dir * rng.randf_range(6.0, 19.0)
			_stroke(img, a, b, 0, Color(shade, 1.0, 0.0))
			if i % 13 == 0:
				_stroke(img, b, b + dir.rotated(0.35) * 12.0, 0, Color(shade, 1.0, 0.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _spray(birch: bool) -> ShaderMaterial:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.6, 0.0, 0.0, 0.0))
	var stem := Color(0.3, 1.0, 0.0)
	_stroke(img, Vector2(128, 254), Vector2(128, 90), 1, stem)
	_stroke(img, Vector2(128, 90), Vector2(128, 13), 0, stem)
	for i in 32:
		var t := i / 32.0
		var a := Vector2(128.0, 231.0 - 203.0 * t)
		var side := 1.0 if i % 2 else -1.0
		var spread := (1.0 - 0.77 * t * t) * _rng.randf_range(59, 106)
		var b := a + Vector2(side * spread, -minf(a.y - 17.0, _rng.randf_range(30, 78)))
		_stroke(img, a, b, 0, stem)
		var forward := (b - a).normalized()
		for j in 17:
			var bud := a.lerp(b, 0.18 + j * 0.051)
			var direction := forward.rotated(_rng.randf_range(-1.28, 1.28))
			var shade := _rng.randf_range(0.33, 0.98)
			if birch:
				var tip := bud + direction * _rng.randf_range(12, 27)
				var radius := _rng.randi_range(2, 4)
				var base := tip - direction * radius * 3.5
				_stroke(img, bud, base, 0, stem)
				_leaf(img, base, tip - base, radius, shade)
			else:
				var tip := bud + direction * _rng.randf_range(8, 21)
				_stroke(img, bud, tip, 0, Color(shade, 0.0, 0.0))
				_stroke(img, bud, tip + direction.orthogonal() * 3.0, 0, Color(shade * 0.8, 0.0, 0.0))
	img.generate_mipmaps()
	var material := _material(LEAF)
	material.set_shader_parameter("spray", ImageTexture.create_from_image(img))
	return material

func _stick(st: SurfaceTool, a: Vector3, b: Vector3, radius: float, end: float, sides := 5) -> void:
	var axis := UP if sides == 10 else (b - a).normalized()
	st.set_color(Color(smoothstep(0.018, 0.085, radius), 0.0, 0.0))
	var u := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else UP).normalized()
	var prev := u
	for i in range(1, sides + 1):
		var next := u.rotated(axis, TAU * i / sides)
		st.set_normal(prev)
		st.add_vertex(a + prev * radius)
		st.add_vertex(b + prev * end)
		st.set_normal(next)
		st.add_vertex(b + next * end)
		st.add_vertex(b + next * end)
		st.add_vertex(a + next * radius)
		st.set_normal(prev)
		st.add_vertex(a + prev * radius)
		prev = next

func _frond(st: SurfaceTool, base: Vector3, tip: Vector3, width: Vector3, tint: Color) -> void:
	var n := UP + (tip - base).normalized() * 0.65
	var edge := width.normalized() * 0.42
	var root := tint.darkened(0.39)
	st.set_normal((n - edge).normalized())
	st.set_color(root)
	st.set_uv(Vector2(0, 1))
	st.add_vertex(base - width)
	st.set_color(tint)
	st.set_uv(Vector2(0, 0))
	st.add_vertex(tip - width * 0.8)
	st.set_normal((n + edge).normalized())
	st.set_uv(Vector2(1, 0))
	st.add_vertex(tip + width * 0.8)
	st.add_vertex(tip + width * 0.8)
	st.set_color(root)
	st.set_uv(Vector2(1, 1))
	st.add_vertex(base + width)
	st.set_normal((n - edge).normalized())
	st.set_uv(Vector2(0, 1))
	st.add_vertex(base - width)

func _tree(wood: Material, leaves: Material, height: float, radius: float, birch: bool) -> Mesh:
	var trunk := _start(wood)
	var crown := _start(leaves)
	var lean := Vector3.RIGHT * height * _rng.randf_range(0.027, 0.102)
	var tint := Color("525d32") if birch else Color("304232")
	var foot := -UP * 0.56
	var r := radius * 1.31
	for i in 8:
		var t := (i + 1) / 8.0
		var bend := lean * t * t + Vector3.FORWARD * sin(7.5 * t) * radius * 0.69
		var top := UP * height * t + bend
		var narrow := radius * (1.0 - t) + 0.011
		_stick(trunk, foot, top, r, narrow, 10)
		for j in 4:
			var f := _rng.randf_range(0.05, 0.96)
			var level := (i + f) / 8.0
			var dir := Vector3.RIGHT.rotated(UP, (i * 4 + j) * 2.4 + _rng.randf_range(-0.42, 0.42))
			if i == 0:
				_stick(trunk, UP * radius * 1.54, dir * radius * 5.0 - UP * 0.27, radius * 0.67, 0.035)
				continue
			var a := foot.lerp(top, f)
			if level < (0.32 if birch else 0.39):
				if not birch and _rng.randf() < 0.68:
					_stick(trunk, a, a + dir * _rng.randf_range(0.24, 1.1) - UP * 0.22, 0.042, 0.013)
				continue
			var span := height * _rng.randf_range(0.16, 0.235) * (1.0 - smoothstep(0.62, 1.11, level) * 0.77)
			var rise := span * (_rng.randf_range(0.38, 1.22) if birch else _rng.randf_range(-0.19, 0.27))
			var elbow := a + dir * span * 0.44 + UP * (rise * 0.7 - 0.13)
			var b := a + dir * span + UP * rise
			_stick(trunk, a, elbow, span * 0.025, span * 0.016)
			_stick(trunk, elbow, b, span * 0.016, 0.009, 4)
			var side := dir.cross(UP)
			var color := tint.lerp(Color("ad9145") if birch else Color("727544"), _rng.randf_range(0.0, 0.74))
			var length := span * 0.51 + 0.32
			_frond(crown, a.lerp(elbow, 0.56), b, side * length * 0.45, color)
			for k in 6:
				var origin := a.lerp(elbow, 0.53 + k * 0.38) if k < 2 else elbow.lerp(b, 0.16 + (k - 2) * 0.26)
				var spread := side * (0.65 if k % 2 else -0.65) + dir * 0.57
				var sprig := spread - UP * _rng.randf_range(0.06, 0.74 if birch else 0.53)
				var wide := spread.cross(UP).normalized().rotated(sprig.normalized(), _rng.randf_range(-1.1, 1.1))
				_frond(crown, origin, origin + sprig * length, wide * length * (0.39 - 0.017 * k), color)
		foot = top
		r = narrow
	trunk.index()
	crown.index()
	var mesh := crown.commit(trunk.commit())
	_trunk_sizes[mesh] = Vector2(radius * 1.17, height)
	return mesh

func _shrub(leaves: Material) -> Mesh:
	var st := _start(leaves)
	for i in 21:
		var dir := Vector3.RIGHT.rotated(UP, i * 2.4)
		var tip := dir * _rng.randf_range(0.32, 0.87) + UP * _rng.randf_range(0.38, 1.29)
		var tint := Color("425130").lerp(Color("988344"), _rng.randf())
		var width := dir.cross(UP).rotated(tip.normalized(), sin(i * 5.1) * 0.94)
		_frond(st, dir * 0.12 - UP * 0.1, tip, width * (0.21 + tip.y * 0.11), tint)
	st.index()
	return st.commit()

func _woodland() -> void:
	var pine := _material(WOOD)
	var birch := _material(WOOD)
	birch.set_shader_parameter("birch", true)
	var needles := _spray(false)
	var leaves := _spray(true)
	var pines := [_tree(pine, needles, 15.7, 0.23, false), _tree(pine, needles, 12.2, 0.18, false)]
	var silver := _tree(birch, leaves, 11.6, 0.15, true)
	var bush := _shrub(leaves)
	for i in range(-32, 32):
		for j in range(-32, 32):
			var q := (Vector2(i, j) + Vector2(_rng.randf_range(0.12, 0.88), _rng.randf_range(0.12, 0.88))) * 2.7
			if q.length_squared() > 82 * 82:
				continue
			var p: Vector2 = _m.project(q)
			var cover := _cover(p)
			var bank: float = absf(q.y - _m.river(q.x)) - _m.width(q.x)
			if bank < 1.05 or _rng.randf() > 0.08 + 0.79 * cover or _reserved(p, 0.4):
				continue
			var pale := _noise.get_noise_2dv(p * 0.63 + Vector2(114, 39)) + _rng.randf() * 0.28 > (0.09 if bank < 7 else 0.35)
			var kind := _rng.randi_range(0, 1)
			var size := _rng.randf_range(0.65, 1.26)
			_place(silver if pale else pines[kind], _m.at(p), Vector3(size, size * _rng.randf_range(0.86, 1.17), size))
			if _rng.randf() < 0.51:
				for k in _rng.randi_range(1, 4):
					var s := p + Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf_range(1.0, 3.5)
					if not _reserved(s, 0.34) and _m.height_at(s) > 0.04:
						_place(bush, _m.at(s), Vector3.ONE * _rng.randf_range(0.4, 1.12))

func _rock(material: Material) -> Mesh:
	var st := _start(material)
	var ring := PackedVector3Array()
	for i in 10:
		ring.append(Vector3.DOWN)
	for level in 4:
		var next := PackedVector3Array()
		for i in 10:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 10)
			var r: float = [0.83, 1.0, 0.73, 0.0][level]
			var y: float = [-0.48, 0.21, 0.71, 0.93][level]
			var p := d * r * _rng.randf_range(0.79, 1.09) + UP * (y + r * _rng.randf_range(-0.17, 0.17))
			next.append(p + Vector3.RIGHT * y * 0.21)
		for i in 10:
			var j := (i + 1) % 10
			for p in [ring[i], next[i], next[j], next[j], ring[j], ring[i]]:
				st.add_vertex(p)
		ring = next
	st.set_smooth_group(0)
	st.generate_normals()
	st.index()
	return st.commit()

func _stones() -> void:
	var stone := _material(GROUND)
	stone.set_shader_parameter("stone", true)
	var rock := _rock(stone)
	for i in 370:
		var q := Vector2(_rng.randf_range(-72, 72), _rng.randf_range(-72, 72))
		if q.length() > 73.0:
			continue
		var bank: float = absf(q.y - _m.river(q.x)) - _m.width(q.x)
		if bank < 1.3:
			continue
		var center: Vector2 = _m.project(q)
		var scale := _rng.randf_range(0.42, 1.42) * (1.4 if _m.shape == 1 or q.length() > 54.0 else 1.0)
		for k in _rng.randi_range(2, 6):
			var r := scale if k == 0 else scale * _rng.randf_range(0.13, 0.68)
			var p := center + Vector2.RIGHT.rotated(TAU * _rng.randf()) * (0.0 if k == 0 else scale * _rng.randf_range(0.7, 1.72))
			if _reserved(p, r) or _m.height_at(p) < 0.025:
				continue
			var height := r * _rng.randf_range(0.5, 1.24)
			_place(rock, _m.at(p, -height * 0.15), Vector3(r, height, r * 0.8))
			if height > 0.36:
				_m.block(p, r * 0.88)
	_flush()
	for i in 4300:
		var x := _rng.randf_range(-68, 68)
		var y := _rng.randf_range(-61, 61)
		if i < 2450:
			y = _m.river(x) + signf(y) * (_m.width(x) + _rng.randf_range(-0.53, 1.81))
		var p: Vector2 = _m.project(Vector2(x, y))
		var r := _rng.randf_range(0.04, 0.25 if i < 2450 else 0.14)
		_place(rock, _m.at(p), Vector3(r, r * 0.54, r * 0.76), 15.0)
	var width: float = _m.width(_m.ford_x)
	for i in range(-ceili(width / 0.69), ceili(width / 0.69) + 1):
		var q := Vector2(_m.ford_x + _rng.randf_range(-0.33, 0.33), _m.river(_m.ford_x) + i * 0.69)
		var p: Vector2 = _m.project(q)
		var h: float = _m.WATER - _m.height_at(p)
		if h > 0.01:
			_place(rock, _m.at(p), Vector3(_rng.randf_range(0.33, 0.57), h + 0.12, 0.39))

func _tuft(material: Material, tint: Color) -> Mesh:
	var st := _start(material)
	for i in 11:
		var dir := Vector3.RIGHT.rotated(UP, i * 2.4)
		var foot := dir * _rng.randf_range(0.02, 0.18) - UP * 0.044
		var height := _rng.randf_range(0.21, 0.55)
		var bend := _rng.randf_range(0.29, 1.04)
		var width := _rng.randf_range(0.006, 0.015)
		var side := dir.cross(UP)
		var color := tint.lerp(Color("ad925a"), 0.35 * bend)
		var segments := 1 + i % 3
		var left := foot - side * width
		var right := foot + side * width
		var root := color.darkened(0.68)
		st.set_normal((UP + dir * 0.78).normalized())
		for j in segments:
			var t := (j + 1.0) / segments
			var p := foot + height * t * (UP * (1.45 - t * bend * 0.71) + dir * bend * t)
			var edge := side.rotated(UP, sin(i * 3.7) * t) * width * (1.0 - t * t)
			var hue := color.lightened(0.095 * t)
			var v := 1.0 - float(j) / segments
			st.set_color(root)
			st.set_uv(Vector2(0, v))
			st.add_vertex(left)
			st.set_uv(Vector2(1, v))
			st.add_vertex(right)
			st.set_color(hue)
			st.set_uv(Vector2(1, 1.0 - t))
			st.add_vertex(p + edge)
			if j + 1 < segments:
				st.add_vertex(p + edge)
				st.set_uv(Vector2(0, 1.0 - t))
				st.add_vertex(p - edge)
				st.set_color(root)
				st.set_uv(Vector2(0, v))
				st.add_vertex(left)
			left = p - edge
			right = p + edge
			root = hue
	st.index()
	return st.commit()

func _meadow() -> void:
	var grass := _material(LEAF)
	grass.set_shader_parameter("blades", true)
	grass.set_shader_parameter("breeze", 0.031)
	var green := _tuft(grass, Color("58642f"))
	var straw := _tuft(grass, Color("8a733e"))
	for i in 57000:
		var q := Vector2(_rng.randf_range(-66, 66), _rng.randf_range(-66, 66))
		if q.length_squared() > 66 * 66:
			continue
		var p: Vector2 = _m.project(q)
		var cover := _cover(p)
		var density := _noise.get_noise_2dv(p * 3.4)
		if _rng.randf() < cover * 0.68 - density:
			continue
		var bank: float = absf(q.y - _m.river(q.x)) - _m.width(q.x)
		if bank < 0.15 or _m.on_trail(p, _rng.randf_range(0.51, 1.04)):
			continue
		if p.distance_squared_to(_m.branch) < 0.81 or p.distance_squared_to(_m.wound) < 1.69:
			continue
		var size := _rng.randf_range(0.48, 1.12) * (1.0 + density * 0.67)
		var height := size * (1.52 if bank < 1.25 else 1.0 - 0.48 * cover)
		var dry := _noise.get_noise_2dv(p * 1.56) + _rng.randf() * 0.45 > 0.37 + cover * 0.22
		_place(straw if dry else green, _m.at(p), Vector3(size, height, size), 15.0, 0.39)
