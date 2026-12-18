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
var _arena: Vector2
var _batches := {}

func setup(m) -> void:
	_m = m
	_rng.seed = m.world_seed ^ 0x4f616b
	_noise.seed = _rng.randi()
	_noise.frequency = 0.045
	_noise.fractal_octaves = 3
	if m.aramis:
		_arena = m.start + m.start.direction_to(m.fire) * 4.5
	else:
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
	var rock := _stones()
	_woodland()
	_flush()
	_pebbles(rock)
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
		mat.set_shader_parameter("aramis", _m.aramis)
	return mat

func _cover(p: Vector2, bank: float) -> float:
	var grove := _noise.get_noise_2dv(p)
	var shelter := 1.0 - smoothstep(1.0, 15.0, bank)
	if _m.aramis:
		return smoothstep(-0.32, 0.39, grove + 0.24 * shelter)
	return smoothstep(-0.11, 0.45, grove + 0.43 * shelter - 0.16 * smoothstep(32, 60, p.length()))

func _trail_distance(p: Vector2) -> float:
	var d := 9.0
	if p.length_squared() < 61 * 61:
		for i in range(_m.trail.size() - 1):
			var nearest := Geometry2D.get_closest_point_to_segment(p, _m.trail[i], _m.trail[i + 1])
			d = minf(d, p.distance_squared_to(nearest))
	return sqrt(d)

func _reserved(p: Vector2, radius: float) -> bool:
	if _m.aramis and p.distance_squared_to(_arena) < (5.6 + radius) * (5.6 + radius):
		return true
	if _m.on_trail(p, (1.2 if _m.aramis else 2.4) + radius):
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
				var bank := absf(offset) - width
				var distance := q.length()
				if distance > 72.0:
					var ridge := _noise.get_noise_2dv(q * 0.38)
					var gullies := _noise.get_noise_2dv(q * 1.14)
					if _m.aramis:
						h += smoothstep(86, 148, distance) * (10.0 + 11.0 * ridge + 2.7 * gullies)
					else:
						var ledge := distance + ridge * 24.0 + gullies * 6.0
						var wall := smoothstep(72, 90, distance) * smoothstep(1, 25, bank)
						h += wall * (9.0 + 14.0 * smoothstep(87, 94, ledge) + 19.0 * smoothstep(117, 129, ledge) + ridge * 17.0 + gullies * 5.0)
				verts[k] = Vector3(p.x, h, p.y)
				uv[k] = Vector2(bank, 3.0 if _m.aramis else _trail_distance(p))
				colors[k] = Color(_cover(p, bank), 0.0, 0.0)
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

func _spray() -> ShaderMaterial:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.6, 0.0, 0.0, 0.0))
	var stem := Color(0.3, 1.0, 0.0)
	_stroke(img, Vector2(128, 254), Vector2(128, 90), 1, stem)
	_stroke(img, Vector2(128, 90), Vector2(128, 13), 0, stem)
	for i in 21:
		var t := i / 21.0
		var a := Vector2(128.0, 237.0 - 204.0 * t)
		var side := 1.0 if i % 2 else -1.0
		var spread := (1.0 - 0.88 * t * t) * _rng.randf_range(51, 101)
		var b := a + Vector2(side * spread, -minf(a.y - 19.0, _rng.randf_range(24, 89)))
		_stroke(img, a, b, 0, stem)
		var forward := (b - a).normalized()
		for j in 12:
			var bud := a.lerp(b, 0.15 + j * 0.077)
			var direction := forward.rotated(_rng.randf_range(-1.35, 1.35))
			var radius := _rng.randf_range(3.2, 7.1) if _m.aramis else _rng.randf_range(2.5, 5.4)
			var base := bud + direction * _rng.randf_range(1.0, 7.0)
			_stroke(img, bud, base, 0, stem)
			_leaf(img, base, direction * radius * 3.4, radius, _rng.randf_range(0.32, 0.94))
	img.generate_mipmaps()
	var material := _material(LEAF)
	material.set_shader_parameter("spray", ImageTexture.create_from_image(img))
	return material

