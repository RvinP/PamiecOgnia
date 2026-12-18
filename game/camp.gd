extends "res://game/props.gd"

var flame: Node3D
var light: OmniLight3D
var branches: Dictionary[Vector2, Node3D] = {}
var token: Node3D
var second: Node3D
var pod := preload("res://game/chronopod.gd").new()
var dishes: Array[Node3D] = []
var food: Array[Vector2] = []
var fire_screen: Vector3
var m

func setup(map) -> void:
	m = map
	var dir: Vector2 = m.start.direction_to(m.fire)
	var yaw := -dir.angle() - PI*0.5
	pod.position = m.at(m.start)
	pod.rotation.y = yaw
	add_child(pod)
	if m.aramis:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = m.world_seed + 128
	var side := dir.orthogonal()
	var fallen: Vector2 = m.start.lerp(m.fire, 0.32) - side * 1.15
	for spot: Vector2 in [fallen, m.branch]:
		var bundle := branch(self, m.at(spot))
		bundle.rotation.y = yaw
		branches[spot] = bundle
	var ashes: Vector3 = m.at(m.fire)
	flame = hearth(self, ashes, 0.88)
	light = OmniLight3D.new()
	light.light_color = Color("ff9c4a")
	light.omni_range = 10.0
	light.light_energy = 3.2
	add_child(light)
	light.position = ashes + Vector3.UP*0.72
	var slab: Vector2 = m.fire - side * 1.7
	token = pivot(self, m.at(slab), yaw)
	stele(token)
	print_hand(token, Vector3(-0.152, 1.02, 0.098)).rotation.z = 0.13
	second = print_hand(token, Vector3(0.18, 0.94, 0.098))
	second.rotation.z = -0.11
	second.visible = false
	fire_screen = token.to_global(Vector3(0, 1.04, 1.25))
	var tents := [Vector2(-1,0), Vector2(0,1), Vector2(1,0), Vector2(-1,0), Vector2(-1,0), Vector2(1,0)]
	for i in m.camps.size():
		var c: Vector2 = m.camps[i]
		var offset: Vector2 = (c - m.fire).normalized() if i == 0 else m.project(tents[i]).normalized()
		if i >= 2:
			offset = c.normalized()
		var tent := c + offset * 4.25
		shelter(m, tent, -offset.angle()-PI*0.5, i)
		if i > 0:
			hearth(self, m.at(c + offset*1.06), 0.72)
		var basket := c + offset.orthogonal() * 1.55
		food.append(basket)
		dishes.append(bowl(self, m.at(basket)))
		if i == 5:
			bowl(self, m.at(basket + offset * 0.64))
		if i == 4:
			var post := pivot(self, m.at(c-offset.orthogonal()*1.8), yaw)
			rod(post, Vector3.DOWN*0.1, Vector3.UP*1.86, 0.17, "ab8964")
			print_hand(post, Vector3(0,1.3,0.171))
		for j in range(3+i%3):
			var stake: Vector3 = m.at(c + offset.orthogonal() * (j*0.66-1.6) + offset*2.35)
			var end := stake + Vector3(rng.randf_range(-0.34,0.34),rng.randf_range(1.15,2.1),0)
			rod(self, stake, end, 0.042, "533e2a", 0.55)
			rod(self, end, end+Vector3.UP*0.18, 0.046, "d5c09b", 0.0)
	for i in range(-5, 6):
		var span: float = m.width(m.ford_x)
		var ford_step: Vector2 = m.ford + m.project(Vector2(rng.randf_range(-0.49,0.49),span*i*0.2))
		stone(self, Vector3(ford_step.x, -0.2, ford_step.y), Vector3(0.85, 0.47, 0.64), "696254").rotate_y(i)
	for i in range(3,5):
		var from: Vector2 = m.trail[i]
		var to: Vector2 = m.trail[i+1]
		var across := from.direction_to(to).orthogonal()
		for j in range(1, int(from.distance_to(to)/1.7)):
			var p := from.move_toward(to, j*1.7) + across*(0.14 if j%2 else -0.14)
			if m.height_at(p) > 0:
				stone(self, m.at(p, 0.018), Vector3(0.22,0.065,0.38), "651f12").rotation.y = -across.angle()

func flicker(t: float, stoked: bool) -> void:
	light.light_energy = (3.4 if stoked else 1.45)*(1.0+0.084*sin(14*t)+0.05*sin(25*t))
