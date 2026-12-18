extends Node3D

const Timber := preload("res://game/timber.gd")
const Woodcraft := preload("res://game/woodcraft.gd")
const Valley := preload("res://game/valley.gd")
const Landscape := preload("res://game/landscape.gd")
const Human := preload("res://game/human.gd")
const Clans := preload("res://game/encounters.gd")
const FirstContact := preload("res://game/first_contact.gd")
const Weather := preload("res://game/weather.gd")
const Camp := preload("res://game/camp.gd")
const Hands := preload("res://game/hands.gd")
const Overlay := preload("res://game/overlay.gd")
const NIGHT := 720.0
const RANGE := 2.45

enum Mode { MENU, CAPSULE, SHIFT, CONTACT, CROSSING, WALK, SUNRISE, END }
var mode := Mode.MENU
var paused := false
var vhs := true
var sensitivity := 5
var volume := 10
var m: Valley
var land: Landscape
var group: Node3D
var people: Clans
var lesson: FirstContact
var camp: Camp
var sky: Weather
var camera := Camera3D.new()
var hands := Hands.new()
var hud := Overlay.new()
var traveler := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0
var gait := 0.0
var time := 0.0
var transition := 0.0
var health := 100
var filled := false
var supplied := false
var craft: Woodcraft
var bundle: Vector2
var burning := false
var carrying := false
var saved := false
var armed := true
var injured: Human
var victim: Vector2
var spear: Node3D
var dropped: Vector2
var attack := 0.0
var pain := 0.0
var words := ""
var fade := 0.0
var outcome := ""
var focus := ""
var prompt := ""
var axe := false
var focus_clan := -1
var timber: Timber

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	camera.fov = 77.0
	camera.near = 0.035
	camera.far = 270.0
	add_child(camera)
	camera.add_child(hands)
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	layer.add_child(hud)
	hud.bind(self)
	new_valley(randi())
	home()

func new_valley(value: int, early := false) -> void:
	if is_instance_valid(group):
		group.free()
	if is_instance_valid(land):
		land.free()
	m = Valley.new(value, early)
	land = Landscape.new()
	add_child(land)
	land.setup(m)
	if early:
		reset_night()
		return
	m.block(m.fire, 0.49)
	m.block(m.fire - m.start.direction_to(m.fire).orthogonal()*1.7, 0.71)
	for i in m.camps.size():
		var c := m.camps[i]
		var side := (c - m.fire).normalized() if i == 0 else c.normalized()
		if i == 1:
			side = m.project(Vector2.DOWN).normalized()
		var tent := c + side*4.25
		if not m.on_trail(tent, 3.0):
			m.block(tent, 1.77)
	reset_night()

func reset_night() -> void:
	if is_instance_valid(timber) and timber.is_inside_tree() and timber.has_cuts():
		new_valley(m.world_seed)
		return
	if is_instance_valid(group):
		group.free()
	group = Node3D.new()
	group.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(group)
	traveler = m.start
	face(m.fire)
	time = 0.0
	transition = 0.0
	gait = 0.0
	attack = 0.0
	pain = 0.0
	fade = 0.0
	hands.visible = false
	axe = false
	camera.fov = 77.0
	health = 100
	filled = false
	supplied = false
	burning = false
	carrying = false
	saved = false
	armed = true
	outcome = ""
	camp = Camp.new()
	group.add_child(camp)
	camp.setup(m)
	craft = Woodcraft.new(self)
	sky = Weather.new()
	group.add_child(sky)
	sky.setup(m, camera)
	sky.set_vhs(vhs)
	sky.advance(0.0, 0.0, traveler)
	if m.aramis:
		lesson = FirstContact.new()
		group.add_child(lesson)
		lesson.setup(m)
		lesson.hit.connect(wounded)
		lesson.call_out.connect(sky.call_from)
		return
	timber = Timber.new()
	group.add_child(timber)
	timber.setup(m, land)
	people = Clans.new()
	group.add_child(people)
	people.setup(m, Human)
	people.hit.connect(wounded)
	people.notice.connect(say)
	victim = m.wound
	injured = Human.new()
	group.add_child(injured)
	injured.setup(0, 3, false)
	injured.position = m.at(victim, 0.07)
	injured.pose("hurt", 0.0)
	spear = camp.pivot(group, Vector3.ZERO)
	camp.rod(spear, Vector3.DOWN*0.24, Vector3.UP*1.63, 0.029, "a0714a")
	camp.rod(spear, Vector3.UP*1.61, Vector3.UP*1.91, 0.067, "9f9990", 0.0)
	spear.visible = false