func _limb(st: SurfaceTool, path: Array[Vector3], radii: Array[float], sides := 5) -> void:
	var axis := path[0].direction_to(path[1])
	var u := axis.cross(UP if absf(axis.y) < 0.9 else Vector3.FORWARD).normalized()
	var ring := PackedVector3Array()
	ring.resize(sides)
	for k in path.size():
		if k > 0:
			axis = path[k - 1].direction_to(path[mini(k + 1, path.size() - 1)])
			u = u.slide(axis).normalized()
		var old := ring[0]
		var first := u
		for i in sides:
			var j := (i + 1) % sides
			var next := u.rotated(axis, TAU * j / sides)
			if k > 0:
				var a := path[k - 1] + old * radii[k - 1]
				var b := path[k] + first * radii[k]
				var c := path[k] + next * radii[k]
				st.set_normal(old)
				st.add_vertex(a)
				st.set_normal(first)
				st.add_vertex(b)
				st.set_normal(next)
				st.add_vertex(c)
				st.add_vertex(c)
				st.set_normal(ring[j])
				st.add_vertex(path[k - 1] + ring[j] * radii[k - 1])
				st.set_normal(old)
				st.add_vertex(a)
			old = ring[j]
			ring[j] = next
			first = next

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

func _canopy(crown: SurfaceTool, center: Vector3, reach: float, tint: Color) -> void:
	for i in 7:
		var dir := Vector3.RIGHT.rotated(UP, i * 2.4 + _rng.randf_range(-0.4, 0.4))
		var spray := (dir + UP * _rng.randf_range(-0.87, 0.92)) * reach * _rng.randf_range(0.65, 1.06)
		var width := dir.cross(UP).rotated(spray.normalized(), _rng.randf_range(-1.15, 1.15))
		_frond(crown, center, center + spray, width * reach * 0.52, tint * _rng.randf_range(0.79, 1.14))

func _perch(trunk: SurfaceTool, crown: SurfaceTool) -> void:
	var tip := Vector3(0, 2.28, 1.15)
	_limb(trunk, [Vector3(0, 2.28, 0), Vector3(0, 2.28, 0.82), Vector3(0, 2.28, 1.10), tip],
		[0.18, 0.12, 0.092, 0.0], 12)
	var twig := Vector3(1.38, 2.69, 0.88)
	_limb(trunk, [tip - Vector3.BACK * 0.12, Vector3(0.45, 2.25, 1.15), Vector3(0.93, 2.6, 1.06), twig],
		[0.104, 0.079, 0.045, 0.009], 7)
	_canopy(crown, twig, 0.53, Color("556627"))

func _tree(wood: Material, leaves: Material, height: float, radius: float, spread: float, hero := false) -> Mesh:
	var trunk := _start(wood)
	var crown := _start(leaves)
	var shade := Color("30441e") if _m.aramis else Color("313e28")
	var light := Color("8b963e") if _m.aramis else Color("72733d")
	var fork := 3.5 if hero else 2.31
	var bend := Vector3(radius * 1.62, 0, -radius * 1.25)
	var stem: Array[Vector3] = [-UP * 0.62, UP * 0.51, UP * fork, UP * (fork + 0.35),
		UP * lerpf(fork, height, 0.35) + bend, UP * lerpf(fork, height, 0.68) + bend.rotated(UP, 1.24),
		UP * height + bend * 1.57]
	_limb(trunk, stem, [radius * 1.58, radius, radius, radius * 0.91, radius * 0.67, radius * 0.39, 0.018], 12 if hero else 10)
	for i in 6:
		var root := Vector3.RIGHT.rotated(UP, 2.4 * i + _rng.randf_range(-0.29, 0.29))
		if hero and root.z > 0.66:
			continue
		var knee := root * radius * 1.71 + UP * radius * 0.7
		var toe := root.rotated(UP, 0.24) * radius * _rng.randf_range(3.0, 5.2) - UP * 0.31
		_limb(trunk, [UP * radius * 2.25, knee, toe], [radius * 0.68, radius * 0.55, 0.046], 6)
	if hero:
		_perch(trunk, crown)
	_canopy(crown, stem.back(), height * 0.19, light)
	for i in 9:
		var level := i / 9.0
		var knot := 2 + floori(i / 3.0)
		var base := stem[knot].lerp(stem[knot + 1], (i % 3) * 0.34)
		var dir := Vector3.RIGHT.rotated(UP, i * 2.4 + _rng.randf_range(-0.32, 0.32))
		if hero and i == 2:
			dir = Vector3.LEFT.rotated(UP, 0.23)
		var span := height * spread * _rng.randf_range(0.66, 1.18) * (1.0 - 0.53 * level)
		var rise := (height - base.y) * _rng.randf_range(0.31, 0.77)
		var elbow := base + dir.rotated(UP, 0.35) * span * 0.33 + UP * rise * 0.67
		var joint := base + dir * span * 0.75 + UP * rise * 0.73
		var end := base + dir * span + UP * rise
		var r := radius * (0.53 - level * 0.31)
		_limb(trunk, [base, elbow, joint, end], [r, r * 0.74, r * 0.43, 0.016], 6)
		var tint := shade.lerp(light, _rng.randf_range(0.08, 0.72) + level * 0.24)
		var reach := height * _rng.randf_range(0.136, 0.2)
		_canopy(crown, end, reach, tint)
		for j in 2:
			var split := elbow if j == 0 else joint
			var out := dir.rotated(UP, 0.92 if j == 0 else -1.14)
			var tip := split + (out + UP * _rng.randf_range(0.09, 1.18)) * reach * 0.87
			_limb(trunk, [split, split.lerp(tip, 0.49) + dir * 0.25, tip], [r * 0.43, r * 0.21, 0.008], 4)
			if _rng.randf() > 0.15:
				_canopy(crown, tip, reach * 0.87, tint.darkened(j * 0.15))
	trunk.index()
	crown.index()
	var mesh := crown.commit(trunk.commit())
	if not hero:
		_trunk_sizes[mesh] = Vector2(radius, mesh.get_aabb().end.y)
	return mesh

