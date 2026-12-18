extends SceneTree

const Game := preload("res://main.tscn")
const Valley := preload("res://game/valley.gd")
var game
var failures := 0
var shots := false

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	for pressed in [true, false]:
		e.pressed = pressed
		root.push_input(e)

func start_swing() -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	for pressed in [true, false]:
		e.pressed = pressed
		root.push_input(e)

func swing() -> void:
	start_swing()
	for i in 7:
		game._process(0.1)

func shot(label: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png("res://.ai/"+label+".png") == OK, label)
	await process_frame

func open_hatch() -> void:
	key(KEY_ENTER)
	check(game.mode == game.Mode.CAPSULE, "Start from menu")
	key(KEY_E)
	for i in 36:
		game._process(0.125)
	var expected = game.Mode.CONTACT if game.m.aramis else game.Mode.WALK
	check(game.mode == expected, "Hatch opens in 4.5 seconds at 8 FPS")

func arrive() -> void:
	open_hatch()
	if game.m.aramis:
		first_contact()

func until_action(action: String) -> void:
	for i in 80:
		if game.mode != game.Mode.CONTACT or game.lesson.action == action:
			break
		game._process(0.1)
	check(game.mode == game.Mode.CONTACT and game.lesson.action == action, "Expected " + action)

func first_contact() -> void:
	var value: int = game.m.world_seed
	var m = game.m
	check(m.aramis and game.camp.dishes.is_empty() and not is_instance_valid(game.people), "No hunters or camps at Aramis")
	walk_to(m.start.move_toward(m.perch, 2.8))
	key(KEY_E)
	key(KEY_F)
	key(KEY_C)
	key(KEY_R)
	check(not game.craft.wind and not game.craft.mark, "No Galilee construction at Aramis")
	swing()
	until_action("rise")
	check(absf(game.lesson.actor.position.y - m.floor_height) < 0.01 and not game.craft.wood, "Climb down before engaging, no axe harvest")
	until_action("coil")
	key(KEY_ESCAPE)
	var frozen: float = game.lesson.phase
	game._process(1.0)
	check(game.paused and game.lesson.phase == frozen, "Pause freezes attack windup")
	key(KEY_ESCAPE)
	Input.action_press("ui_right")
	for i in 3:
		game._process(0.1)
	Input.action_release("ui_right")
	until_action("recover")
	check(game.health == 100, "Sidestep evades the committed swipe")
	swing()
	check(game.lesson.action == "recover", "Thrust past shoulder must miss")
	game.face(game.lesson.point)
	game.pitch = -0.48
	swing()
	until_action("flee")
	for i in 20:
		if game.mode == game.Mode.CROSSING:
			break
		game._process(0.1)
	check(game.mode == game.Mode.CROSSING, "Repelled attacker flees before crossing")
	key(KEY_ESCAPE)
	game._process(1.0)
	check(game.paused and game.m == m, "Pause stops second jump")
	key(KEY_ESCAPE)
	for i in 33:
		game._process(0.1)
	check(game.mode == game.Mode.WALK and not game.m.aramis and game.m.world_seed == value, "Arrive in same expedition, Galilee")
	check(game.traveler == game.m.start and game.armed and game.health == 100 and not game.craft.wood, "Clean arrival at open hatch")

func lose_contact() -> void:
	open_hatch()
	var value: int = game.m.world_seed
	for i in 30:
		game._process(0.1)
	check(game.lesson.actor.position.y > game.m.floor_height + 2.0 and game.health == 100, "Attacker waits on branch while player is inside capsule")
	var clearing: Vector2 = game.m.start.move_toward(game.m.perch, 2.8)
	walk_to(clearing)
	until_action("coil")
	walk_to(game.m.start)
	game.face(game.lesson.point)
	game.pitch = -0.36
	for i in 5:
		swing()
	check(game.health == 100 and game.lesson.point.distance_to(game.traveler) > 2.8, "Retreat breaks combat and clears the hatch")
	walk_to(clearing)
	until_action("coil")
	game.face(game.lesson.point)
	Input.action_press("ui_up")
	for i in 10:
		game._process(1.0 / 120)
	Input.action_release("ui_up")
	for i in 220:
		game._process(1.0 / 120)
	check(game.health == 75, "Failed dodge costs one hit")
	var before: Vector2 = game.traveler
	Input.action_press("ui_down")
	game._process(1.0 / 120)
	Input.action_release("ui_down")
	check(game.traveler.distance_to(game.lesson.point) > before.distance_to(game.lesson.point), "Close lunge allows an immediate step back at 120 FPS")
	for i in 160:
		game._process(0.1)
	check(game.mode == game.Mode.END and game.health == 0, "Inaction cannot clear tutorial")
	open_hatch()
	check(game.m.aramis and game.m.world_seed == value and game.health == 100, "Retry after defeat starts at the same tree")
	first_contact()

