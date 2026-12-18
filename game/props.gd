extends Node3D

const Flame := preload("res://game/embers.gdshader")
const Smoke := preload("res://game/cinders.gdshader")
const Field := preload("res://game/field.gdshader")
const Ochre := preload("res://game/ochre.gdshader")
var pigments := {}
var surfaces := {}

func weather(item: MeshInstance3D, kind: String, tint: String) -> void:
	var key := kind + tint
	if not surfaces.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = Field
		mat.set_shader_parameter("tint", Color(tint))
		mat.set_shader_parameter("boulder", kind == "rock")
		mat.set_shader_parameter("timber", kind in ["wood", "coal"])
		mat.set_shader_parameter("burned", kind == "coal")
		surfaces[key] = mat
	item.material_override = surfaces[key]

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
	for twig in log.get_children():
		weather(twig, "wood", "906a48")
	for i in 5:
		rod(log, Vector3(i*0.025-0.18, 0.09, 0), Vector3(i*0.025-0.16, 0.09, 0), 0.079, "bc955f")
	return log

func print_hand(parent: Node3D, p: Vector3) -> Node3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.33, 0.36)
	var print_mesh := part(parent, mesh, p, "ffffff")
	print_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = Ochre
	print_mesh.material_override = ink
	return print_mesh

func stele(parent: Node3D) -> void:
	var front := PackedVector3Array([
		Vector3(-0.49,-0.23,0.094), Vector3(0.55,-0.23,0.094), Vector3(0.6,0.33,0.094),
		Vector3(0.47,1.1,0.094), Vector3(0.29,1.42,0.094), Vector3(-0.06,1.51,0.094),
		Vector3(-0.37,1.32,0.094), Vector3(-0.45,0.89,0.094), Vector3(-0.57,0.61,0.094)
	])
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in front.size():
		var a := front[i-1]
		var b := front[i]
		var rim_a := a * Vector3(1.3,1.08,-1.7)
		var rim_b := b * Vector3(1.3,1.08,-1.7)
		var back_a := a * Vector3(0.81,0.92,-6.2)
		var back_b := b * Vector3(0.81,0.92,-6.2)
		mesh.set_smooth_group(-1)
		for point in [b, a, Vector3(0,0.7,0.094), a, b, rim_b, a, rim_b, rim_a,
				rim_a, rim_b, back_a, back_a, rim_b, back_b, back_a, back_b, Vector3(0,0.6,-0.76)]:
			mesh.add_vertex(point)
	mesh.generate_normals()
	weather(part(parent, mesh.commit(), Vector3.ZERO, "726354"), "slate", "a19a82")

func plume(parent: Node3D, shader: Shader, size: Vector2, height: float) -> void:
	var shape := QuadMesh.new()
	shape.size = size
	var sheet := part(parent, shape, Vector3.UP * height, "ffffff")
	var mat := ShaderMaterial.new()
	mat.shader = shader
	sheet.material_override = mat
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func sparks(parent: Node3D) -> void:
	var ash := CPUParticles3D.new()
	ash.amount = 49
	ash.lifetime = 2.45
	ash.preprocess = 2.45
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ash.emission_sphere_radius = 0.2
	ash.direction = Vector3.UP
	ash.spread = 21
	ash.gravity = Vector3(0.25, 0.19, 0.0)
	ash.initial_velocity_min = 0.37
	ash.initial_velocity_max = 1.28
	ash.scale_amount_min = 0.24
	ash.scale_amount_max = 1.0
	ash.scale_amount_curve = Curve.new()
	ash.scale_amount_curve.add_point(Vector2(0,1))
	ash.scale_amount_curve.add_point(Vector2(0.55,0.84))
	ash.scale_amount_curve.add_point(Vector2(1,0))
	var spark := QuadMesh.new()
	spark.size = Vector2(0.006,0.015)
	var light := surface("ffae57")
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark.material = light
	ash.mesh = spark
	ash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ash.position = Vector3.UP * 0.45
	parent.add_child(ash)

func hearth(parent: Node3D, p: Vector3, scale_factor: float) -> Node3D:
	var hot := pivot(parent, p)
	var bed := stone(hot, Vector3.ZERO, Vector3(1.61,0.15,1.59), "201f1d", true)
	weather(bed, "slate", "241f1d")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p)
	for i in 15:
		var angle := TAU * i / 15.0
		var off := Vector3(cos(angle), 0, sin(angle))
		var shape := Vector3(rng.randf_range(0.23,0.43),rng.randf_range(0.18,0.43),rng.randf_range(0.33,0.51))
		var rock := stone(hot, off * rng.randf_range(0.66,0.78) + Vector3.UP * 0.04, shape, "746a59", true)
		rock.rotation = Vector3(rng.randf_range(-0.45,0.45),-angle,rng.randf_range(-0.4,0.4))
		weather(rock, "rock", ["756c60","595553","97846e","665e58"][i%4])
		var start := off * rng.randf_range(0.37,0.64) + Vector3.UP * 0.1
		var tip := -off * rng.randf_range(0.03,0.28) + Vector3.UP * rng.randf_range(0.16,0.49)
		var chunk := rod(hot, start, tip, rng.randf_range(0.037,0.092), "321f16", rng.randf_range(0.62,1.0))
		weather(chunk, "coal", "493729")
	plume(hot, Flame, Vector2(1.71,1.59) * scale_factor, 0.75 * scale_factor)
	if scale_factor > 0.8:
		plume(hot, Smoke, Vector2(3.2,3.8) * scale_factor, 1.98 * scale_factor)
		sparks(hot)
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