func _palm() -> Mesh:
	var bark := _material(WOOD)
	bark.set_shader_parameter("palm", true)
	var leaves := _material(LEAF)
	leaves.set_shader_parameter("palm", true)
	var trunk := _start(bark)
	var crown := _start(leaves)
	var head := Vector3(0.86, 7.6, 0.19)
	_limb(trunk, [UP * -0.5, UP * 0.56, UP * 2.4, Vector3(0.49, 4.67, 0.18), head - UP * 0.56, head],
		[0.36, 0.198, 0.198, 0.168, 0.211, 0.32], 10)
	for i in 23:
		var dir := Vector3.RIGHT.rotated(UP, i * 2.4)
		var side := dir.cross(UP)
		var angle := -1.01 + i * 0.112 + _rng.randf_range(-0.11, 0.11)
		var axis := dir.rotated(side, angle)
		var length := _rng.randf_range(1.05, 1.51)
		var hub := head + axis * length * 0.81
		_limb(trunk, [head - UP * 0.21, head + dir * 0.27 + UP * 0.21, hub], [0.104, 0.049, 0.028], 4)
		var color := Color("897038") if i < 5 else Color("365028").lerp(Color("90923e"), _rng.randf())
		var normal := side.cross(axis)
		var last := hub + axis.rotated(normal, -1.18) * 0.51 * length
		for j in 17:
			var ray := axis.rotated(normal, -1.18 + (j + 1) * 2.36 / 17.0)
			var next := hub + ray * 0.51 * length
			var point := hub + hub.direction_to(last.lerp(next, 0.5)) * length * _rng.randf_range(0.83, 1.18) - UP * length * 0.31
			crown.set_normal((normal + ray * 0.38).normalized())
			crown.set_color(color.darkened(0.42))
			crown.set_uv(Vector2(0, 1))
			crown.add_vertex(hub)
			crown.set_color(color)
			crown.set_uv(Vector2(0, 0.5))
			crown.add_vertex(last)
			crown.add_vertex(next)
			crown.add_vertex(next)
			crown.add_vertex(last)
			crown.set_color(color.lightened(_rng.randf_range(0.0, 0.11)))
			crown.set_uv(Vector2(0, 0))
			crown.add_vertex(point)
			last = next
	trunk.index()
	crown.index()
	var mesh := crown.commit(trunk.commit())
	_trunk_sizes[mesh] = Vector2(0.198, mesh.get_aabb().end.y)
	return mesh

func _shrub(leaves: Material) -> Mesh:
	var st := _start(leaves)
	for i in 21:
		var dir := Vector3.RIGHT.rotated(UP, i * 2.4)
		var tip := dir * _rng.randf_range(0.32, 0.87) + UP * _rng.randf_range(0.38, 1.29)
		var tint := Color("354521").lerp(Color("849239") if _m.aramis else Color("89703e"), _rng.randf())
		var width := dir.cross(UP).rotated(tip.normalized(), sin(i * 5.1) * 0.94)
		_frond(st, dir * 0.12 - UP * 0.1, tip, width * (0.21 + tip.y * 0.11), tint)
	st.index()
	return st.commit()