func walk_to(p: Vector2, margin := 0.34) -> void:
	game.face(p)
	Input.action_press("ui_up")
	for i in 300:
		if game.traveler.distance_to(p) < margin:
			break
		game._process(0.075)
	Input.action_release("ui_up")
	check(game.traveler.distance_to(p) < margin, "Blocked on seed %d: %s to %s" % [game.m.world_seed, game.traveler, p])

func seeds() -> Array:
	var found := {}
	var counts := [0,0,0]
	for n in 360:
		var m := Valley.new(n)
		counts[m.shape] += 1
		if not found.has(m.shape):
			found[m.shape] = n
		check(m.trail == Valley.new(n).trail, "Different roads on replay")
		var grove := Valley.new(n, true)
		var front := grove.start.direction_to(grove.perch)
		check(not grove.walkable(grove.perch), "Fig trunk must block travel")
		for lane: float in [-1.4, 0.0, 1.4]:
			var p := grove.start + 3.0 * front + lane * front.orthogonal()
			check(grove.walkable(p) and is_equal_approx(grove.height_at(p),grove.floor_height), "Clear sidestep near fig: %d" % n)
		for i in range(1, m.trail.size()):
			var a := m.trail[i-1]
			var b := m.trail[i]
			for k in 45:
				check(m.walkable(a.lerp(b,k/44.0)), "No crossing: %d" % n)
	check(counts[0] > counts[1] and counts[1] > counts[2] and counts[2] > 30, "Valley weights")
	print("360 deterministic valleys, river profiles: ", counts)
	return found.values()