func home() -> void:
	get_tree().paused = false
	sky.hush(false)
	mode = Mode.MENU
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hands.visible = false
	camera.fov = 54.0
	sky.advance(0.0, 0.79, traveler)
	hearth_view()
	hud.select_first()

func hearth_view() -> void:
	var approach := m.fire.direction_to(m.start)
	var side := approach.orthogonal()
	var perch := m.fire + approach*2.58 + side*(0.54 + sin(time*0.15)*0.13)
	var target := camp.flame.position + Vector3.UP*0.69
	camera.position = Vector3(perch.x, target.y+0.07+0.018*cos(time*0.18), perch.y)
	camera.look_at(target - Vector3(side.x, 0, side.y))

func face(point: Vector2) -> void:
	yaw = -traveler.direction_to(point).angle() - PI*0.5
	pitch = -0.1
	camera.rotation = Vector3(pitch, yaw, 0.0)
	camera.position = m.at(traveler, 1.62)

func start(fresh: bool) -> void:
	get_tree().paused = false
	if fresh or mode == Mode.MENU:
		new_valley(randi() if fresh else m.world_seed, true)
	else:
		reset_night()
	mode = Mode.CAPSULE
	camera.fov = 63.0
	sky.advance(0.0, 0.0, traveler)
	if not m.aramis:
		camp.flicker(0.0, false)
	face(m.fire)
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	update_prompt()

func suspend(value: bool) -> void:
	paused = value
	get_tree().paused = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED
	sky.hush(value)
	hud.select_first()

func say(text: String) -> void:
	words = text
	fade = 3.3

func wounded(damage: int) -> void:
	health = maxi(0, health - damage)
	pain = 0.55
	if health == 0:
		finish("Nie zdołałeś odeprzeć ataku." if m.aramis else "Nie doczekałeś świtu.")

func finish(reason: String) -> void:
	outcome = reason
	mode = Mode.END
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hands.visible = false
	hud.select_first()

func dawn() -> void:
	if not burning or not supplied:
		camp.flame.visible = burning
		camp.light.visible = burning
		finish("Żar wygasł w nocy." if not burning else "Zabrakło wody dla ludzi przy ogniu.")
		return
	mode = Mode.SUNRISE
	transition = 0.0
	hands.visible = false
	fade = 0.0

func direction() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))

func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	var key := event as InputEventKey
	if key and (not key.pressed or key.echo):
		return
	if key and key.keycode == KEY_V:
		toggle_vhs()
		return
	if key and key.keycode == KEY_ESCAPE and mode != Mode.MENU:
		if mode == Mode.END:
			new_valley(randi())
			home()
		else:
			suspend(not paused)
		return
	if paused or mode == Mode.MENU or mode == Mode.END:
		hud.handle(event)
		return
	if mode != Mode.CAPSULE and mode != Mode.CONTACT and mode != Mode.WALK:
		return
	if event is InputEventMouseMotion:
		var turn: Vector2 = event.screen_relative * (sensitivity * 0.0005)
		yaw -= turn.x
		pitch = clampf(pitch - turn.y, -1.32, 1.36)
	if key:
		if key.keycode == KEY_E:
			interact()
		elif mode == Mode.WALK and key.keycode in [KEY_C, KEY_R]:
			craft.work(key.keycode == KEY_R)
			update_prompt()
		elif key.keycode == KEY_F and mode == Mode.WALK and near(m.fire):
			dawn()
	if mode != Mode.CAPSULE and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and armed and attack <= 0.0:
			axe = mode == Mode.WALK and axe_target() >= 0
			attack = 0.61

func toggle_vhs() -> void:
	vhs = not vhs
	sky.set_vhs(vhs)