func _woodland() -> void:
	var bark := _material(WOOD)
	var leaves := _spray()
	var broad := _tree(bark, leaves, 9.2, 0.336, 0.46) if _m.aramis else _tree(bark, leaves, 7.2, 0.32, 0.48)
	var tall := _tree(bark, leaves, 11.6, 0.213, 0.28) if _m.aramis else _tree(bark, leaves, 8.9, 0.238, 0.32)
	var bush := _shrub(leaves)
	var palm: Mesh
	var forward: Vector2 = _m.start.direction_to(_m.fire)
	var side := forward.orthogonal()
	if _m.aramis:
		var fig := MeshInstance3D.new()
		fig.mesh = _tree(bark, leaves, 9.4, 0.34, 0.44, true)
		fig.position = _m.at(_m.perch)
		fig.basis = Basis.looking_at(Vector3(forward.x, 0, forward.y))
		add_child(fig)
		_shade(_m.perch, 2.1)
		palm = _palm()
		for spot: Vector3 in [Vector3(12.4, 0.91, -7.9), Vector3(15.6, 0.68, -9.5), Vector3(17.2, 1.06, 6.7)]:
			var p: Vector2 = _m.start + forward * spot.x + side * spot.z
			_place(palm, _m.at(p), Vector3.ONE * spot.y)
	var flank: Vector2 = _m.start + forward * 8.1 + side * 8.4
	if not _reserved(flank, 0.42) and _m.walkable(flank):
		_place(broad, _m.at(flank), Vector3.ONE * 0.92, 42.0, 1.75)
	for i in range(-16, 16):
		for j in range(-16, 16):
			var q := (Vector2(i, j) + Vector2(_rng.randf_range(0.12, 0.88), _rng.randf_range(0.12, 0.88))) * 4.6
			if q.length_squared() > 72 * 72:
				continue
			var p: Vector2 = _m.project(q)
			var bank: float = absf(q.y - _m.river(q.x)) - _m.width(q.x)
			if bank < 0.79 or _reserved(p, 0.48):
				continue
			var cover := _cover(p, bank)
			var chance := 0.083 + 0.81 * cover if _m.aramis else 0.032 + 0.64 * cover
			var offset: Vector2 = p - _m.start
			var near_view := offset.length_squared() < 21 * 21 and offset.dot(forward) > (0.0 if _m.aramis else 0.72 * offset.length())
			var wooded := not near_view and _rng.randf() < chance
			if wooded and (_m.edge(p) > 0.0 or _m.walkable(p)):
				var tree := broad if _rng.randf() < 0.57 else tall
				if _m.aramis and _rng.randf() < (0.31 if bank < 9.0 else 0.135):
					tree = palm
				var size := _rng.randf_range(0.74, 1.21)
				_place(tree, _m.at(p), Vector3(size, size * _rng.randf_range(0.91, 1.14), size), 42.0, 1.45)
			if _rng.randf() < (0.62 if wooded else 0.32):
				for k in _rng.randi_range(2, 6):
					var s := p + Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf_range(1.0, 3.5)
					if not _reserved(s, 0.82) and _m.height_at(s) > 0.04:
						var size := _rng.randf_range(0.43, 1.21)
						_place(bush, _m.at(s), Vector3(size, size * (1.0 if _m.aramis else 0.65), size))

func _rock(material: Material) -> Mesh:
	var st := _start(material)
	var ring := PackedVector3Array()
	var widths := [0.83, 1.0, 0.73, 0.0] if _m.aramis else [0.89, 1.0, 0.87, 0.0]
	var levels := [-0.48, 0.21, 0.71, 0.93] if _m.aramis else [-0.56, 0.11, 0.84, 0.9]
	for i in 10:
		ring.append(Vector3.DOWN)
	for level in 4:
		if not _m.aramis:
			st.set_smooth_group(level)
		var next := PackedVector3Array()
		for i in 10:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 10)
			var r: float = widths[level]
			var y: float = levels[level]
			if not _m.aramis:
				d /= maxf(absf(d.x), absf(d.z)) * 1.11
			var p := d * r * _rng.randf_range(0.79, 1.09) + UP * (y + r * _rng.randf_range(-0.17, 0.17))
			next.append(p + Vector3.RIGHT * y * 0.21)
		for i in 10:
			var j := (i + 1) % 10
			for p in [ring[i], next[i], next[j], next[j], ring[j], ring[i]]:
				st.add_vertex(p)
		ring = next
	st.generate_normals()
	st.index()
	return st.commit()