func chop_tree() -> void:
	var index := -1
	var best := INF
	var foot: Vector2
	for i in game.land.trees.size():
		var tree: Dictionary = game.land.trees[i]
		var p := Vector2(tree.position.x,tree.position.z)
		if p.distance_to(game.m.start) >= best:
			continue
		var observer: Vector2 = p.move_toward(game.m.start,1.67)
		if game.m.walkable(observer) and game.timber.target(observer,observer.direction_to(p),-0.36) == i:
			best = p.distance_to(game.m.start)
			index = i
			foot = p
			game.traveler = observer
	check(index != -1 and not game.m.walkable(foot), "No solid standing tree")
	if index == -1:
		return
	game.face(foot)
	game.pitch = -1.32
	check(game.axe_target() == -1, "Looking at ground should not chop")
	game.pitch = -0.36
	var guard = game.people.guards[0]
	var post: Vector2 = guard.point
	guard.point = game.traveler.lerp(foot,0.5)
	check(game.axe_target() == -1, "Spear should reach nearer guard first")
	guard.point = post
	var obstruction: Vector2 = game.traveler.lerp(foot,0.5)
	game.m.block(obstruction,0.16)
	check(game.axe_target() == -1, "No axe through an intervening rock")
	game.m.unblock(obstruction,0.16)
	game._process(0.03)
	await shot("axe")
	swing()
	check(game.craft.wood == 0 and not game.land.trees[index].detached and game.timber.has_cuts(), "First hit must not give wood or fell a tree")
	for i in 7:
		if game.land.trees[index].detached:
			break
		swing()
	check(game.land.trees[index].detached and game.m.walkable(foot), "Axe should release trunk")
	if game.timber.logs.is_empty():
		check(false, "Missing physical log")
		return
	var body: RigidBody3D = game.timber.logs[0]
	check(not game.timber.nearby(foot), "Cannot collect falling timber")
	for i in 30:
		await physics_frame
	check(body.basis.y.y > 0.9 and body.basis.y.y < 1.0 and body.has_meta("hinge"), "The tree must lean on its stump before the fall")
	key(KEY_ESCAPE)
	var frozen := body.transform
	var clock: float = game.time
	for i in 6:
		await physics_frame
	check(game.paused and is_equal_approx(game.time, clock) and body.transform.is_equal_approx(frozen), "Pause must stop gravity and time")
	key(KEY_ESCAPE)
	var falling := false
	var struck := false
	var danger: Vector2 = foot + game.direction()*3.5
	for i in 420:
		await physics_frame
		if not falling and body.basis.y.y < 0.74:
			falling = true
			await shot("fall")
		if game.timber.hit_by_trunk(danger):
			check(not struck, "One hit per falling trunk")
			struck = true
		if falling and body.sleeping:
			break
	check(struck, "A person in the path is hit by the falling tree")
	var point := Vector2(body.position.x, body.position.z)
	var shape: CapsuleShape3D = body.get_child(0).shape
	var span := body.basis.y * (shape.height * 0.5 - shape.radius)
	var clearance := INF
	for k in range(-8, 9):
		var sample := body.position + span * (k / 8.0)
		clearance = minf(clearance, sample.y - game.m.height_at(Vector2(sample.x, sample.z)) - shape.radius)
	check(falling and body.sleeping and absf(body.basis.y.y) < 0.5 and absf(clearance) < 0.05, "Gravity, hinge and ground collision: %s" % body.transform)
	check((point-foot).dot(game.direction()) > 0.5, "Fell away from the cutter")
	game.traveler = point + game.direction().orthogonal()*1.25
	check(not game.timber.clear_step(game.traveler,point), "Cannot walk through log")
	check(game.timber.clear_step(point,game.traveler), "Can get out from underneath log")
	game.face(point)
	game.pitch = -0.76
	game._process(0.03)
	await shot("wood")
	key(KEY_E)
	key(KEY_E)
	check(game.craft.wood == 1 and game.craft.bark == 1 and game.timber.logs.is_empty(), "One harvest per felled tree")
	await shelter()
	key(KEY_F)
	check(game.mode == game.Mode.END and game.outcome.contains("wody"), "No water failure")
	key(KEY_R)
	check(game.craft.wind.stage == 2, "Cannot dismantle after night ends")
	var value: int = game.m.world_seed
	arrive()
	check(game.m.world_seed == value and not game.land.trees[index].detached and not game.m.walkable(foot) and not game.timber.has_cuts(), "Retry restores tree, collision and seed")
	check(game.camp.branches.size() == 2 and not game.craft.bark and not game.craft.wind.stage and not game.craft.read_wind, "Retry restores both branches and resets windbreak")
	game.traveler = game.craft.mark.site
	key(KEY_C)
	check(not game.craft.mark.built and not game.craft.bark and game.words.contains("kory"), "A stone without bark stays on the shore")
	game.traveler = game.m.start
	for spot in game.camp.branches.keys():
		walk_to(spot)
		key(KEY_E)
	var hearth: Vector2 = game.m.fire + game.m.start.direction_to(game.m.fire).orthogonal() * 1.65
	walk_to(hearth)
	key(KEY_C)
	key(KEY_C)
	walk_to(game.m.fire.move_toward(game.m.trail[2], 4.5))
	check(not game.burning and game.craft.read_wind, "Even embers reveal the wind before the fire is fed")

func shelter() -> void:
	var m = game.m
	var work: Vector2 = m.fire.move_toward(m.start, 1.94)
	game.traveler = work
	key(KEY_C)
	var craft = game.craft
	check(craft.wood == 1 and not craft.wind.stage, "One log cannot pay for two poles")
	var spare: Vector2 = game.camp.branches.keys()[0]
	walk_to(spare)
	key(KEY_E)
	key(KEY_E)
	check(craft.wood == 2 and craft.bark == 2, "A dry bundle can only be taken once")
	walk_to(work)
	await shot("opal")
	check(craft.hint().contains("cały opał"), "Warn before spending the last fuel")
	key(KEY_ESCAPE)
	key(KEY_C)
	key(KEY_ESCAPE)
	check(not craft.wind.stage, "Pause blocks construction")
	start_swing()
	key(KEY_C)
	check(game.attack > 0 and not craft.wind.stage, "Hands busy during a strike")
	for i in 7:
		game._process(0.1)
	key(KEY_C)
	check(craft.wind.stage == 1 and not craft.wood and craft.bark == 1, "Windbreak consumes two poles and bark")
	key(KEY_R)
	key(KEY_R)
	check(not craft.wind.stage and craft.wood == 2 and craft.bark == 2, "No material duplication on dismantling")
	key(KEY_E)
	check(game.burning and craft.wood == 1, "Recovered wood feeds fire")
	walk_to(m.branch)
	key(KEY_E)
	check(craft.wood == 2 and craft.bark == 3, "Gather branches after lighting the fire")
	walk_to(work)
	game.face(m.fire.lerp(craft.wind.center, 0.4))
	game.pitch = -0.16
	key(KEY_C)
	game._process(0.05)
	await shot("dym")
	key(KEY_C)
	key(KEY_C)
	check(craft.wind.stage == 1, "Rotation is reversible")
	key(KEY_C)
	game._process(0.05)
	check(craft.wind.stage == 2 and not craft.wood and craft.bark == 2 and not craft.read_wind, "Free rotation, no learning by spamming")
	await shot("oslona")
	var side: Vector2 = m.fire + m.start.direction_to(m.fire).orthogonal() * 1.65
	walk_to(side)
	walk_to(m.fire.move_toward(m.trail[2], 4.5))
	check(craft.read_wind and game.words.contains("dymu"), "Read the wind on the outbound path")
	walk_to(side)

