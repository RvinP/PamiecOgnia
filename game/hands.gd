extends "res://game/props.gd"

var arm: Node3D
var shaft: Node3D
var risk: Node3D
var axe: Node3D

func _ready() -> void:
	arm = pivot(self, Vector3.ZERO)
	shaft = pivot(arm, Vector3.ZERO)
	axe = pivot(arm, Vector3.ZERO, -0.15)
	rod(axe, Vector3.BACK*0.16, Vector3.FORWARD*0.58, 0.026, "89532e", 1.33)
	stone(axe, Vector3(-0.06,0.0,-0.515), Vector3(0.275,0.059,0.141), "535653")
	stone(axe, Vector3(-0.167,0,-0.515), Vector3(0.076,0.027,0.14), "a1a39b")
	for i in 6:
		var z := -0.47 - i*0.014
		rod(axe, Vector3(0.031,0,z), Vector3(-0.045,0,z), 0.04, "71472b" if i%2 else "432c20")
	rod(shaft, Vector3.BACK*0.6, Vector3.FORWARD*1.36, 0.024, "865637", 0.72)
	var blade := stone(shaft, Vector3.FORWARD*1.46, Vector3(0.086,0.038,0.31), "5d6465")
	blade.rotation.z = -0.4
	rod(shaft, Vector3.FORWARD*1.41, Vector3.FORWARD*1.68, 0.033, "95958e", 0).scale.z = 0.57
	for i in 8:
		var a := -1.32 + i*0.018
		rod(shaft, Vector3.BACK*a, Vector3.BACK*(a+0.014), 0.026, "352923" if i%2 else "514031")
	rod(arm, Vector3(0.17,-0.235,0.48), Vector3(0.029,-0.039,0.04), 0.093, "554735", 0.74)
	for i in 4:
		stone(arm, Vector3(0.003,0.008,i*0.024-0.05), Vector3(0.105,0.086,0.029), "a47a59", true)
	stone(arm, Vector3(-0.028,-0.001,0.025), Vector3(0.037,0.079,0.046), "b18c69", true)
	for i in 4:
		var a := Vector3(0.03,-0.052,0.057) + Vector3(0.005,-0.006,0.015)*i
		rod(arm, a, a+Vector3(0.004,-0.006,0.014), 0.079, "715333" if i%2 else "2b211b")
	risk = pivot(self, Vector3(-0.32,-0.36,-0.56))
	rod(risk, Vector3(-0.24,0.11,0), Vector3(0.26,0.04,0.05), 0.067, "74523d", 0.63)
	for j in 4:
		var root := Vector3(0.251,0.062-0.013*j,0.031+0.015*j)
		rod(risk, root, root+Vector3(0.06,-0.085,0.052), 0.014, "8d6546", 0.81)
	stone(risk,Vector3(-0.16,0,0),Vector3(0.61,0.45,0.7), "48372a")

func tool(use_axe: bool) -> void:
	axe.visible = use_axe
	shaft.visible = not use_axe

func sway(bob: float, stabbing: float, carrying: bool, armed: bool) -> void:
	arm.visible = armed
	risk.visible = carrying
	risk.position.y = -0.36 + bob*0.02
	arm.position = Vector3(0.265 - 0.08*stabbing, -0.238 + bob*0.016 + stabbing*0.12, -0.48 - stabbing*0.48)
	arm.rotation = Vector3(0.21 + bob*0.016 - 0.14*stabbing, 0.087+0.04*stabbing, -0.43)
	if axe.visible:
		arm.rotation = Vector3(0.48 - 0.38*stabbing, -0.07 + 0.62*stabbing, 0.37 - 0.62*stabbing)
		arm.position.z += 0.31*stabbing