func axe_target() -> int:
	var index := timber.target(traveler, direction(), pitch)
	if index < 0:
		return -1
	var tree: Dictionary = land.trees[index]
	var distance := traveler.distance_to(Vector2(tree.position.x,tree.position.z))
	return -1 if people.spear_target(traveler, direction(), distance) else index

func near(p: Vector2) -> bool:
	return traveler.distance_squared_to(p) < RANGE*RANGE

func update_prompt() -> void:
	focus = ""
	prompt = ""
	if mode == Mode.CAPSULE:
		prompt = "Uruchom kapsułę"
		return
	if mode != Mode.WALK:
		return
	if carrying:
		focus = "save" if near(m.fire) else "drop"
		prompt = "Przekaż rannego przy ogniu" if focus == "save" else "Odłóż rannego"
	elif near(m.fire) and craft.wood > 0 and not burning:
		focus = "stoke"
		prompt = "Podłóż drewno"
	elif near(m.fire) and filled:
		focus = "pour"
		prompt = "Napełnij oba naczynia"
	elif not saved and near(victim) and (armed or not near(dropped) or traveler.distance_to(victim) <= traveler.distance_to(dropped)):
		focus = "lift"
		prompt = "Podnieś rannego" + (" i odłóż włócznię" if armed else "")
	elif not armed and near(dropped):
		focus = "retrieve"
		prompt = "Zabierz włócznię"
	elif not filled and not supplied and near(m.ford):
		focus = "fill"
		prompt = "Nabierz wody do bukłaka"
	elif timber.nearby(traveler):
		focus = "timber"
		prompt = "Zbierz drewno z pnia"
	else:
		for spot in camp.branches:
			if near(spot):
				bundle = spot
				focus = "wood"
				prompt = "Zabierz suche gałęzie i korę"
				return
		for i in m.camps.size():
			if camp.dishes[i].visible and traveler.distance_to(camp.food[i]) < 1.45:
				prompt = "Ukradnij jedzenie  ·  " + m.CLANS[i]
				focus = "steal"
				focus_clan = i
				return

func interact() -> void:
	if mode == Mode.CAPSULE:
		mode = Mode.SHIFT
		transition = 0.0
		camp.pod.wake()
		return
	update_prompt()
	match focus:
		"save", "drop":
			carrying = false
			if focus == "save":
				saved = true
				victim = m.fire + m.fire.direction_to(m.camps[0])*2.9
				people.help_fire()
				say("Ktoś odsunął włócznię. Pozwolili ci podejść.")
			else:
				victim = traveler + direction()*0.9 if m.walkable(traveler + direction()*0.9) else traveler
				say("Nadal oddycha.")
			injured.position = m.at(victim, 0.07)
			injured.visible = true
		"stoke":
			burning = true
			craft.wood -= 1
			camp.flame.scale *= 1.22
			people.help_fire()
			say("Ten ślad w ochrze… to moja dłoń.")
		"pour":
			supplied = true
			filled = false
			say("Wystarczy dla całej szóstki.")
		"wood":
			camp.branches[bundle].queue_free()
			camp.branches.erase(bundle)
			craft.harvest()
		"timber":
			timber.take(traveler)
			craft.harvest()
		"fill":
			filled = true
			say("Bukłak pełny. Na drugim brzegu widać krew.")
		"lift":
			if armed:
				armed = false
				dropped = traveler
				spear.position = m.at(dropped)
				spear.visible = true
				attack = 0.0
			carrying = true
			injured.visible = false
			say("Masz zajęte obie ręce. Wróć przez bród.")
		"retrieve":
			armed = true
			spear.visible = false
		"steal":
			camp.dishes[focus_clan].visible = false
			health = mini(100, health+28)
			people.theft(focus_clan)
	update_prompt()

