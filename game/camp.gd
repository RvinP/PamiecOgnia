extends "res://game/props.gd"

var flame: Node3D
var light: OmniLight3D
var wood: Node3D
var token: Node3D
var second: Node3D
var clock: Node3D
var pad: Node3D
var dishes: Array[Node3D] = []
var food: Array[Vector2] = []
var fire_screen: Vector3
var m

func setup(map) -> void:
	m = map
	var rng := RandomNumberGenerator.new()
	rng.seed = m.world_seed + 128
	var dir: Vector2 = m.start.direction_to(m.fire)
	var side := dir.orthogonal()
	var yaw := -dir.angle() - PI*0.5
	pad = pivot(self, m.at(m.start), yaw)
	capsule()
	clock = pivot(pad, Vector3.ZERO)
	for i in 12:
		var a := TAU*i/12.0
		var rim := Vector3(cos(a),0,sin(a))
		rod(clock, rim*1.17, rim*1.19 + Vector3.UP * 0.095, 0.095, "d7c48a")
	wood = branch(self, m.at(m.branch))
	wood.rotation.y = yaw
	var ashes: Vector3 = m.at(m.fire)
	flame = hearth(self, ashes, 0.88)
	light = OmniLight3D.new()
	light.light_color = Color("ffa252")
	light.omni_range = 10.0
	light.light_energy = 3.2
	add_child(light)
	light.position = ashes + Vector3.UP*0.94
	var slab: Vector2 = m.fire - side * 1.7
	token = pivot(self, m.at(slab), yaw)
	var face := BoxMesh.new()
	face.size = Vector3(1.05, 0.93, 0.19)
	part(token, face, Vector3(0, 0.97, 0), "937356")
	for i in 9:
		var rock := stone(token, Vector3(0.06*rng.randf_range(-1,1), i*0.18-0.18, -0.26), Vector3(1.64-i*0.058,0.68,0.75), "6a5747")
		rock.rotate_y(rng.randf_range(-0.2,0.2))
	print_hand(token, Vector3(-0.15, 0.95, 0.098), "7d2a19").rotation.z = 0.13
	second = print_hand(token, Vector3(0.19, 0.91, 0.098), "5c2618")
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
			print_hand(post, Vector3(0,1.3,0.166), "871d10")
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

func capsule() -> void:
	var trim := surface("709b98")
	trim.emission_enabled = true
	trim.emission = Color("6fc2be")
	trim.emission_energy_multiplier = 1.8
	rod(pad, Vector3.DOWN * 0.16, Vector3.UP*0.08, 1.28, "41392e")
	rod(pad, Vector3.UP*0.08, Vector3.UP*0.1, 1.06, "282e2b")
	for i in 7:
		var t := i * 0.66 - 1.98
		var axis := Vector3(sin(t), 0, cos(t))
		var bottom := axis * 1.18
		var top := bottom + Vector3.UP*2.27
		rod(pad, bottom, top, 0.12, "68533d")
		rod(pad, top, top*Vector3(0.12,1,0.12) + Vector3.UP*0.53, 0.073, "8b7250")
		rod(pad, bottom * 0.9 + Vector3.UP*0.49, top - axis*0.12, 0.024, "709b98")
		for h in [0.26, 1.88, 2.26]:
			rod(pad, bottom + Vector3.UP*h, bottom + Vector3.UP*(h+0.12), 0.168, "382d21")
	for i in 3:
		var band := TorusMesh.new()
		band.inner_radius = 1.21
		band.outer_radius = 1.35
		band.rings = 24
		band.ring_segments = 6
		part(pad, band, Vector3.UP * [0.17, 2.17, 2.38][i], "896f44")

func flicker(t: float, stoked: bool) -> void:
	light.light_energy = (4.4 if stoked else 1.45)*(1.0+0.084*sin(14*t)+0.05*sin(25*t))
