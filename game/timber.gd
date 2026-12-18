extends Node3D

var valley
var forest
var trees := {}
var cuts := {}
var logs: Array[RigidBody3D] = []
var ground: StaticBody3D
var knock := AudioStreamPlayer3D.new()

func setup(m, land) -> void:
	valley = m
	forest = land
	for index in land.trees.size():
		var p: Vector3 = land.trees[index].position
		var cell := Vector2i((Vector2(p.x,p.z)/4.0).floor())
		if not trees.has(cell):
			trees[cell] = []
		trees[cell].append(index)
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(12000)
	var rng := RandomNumberGenerator.new()
	rng.seed = 190
	for i in 6000:
		var t := i/22050.0
		var crack := rng.randf_range(-0.45,0.45)*exp(-t*79.0)
		var ring := (sin(t*762.0) + 0.4*sin(t*1730.0)) * 0.41 * exp(-t*22.0)
		data.encode_s16(i*2, int((crack+ring)*28500))
	wave.data = data
	knock.stream = wave
	knock.max_polyphony = 4
	add_child(knock)

func has_cuts() -> bool:
	return not cuts.is_empty()

func target(player: Vector2, facing: Vector2) -> int:
	var cell := Vector2i((player/4.0).floor())
	var best := 2.1
	var chosen := -1
	for x in range(cell.x-1, cell.x+2):
		for y in range(cell.y-1, cell.y+2):
			var key := Vector2i(x,y)
			if not trees.has(key):
				continue
			for index: int in trees[key]:
				var t: Dictionary = forest.trees[index]
				if t.detached:
					continue
				var offset := Vector2(t.position.x,t.position.z) - player
				var distance: float = offset.length() - t.radius
				if distance < best and offset.dot(facing) > 0.0 and absf(offset.cross(facing)) < t.radius + 0.16:
					best = distance
					chosen = index
	return chosen

func chop(player: Vector2, facing: Vector2) -> String:
	var index := target(player, facing)
	if index < 0:
		return ""
	var tree: Dictionary = forest.trees[index]
	var root: Vector3 = tree.position
	var p := Vector2(root.x, root.z)
	var hits := clampi(ceili(tree.radius*10.0), 3, 7)
	cuts[index] = cuts.get(index, 0) + 1
	knock.position = root + Vector3.UP
	knock.pitch_scale = 1.12 - 0.05*cuts[index]
	knock.play()
	if cuts[index] < hits:
		return "Nacięcie pnia   %d / %d" % [cuts[index], hits]
	if not ground:
		build_ground()
	valley.unblock(p, tree.radius)
	var crown: Node3D = forest.detach_tree(index)
	var length: float = tree.height*0.84
	var trunk := RigidBody3D.new()
	trunk.mass = clampf(PI*tree.radius*tree.radius*length*390, 40, 2600)
	trunk.position = root + Vector3.UP*(length*0.5+0.12)
	var shape := CapsuleShape3D.new()
	shape.radius = tree.radius
	shape.height = length
	collider(trunk, shape)
	crown.position -= trunk.position
	trunk.add_child(crown)
	add_child(trunk)
	logs.append(trunk)
	var hinge := PinJoint3D.new()
	add_child(hinge)
	hinge.position = root + Vector3.UP*0.16
	hinge.node_a = hinge.get_path_to(trunk)
	trunk.set_meta("hinge", hinge)
	var direction := player.direction_to(p)
	trunk.apply_impulse(Vector3(direction.x,0,direction.y)*trunk.mass*0.78, Vector3.UP*0.45*length)
	return "Pień pęka. Odsuń się."

func collider(body: PhysicsBody3D, shape: Shape3D) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	body.add_child(node)

func build_ground() -> void:
	ground = StaticBody3D.new()
	add_child(ground)
	var terrain := HeightMapShape3D.new()
	terrain.map_width = 201
	terrain.map_depth = 201
	var samples := PackedFloat32Array()
	samples.resize(201*201)
	for z in 201:
		for x in 201:
			samples[z*201+x] = valley.height_at(Vector2(x-100,z-100))
	terrain.map_data = samples
	collider(ground, terrain)

func _physics_process(_dt: float) -> void:
	for log_body in logs:
		if log_body.has_meta("hinge") and log_body.basis.y.y < 0.44:
			log_body.get_meta("hinge").queue_free()
			log_body.remove_meta("hinge")
			knock.position = log_body.position
			knock.pitch_scale = 0.32
			knock.play()

func nearby(player: Vector2) -> RigidBody3D:
	for body in logs:
		if body.has_meta("hinge") or body.linear_velocity.length_squared() > 2.25:
			continue
		var extent: Vector3 = body.basis.y * body.get_child(0).shape.height * 0.5
		var foot: Vector3 = valley.at(player, 0.5)
		if Geometry3D.get_closest_point_to_segment(foot, body.position-extent, body.position+extent).distance_to(foot) < 2.5:
			return body
	return null

func take(player: Vector2) -> void:
	var body := nearby(player)
	logs.erase(body)
	body.queue_free()