func walk(dt: float) -> void:
	var motion := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_down", "ui_up"))
	motion += Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_W))-int(Input.is_physical_key_pressed(KEY_S)))
	var step := (direction() * motion.y - direction().orthogonal() * motion.x).normalized()
	var speed := 2.65 if carrying else (6.3 if Input.is_key_pressed(KEY_SHIFT) else 4.0)
	var offset := step * dt * speed
	if not motion.is_zero_approx():
		for d in [offset, Vector2(offset.x, 0), Vector2(0, offset.y)]:
			var next: Vector2 = traveler + d
			if d == Vector2.ZERO or not m.walkable(next):
				continue
			var clear := lesson.clear_step(next) if m.aramis else timber.clear_step(traveler, next)
			if clear:
				traveler = next
				gait += d.length() * 2.66
				break
	if attack > 0.0:
		if attack > 0.45 and attack - dt <= 0.45:
			if m.aramis:
				lesson.strike(traveler, direction(), pitch)
			elif axe:
				var index := axe_target()
				if index >= 0:
					say(timber.chop(traveler, index))
			else:
				people.strike(traveler, direction())
		attack -= dt
	var bob := sin(gait)
	camera.position = m.at(traveler, (1.51 if carrying else 1.65) + bob*0.027)
	camera.rotation = Vector3(pitch, yaw, bob*0.006)
	hands.tool(not m.aramis and (axe if attack > 0 else axe_target() >= 0))
	hands.sway(bob, maxf(0.0, 1.0-absf(attack - 0.45)*5.5), carrying, armed)

func arrive() -> void:
	mode = Mode.CONTACT if m.aramis else Mode.WALK
	time = 0.0
	transition = 0.0
	hands.visible = true
	face(m.fire)
	pitch = 0.0
	camera.rotation.x = pitch
	if not m.aramis:
		say("Nie znam tych ludzi. Oni już mnie widzą.")
	update_prompt()

func _physics_process(_dt: float) -> void:
	if mode == Mode.WALK and not paused and timber.hit_by_trunk(traveler):
		wounded(38)

func _process(delta: float) -> void:
	hud.queue_redraw()
	if paused or mode == Mode.END:
		return
	var dt := minf(delta, 0.1)
	if mode == Mode.MENU:
		time += dt
		hearth_view()
		camp.flicker(time, true)
		sky.advance(dt, 0.79, traveler)
		return
	if mode == Mode.CAPSULE:
		camera.rotation = Vector3(pitch, yaw, 0)
		return
	if mode == Mode.CROSSING:
		transition += dt
		if m.aramis and transition >= 0.85:
			var elapsed := transition
			new_valley(m.world_seed)
			transition = elapsed
			camp.pod.advance(camp.pod.OPEN)
			face(m.fire)
		if transition >= 3.2:
			arrive()
		return
	if mode == Mode.SHIFT or mode == Mode.SUNRISE:
		transition = camp.pod.elapsed(transition + delta) if mode == Mode.SHIFT else transition + dt
		if mode == Mode.SHIFT:
			camp.pod.advance(transition)
			var sit := smoothstep(0.55, 3.8, transition)
			var blink := smoothstep(0.0, 0.55, transition)
			camera.position.y = camp.pod.position.y + lerpf(1.62, 1.05, blink * (1.0 - sit))
			camera.rotation = Vector3(lerpf(pitch, -0.49 * (1.0 - sit) + 0.06 * sin(sit * PI), blink),
					lerp_angle(yaw, camp.pod.rotation.y, blink), -0.11 * blink * (1.0 - sit))
			camera.fov = 63.0 + 14.0 * sit
			if transition >= camp.pod.OPEN:
				arrive()
		elif transition >= 1.24:
			camp.second.visible = saved
			camera.position = camp.fire_screen
			camera.look_at(camp.token.to_global(Vector3(0, 1.03, 0)))
			people.visible = false
			injured.visible = false
			camp.flame.visible = false
			camp.light.visible = false
			sky.advance(dt, 0.0, m.fire)
			if transition >= 3.5:
				finish("")
		return
	time += dt
	fade = maxf(0, fade-dt)
	pain = maxf(0, pain-dt)
	walk(dt)
	if mode == Mode.CONTACT:
		sky.advance(dt, 0.0, traveler)
		if lesson.advance(dt, traveler):
			mode = Mode.CROSSING
			transition = 0.0
			hands.visible = false
		return
	people.advance(dt, traveler)
	if mode == Mode.WALK:
		craft.observe()
	update_prompt()
	injured.pose("hurt", time)
	camp.flicker(time, burning)
	sky.advance(dt, minf(time / NIGHT, 1.0), traveler)
	if time >= NIGHT and mode == Mode.WALK:
		dawn()
