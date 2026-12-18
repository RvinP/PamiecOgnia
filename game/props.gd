extends Node3D

const Flame := preload("res://game/embers.gdshader")
var pigments := {}

func surface(tone: String) -> StandardMaterial3D:
	if not pigments.has(tone):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tone)
		mat.roughness = 0.94
		pigments[tone] = mat
	return pigments[tone]

func part(parent: Node3D, mesh: Mesh, point: Vector3, tone: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = surface(tone)
	parent.add_child(item)
	item.position = point
	return item

func stone(parent: Node3D, p: Vector3, size: Vector3, tone: String, fine := false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12 if fine else 7
	mesh.rings = 7 if fine else 4
	var obj := part(parent, mesh, p, tone)
	obj.scale = size
	return obj

func rod(parent: Node3D, a: Vector3, b: Vector3, r: float, tone: String, end := 1.0) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = r
	shape.top_radius = r * end
	shape.radial_segments = 8
	shape.height = a.distance_to(b)
	var item := part(parent, shape, a.lerp(b, 0.5), tone)
	item.basis = Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	return item

func pivot(parent: Node3D, p: Vector3, yaw := 0.0) -> Node3D:
	var obj := Node3D.new()
	parent.add_child(obj)
	obj.position = p
	obj.rotation.y = yaw
	return obj

func branch(parent: Node3D, p: Vector3) -> Node3D:
	var log := pivot(parent, p)
	rod(log, Vector3(-0.88, 0.06, 0), Vector3(0.35, 0.1, 0), 0.083, "906139", 0.65)
	rod(log, Vector3(0.14, 0.1, 0), Vector3(0.74, 0.43, 0.07), 0.053, "995f39", 0.36)
	rod(log, Vector3(0.32, 0.1, 0), Vector3(0.92, 0.13, -0.26), 0.05, "855839", 0.5)
	for i in 3:
		rod(log, Vector3(i*0.06-0.18, 0.09, 0), Vector3(i*0.06-0.14, 0.09, 0), 0.078, "e6c18a")
	return log

func print_hand(parent: Node3D, p: Vector3, tone: String) -> Node3D:
	var palm := pivot(parent, p)
	stone(palm, Vector3.ZERO, Vector3(0.15, 0.17, 0.016), tone, true)
	for i in 5:
		var x := float(i-2)
		var start := Vector3(x*0.034, 0.05 if i else -0.02, 0)
		var tip := Vector3(x*0.049, 0.2 - x*x*0.016 if i else 0.07, 0)
		rod(palm, start, tip, 0.015, tone, 0.54)
	return palm

func hearth(parent: Node3D, p: Vector3, scale_factor: float) -> Node3D:
	var hot := pivot(parent, p)
	stone(hot, Vector3.ZERO, Vector3(1.46, 0.12, 1.32), "26201d")
	for i in 11:
		var off := Vector3(cos(i*0.571), 0, sin(i*0.571))
		stone(hot, off * 0.69, Vector3(0.42, 0.38, 0.33), "635443" if i % 2 == 0 else "483e37").rotate_y(i)
		rod(hot, off*0.54, off*0.06 + Vector3.UP*0.4, 0.069, "391d10", 0.75)
	var tongue := QuadMesh.new()
	tongue.size = Vector2(1.45, 1.39) * scale_factor
	var flame := part(hot, tongue, Vector3.UP * 0.69 * scale_factor, "ffffff")
	var mat := ShaderMaterial.new()
	mat.shader = Flame
	flame.material_override = mat
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hot.scale *= scale_factor
	return hot

func shelter(m, point: Vector2, bearing: float, clan: int) -> void:
	var camp := pivot(self, m.at(point, -0.32), bearing)
	var top := Vector3(0.24, 3.15, -0.17)
	for i in 9:
		var dir := Vector3(sin(0.53+i*0.65), 0, cos(0.53+i*0.65))
		var foot := dir * 2.12 - Vector3.UP * 0.56
		rod(camp, foot, foot.lerp(top, 1.1 + (i % 3)*0.073), 0.095, "443122", 0.46)
	var hide := CylinderMesh.new()
	hide.top_radius = 0.32
	hide.bottom_radius = 2.23
	hide.height = 3.27
	hide.radial_segments = 9
	part(camp, hide, Vector3(0.12, 1.25, -0.12), ["735039","624838","504032","625343","684336","453730"][clan])
	stone(camp, Vector3(0, 0.62, 1.64), Vector3(1.28, 2.91, 0.38), "1b130f").rotate_x(-0.52)
	for i in 4:
		rod(camp, top + Vector3.UP * (i*0.055-0.24), top + Vector3.UP * (i*0.055-0.19), 0.25, "ad7b4a")

func bowl(parent: Node3D, p: Vector3) -> Node3D:
	var dish := pivot(parent,p)
	rod(dish, Vector3.ZERO, Vector3.UP * 0.2, 0.13, "946344", 1.9)
	rod(dish, Vector3.UP * 0.2, Vector3.UP * 0.206, 0.207, "4a2d18")
	for i in 6:
		stone(dish, Vector3(cos(i)*0.105,0.22,sin(i)*0.105), Vector3(0.124,0.092,0.14), "ce9c5e")
	return dish