func mark_ford() -> void:
	var craft = game.craft
	check(not craft.mark.built and not craft.knows_ford and game.m.height_at(craft.mark.center) > 0, "Dry stone, no knowledge on a fresh route")
	walk_to(craft.mark.site)
	walk_to(craft.mark.center)
	key(KEY_C)
	check(not craft.mark.built and craft.bark == 1 and game.words.contains("cofnąć"), "No sign inside the player")
	walk_to(craft.mark.site)
	key(KEY_C)
	key(KEY_C)
	check(craft.mark.built and craft.bark == 0 and not craft.knows_ford, "Mark costs one bark, not a lesson yet")
	check(not game.m.walkable(craft.mark.center) and game.m.walkable(craft.mark.site), "Sign blocks only its footprint")
	key(KEY_R)
	key(KEY_R)
	check(not craft.mark.built and craft.bark == 1 and not craft.returning and game.m.walkable(craft.mark.center), "Recover bark and free the footprint only once")
	key(KEY_C)

func journey(value: int, rescue: bool, capture: bool) -> void:
	game.new_valley(value)
	game.home()
	if capture:
		await shot("menu")
		key(KEY_DOWN)
		key(KEY_ENTER)
		check(game.hud.page == game.hud.Page.GEAR and game.mode == game.Mode.MENU, "Field guide opens without starting")
		await shot("help")
		key(KEY_ESCAPE)
		key(KEY_DOWN)
		key(KEY_ENTER)
		key(KEY_LEFT)
		check(is_equal_approx(AudioServer.get_bus_volume_linear(0),0.9), "Change sound level in settings")
		key(KEY_RIGHT)
		key(KEY_DOWN)
		key(KEY_LEFT)
		key(KEY_DOWN)
		key(KEY_RIGHT)
		check(game.sensitivity == 4 and not game.vhs, "Mouse sensitivity and film setting")
		await shot("settings")
		key(KEY_ENTER)
		key(KEY_UP)
		key(KEY_RIGHT)
		key(KEY_ESCAPE)
		key(KEY_UP)
		key(KEY_UP)
		key(KEY_ENTER)
		check(game.mode == game.Mode.CAPSULE and game.vhs and game.sensitivity == 5, "Start from settings and restore framing")
		await shot("capsule")
		key(KEY_E)
		for i in 22:
			game._process(0.1)
		await shot("pressure")
		key(KEY_ESCAPE)
		var stop: float = game.transition
		var sound: AudioStreamPlayer = game.camp.pod._hatch
		game._process(5.0)
		check(paused and game.transition == stop, "Pause freezes hatch")
		check(sound.stream_paused, "Pressure release continues while paused")
		key(KEY_ESCAPE)
		game._process(0.1)
		check(not sound.stream_paused and is_equal_approx(game.transition, stop + 0.1), "Hatch jumps on resume")
		for i in 12:
			game._process(0.1)
		await shot("opening")
		check(game.mode == game.Mode.SHIFT and game.traveler == game.m.start, "Still inside while doors slide")
		for i in 12:
			game._process(0.1)
		check(game.mode == game.Mode.CONTACT, "Arrival after visiting guide and settings")
		var forward: Vector2 = game.m.start.direction_to(game.m.fire)
		check(game.direction().dot(forward) > 0.999, "Hatch faces camp")
		check(not game.m.walkable(game.m.start - forward) and not game.m.walkable(game.m.start + forward.orthogonal()), "Pod back and sides are solid")
		Input.action_press("ui_up")
		for i in 6:
			game._process(0.1)
		Input.action_release("ui_up")
		check(game.traveler.distance_to(game.m.start) > 2.3, "Walk through the open hatch")
		Input.action_press("ui_down")
		for i in 6:
			game._process(0.1)
		Input.action_release("ui_down")
		check(game.traveler.distance_to(game.m.start) < 0.01, "Walk back inside")
		first_contact()
	else:
		arrive()
	var m = game.m
	if capture:
		await shot("arrival")
	walk_to(m.branch)
	key(KEY_E)
	check(game.craft.wood == 1, "Branches near path")
	var hearth: Vector2 = m.fire + m.start.direction_to(m.fire).orthogonal()*1.62
	walk_to(hearth)
	game.face(m.fire)
	game.pitch = -0.38
	key(KEY_E)
	check(game.burning and not game.craft.wood, "Light the fire")
	if capture:
		await shot("fire")
	walk_to(m.trail[2])
	game.face(m.ford)
	if capture:
		await shot("ford")
	mark_ford()
	if not rescue:
		key(KEY_R)
	walk_to(m.ford)
	key(KEY_C)
	key(KEY_E)
	check(game.filled and game.craft.mark.built == rescue and not game.craft.knows_ford, "Water from crossing, no construction in the river")
	if rescue:
		walk_to(m.trail[4])
		check(game.craft.returning and not game.craft.knows_ford, "Reach the far bank before reading the mark")
		if capture:
			game.face(game.craft.mark.center)
			game.pitch = -0.09
			game._process(0.05)
			await shot("drugi-brzeg")
		walk_to(m.wound, 1.65)
		game.pitch = -0.62
		if capture:
			await shot("hunter")
		key(KEY_E)
		check(not game.armed and game.carrying and game.spear.visible, "Set spear aside")
		game.face(m.trail[4])
		key(KEY_E)
		key(KEY_E)
		check(game.armed and not game.carrying, "Reclaim spear after putting hunter down")
		key(KEY_E)
		check(game.carrying and not game.armed, "Can carry hunter again")
		walk_to(m.trail[4])
		walk_to(m.ford)
		game.face(game.craft.mark.center)
		game.pitch = -0.13
		game._process(0.05)
		await shot("znak" if capture else "znak-rozlewisko")
		walk_to(game.craft.mark.site)
		key(KEY_R)
		check(game.craft.mark.built and game.craft.knows_ford and game.carrying, "Use but cannot remove the sign with occupied hands")
		if capture:
			await shot("powrot")
	walk_to(m.trail[2])
	walk_to(hearth)
	if rescue:
		key(KEY_E)
		check(game.saved and not game.carrying, "Handover")
	key(KEY_E)
	check(game.supplied and not game.filled, "Fill both pots")
	if capture:
		game.time = game.NIGHT*0.91
		game.face(m.fire)
		game.pitch = -0.47
		game._process(0.05)
		await shot("moonlight")
	key(KEY_F)
	for step in 38:
		game._process(0.1)
	check(game.mode == game.Mode.END and not game.outcome and game.camp.second.visible == rescue, "Epilogue reflects rescue")
	if capture:
		await shot("dawn")
	print(m.RIVERS[m.shape]," | seed ",value," | rescue ",rescue," | health ",game.health)