func _stones() -> Mesh:
	var stone := _material(GROUND)
	stone.set_shader_parameter("stone", true)
	var rock := _rock(stone)
	for i in (121 if _m.aramis else 335):
		var center: Vector2
		var scale: float
		if i == 0 and not _m.aramis:
			var forward: Vector2 = _m.start.direction_to(_m.fire)
			center = _m.start + forward * 13.3 - forward.orthogonal() * 10.1
			scale = 2.64
		else:
			var q := Vector2(_rng.randf_range(-72, 72), _rng.randf_range(-72, 72))
			if q.length_squared() > 71 * 71:
				continue
			var bank: float = absf(q.y - _m.river(q.x)) - _m.width(q.x)
			if bank < 1.3:
				continue
			center = _m.project(q)
			if _m.aramis and center.distance_squared_to(_m.start) < 22 * 22:
				continue
			scale = _rng.randf_range(0.33, 0.94)
			if not _m.aramis:
				var shoulder := smoothstep(13, 46, absf(q.x)) * smoothstep(0, 9, bank)
				scale *= 1.3 + shoulder * _rng.randf_range(0.3, 2.8)
		for k in _rng.randi_range(2, 6):
			var r := scale if k == 0 else scale * _rng.randf_range(0.18, 0.7)
			var p := center + Vector2.RIGHT.rotated(TAU * _rng.randf()) * (0.0 if k == 0 else scale * _rng.randf_range(0.7, 1.72))
			if _reserved(p, r * 1.22) or _m.height_at(p) < 0.025:
				continue
			var height := r * _rng.randf_range(0.48, 1.19)
			_place(rock, _m.at(p, -height * 0.15), Vector3(r, height, r * 0.8), 42.0, 1.34)
			if height > 0.36:
				_m.block(p, r * 0.93)
	return rock

func _pebbles(rock: Mesh) -> void:
	for i in (2300 if _m.aramis else 4300):
		var x := _rng.randf_range(-68, 68)
		var y := _rng.randf_range(-61, 61)
		if i < 2450:
			y = _m.river(x) + signf(y) * (_m.width(x) + _rng.randf_range(-0.53, 1.81))
		var p: Vector2 = _m.project(Vector2(x, y))
		var r := _rng.randf_range(0.04, 0.25 if i < 2450 else 0.14)
		_place(rock, _m.at(p), Vector3(r, r * 0.54, r * 0.76), 15.0)
	if _m.aramis:
		return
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
	var green := _tuft(grass, Color("60792c") if _m.aramis else Color("536435"))
	var straw := _tuft(grass, Color("b18b40") if _m.aramis else Color("8d814a"))
	for i in 57000:
		var q := Vector2(_rng.randf_range(-66, 66), _rng.randf_range(-66, 66))
		if q.length_squared() > 66 * 66:
			continue
		var p: Vector2 = _m.project(q)
		var bank: float = absf(q.y - _m.river(q.x)) - _m.width(q.x)
		if bank < 0.15:
			continue
		var cover := _cover(p, bank)
		var density := _noise.get_noise_2dv(p * 3.4)
		if _rng.randf() < cover * 0.68 - density:
			continue
		if not _m.aramis and _m.on_trail(p, _rng.randf_range(0.51, 1.04)):
			continue
		if p.distance_squared_to(_m.branch) < 0.81 or p.distance_squared_to(_m.wound) < 1.69:
			continue
		var size := _rng.randf_range(0.48, 1.12) * (1.0 + density * 0.67)
		var height := size * (1.52 if bank < 1.25 else 1.0 - 0.48 * cover)
		if _m.aramis:
			var edge := smoothstep(5.85, 8.1, p.distance_to(_arena) + density * 0.64)
			height = lerpf(0.16 * size, height * 1.34, edge)
		else:
			height *= 0.83
		var dry := bank > 1.7 and _noise.get_noise_2dv(p * 1.56) + _rng.randf() * 0.45 > 0.29 + cover * 0.22
		_place(straw if dry else green, _m.at(p), Vector3(size, height, size), 15.0, 0.39)
