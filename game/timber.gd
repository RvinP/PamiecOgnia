extends Node3D

var standing := {}
var obstacles := {}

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
		standing[Vector2(p.x,p.z)] = land.trees[index].height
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

func target(player: Vector2, facing: Vector2, pitch: float) -> int:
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
				if distance >= best or offset.dot(facing) <= 0.0 or absf(offset.cross(facing)) >= t.radius + 0.16:
					continue
				var height: float = valley.height_at(player) + 1.53 + tan(pitch)*distance - t.position.y
				if height < 0.12 or height > 2.1 or distance / cos(pitch) > 2.22:
					continue
				best = distance
				chosen = index
	if chosen >= 0:
		var root: Vector3 = forest.trees[chosen].position
		var toward := player.direction_to(Vector2(root.x,root.z))
		var d := 0.1
		while d < best-0.37:
			if not valley.walkable(player + toward*d):
				return -1
			d += 0.1
	return chosen

func chop(player: Vector2, index: int) -> String:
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
	standing.erase(p)
	if obstacles.has(p):
		obstacles[p].free()
		obstacles.erase(p)
	add_obstacles(p, tree.height + 2.0)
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
	trunk.linear_velocity = Vector3(direction.x,0,direction.y)*0.78
	trunk.angular_velocity = Vector3.UP.cross(trunk.linear_velocity)/(trunk.position.y-hinge.position.y)
	return "Pień pęka. Odsuń się."

func add_obstacles(center: Vector2, reach: float) -> void:
	var low := Vector2i(((center - Vector2.ONE*reach)/4.0).floor())
	var high := Vector2i(((center + Vector2.ONE*reach)/4.0).floor())
	for x in range(low.x, high.x+1):
		for z in range(low.y, high.y+1):
			var cell := Vector2i(x,z)
			if not valley.blocks.has(cell):
				continue
			for b: Vector3 in valley.blocks[cell]:
				var p := Vector2(b.x,b.y)
				if obstacles.has(p) or p.distance_squared_to(center) > reach*reach:
					continue
				var obstacle := StaticBody3D.new()
				var radius := sqrt(b.z)-0.36
				if standing.has(p):
					var trunk := CylinderShape3D.new()
					trunk.radius = radius
					trunk.height = standing[p]
					obstacle.position = valley.at(p, trunk.height*0.5)
					collider(obstacle, trunk)
				else:
					var rock := SphereShape3D.new()
					rock.radius = radius
					obstacle.position = valley.at(p)
					collider(obstacle, rock)
				obstacles[p] = obstacle
				add_child(obstacle)

func clearance(body: RigidBody3D, p: Vector2) -> float:
	var shape: CapsuleShape3D = body.get_child(0).shape
	var span := body.basis.y * (shape.height*0.5 - shape.radius)
	var base: Vector3 = valley.at(p, 0.32)
	var points := Geometry3D.get_closest_points_between_segments(base, base+Vector3.UP*1.12, body.position-span, body.position+span)
	return points[0].distance_to(points[1]) - shape.radius - 0.32

func clear_step(player: Vector2, next: Vector2) -> bool:
	for body in logs:
		var gap := clearance(body, next)
		if gap < 0.0 and gap <= clearance(body, player):
			return false
	return true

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
		if log_body.has_meta("hinge") and (log_body.basis.y.y < 0.64 or log_body.sleeping):
			log_body.get_meta("hinge").queue_free()
			log_body.remove_meta("hinge")
			knock.position = log_body.position
			knock.pitch_scale = 0.32
			knock.play()

func hit_by_trunk(player: Vector2) -> bool:
	for body in logs:
		if not body.has_meta("hit") and body.linear_velocity.length_squared() > 5.0 and clearance(body, player) < 0:
			body.set_meta("hit", true)
			return true
	return false

func nearby(player: Vector2) -> RigidBody3D:
	for body in logs:
		if body.has_meta("hinge") or absf(body.basis.y.y) > 0.65 or body.linear_velocity.length_squared() > 1.0 or body.angular_velocity.length_squared() > 0.08:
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