func run() -> void:
	shots = OS.get_cmdline_user_args().has("--shots")
	if shots:
		DisplayServer.window_set_input_event_callback(Callable())
	var cases := seeds()
	game = Game.instantiate()
	root.add_child(game)
	await process_frame
	for i in cases.size():
		await journey(cases[i],i != 1,i == 0)
	var previous: int = game.m.world_seed
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(game.mode == game.Mode.CAPSULE and game.m.world_seed != previous, "New expedition rerolls terrain")
	previous = game.m.world_seed
	key(KEY_ESCAPE)
	key(KEY_DOWN)
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(game.mode == game.Mode.MENU and not paused, "Back to title from paused capsule")
	arrive()
	check(game.m.world_seed != previous, "New expedition from title after pause must reroll")
	game.new_valley(cases[0])
	game.home()
	lose_contact()
	game.time = game.NIGHT-0.01
	game._process(0.08)
	check(game.mode == game.Mode.END and game.outcome.contains("Żar"), "No fire failure")
	arrive()
	key(KEY_V)
	check(not game.vhs, "VHS switch")
	game.wounded(100)
	check(game.mode == game.Mode.END and game.health == 0, "Death")
	arrive()
	check(game.health == 100 and not game.m.aramis and not game.saved and not game.craft.wood, "Clean restart in Galilee after death there")
	await chop_tree()
	game.queue_free()
	await game.tree_exited
	var teardown := Time.get_ticks_usec()
	while Time.get_ticks_usec() - teardown <= ceili(AudioServer.get_time_since_last_mix() * 1000000):
		await process_frame
	await process_frame
	print("Playthrough failures: ", failures)
	quit(1 if failures else 0)
