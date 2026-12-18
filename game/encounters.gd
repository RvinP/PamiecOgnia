extends Node3D

signal hit(damage: int)
signal notice(text: String)

const WARNINGS := [
	"Żar • Strażnik zastępuje ci drogę do ognia.",
	"Bród • Rybak osłania sieci i odpędza cię gestem.",
	"Krzemień • Grot włóczni zagradza przejście.",
	"Echo • Ktoś w milczeniu śledzi każdy twój ruch.",
	"Czerwony Ślad • Nie pozwolą ci przerwać obrzędu.",
	"Ostatni Stół • Dodatkowa misa była przynętą. Biegnij!"
]
const STEERING := [0.0, 0.65, -0.65, 1.2, -1.2, 1.65, -1.65]
const IMPACT := 0.38

class Guard:
	var actor
	var clan: int
	var side: float
	var post: Vector2
	var point: Vector2
	var facing: Vector2
	var life := 3
	var action := "idle"
	var phase := 0.0
	var cooldown := 0.0

var valley
var guards: Array[Guard] = []
var warned: Array[bool] = []
var anger: Array[float] = []
var saved := false

func setup(m, human_script: Script) -> void:
	valley = m
	warned.resize(m.camps.size())
	anger.resize(m.camps.size())
	for clan in m.camps.size():
		var camp: Vector2 = m.camps[clan]
		var approach := camp.direction_to(m.fire if clan == 0 else m.ford)
		for i in (2 if clan == 5 else 1):
			var g := Guard.new()
			g.clan = clan
			g.side = 1.0 if i == 0 else -1.0
			g.facing = approach.rotated(-g.side * 0.95) if clan == 5 else approach
			g.post = _post(camp, g.facing)
			g.point = g.post
			g.phase = guards.size() * 1.37
			g.actor = human_script.new()
			add_child(g.actor)
			g.actor.setup(clan, guards.size())
			g.actor.position = m.at(g.point)
			g.actor.rotation.y = atan2(-g.facing.x, -g.facing.y)
			g.actor.pose(g.action, g.phase)
			guards.append(g)

func _post(camp: Vector2, facing: Vector2) -> Vector2:
	for radius in [2.4, 3.5, 1.3, 4.5]:
		for i in 16:
			var point: Vector2 = camp + facing.rotated(i * TAU / 16) * radius
			if valley.walkable(point) and _room(point):
				return point
	return camp

func _room(point: Vector2, moving: Guard = null) -> bool:
	for other in guards:
		if other != moving and other.life > 0 and other.point.distance_squared_to(point) < 1.0:
			return false
	return true

func guard_position(clan: int) -> Vector2:
	for g in guards:
		if g.clan == clan and g.life > 0:
			return g.point
	return guards[clan].point

func hunting(clan: int) -> bool:
	return clan != 4 and anger[clan] > 0.0

func help_fire() -> void:
	saved = true
	anger[0] = 0.0

func theft(clan: int) -> void:
	_provoke(clan, "Zauważyli kradzież!")

func _provoke(clan: int, reason: String) -> void:
	for g in guards:
		if g.clan == clan and g.life > 0:
			if anger[clan] <= 0.0:
				notice.emit("%s • %s" % [valley.CLANS[clan], reason])
			anger[clan] = 16.0
			warned[clan] = true
			return
	anger[clan] = 0.0

func _clear(a: Vector2, b: Vector2) -> bool:
	var steps := ceili(a.distance_to(b) / 0.15)
	for i in range(1, steps):
		if not valley.walkable(a.lerp(b, float(i) / steps)):
			return false
	return true

func spear_target(origin: Vector2, direction: Vector2, reach := 2.8) -> Guard:
	var target: Guard
	var nearest := reach * reach
	for g in guards:
		var delta := g.point - origin
		if g.life <= 0 or delta.length_squared() > nearest:
			continue
		if delta.dot(direction) > 0.0 and absf(delta.cross(direction)) <= 0.46 and _clear(origin, g.point):
			target = g
			nearest = delta.length_squared()
	return target

func strike(origin: Vector2, direction: Vector2) -> bool:
	var target := spear_target(origin, direction)
	if not target:
		return false
	target.life -= 1
	_provoke(target.clan, "Odpowiadają na cios!")
	if target.life == 0:
		target.action = "fall"
		target.phase = 0.0
		target.actor.pose("fall", 0.0)
	return true

func advance(dt: float, player: Vector2) -> void:
	while dt > 0.0:
		var step := minf(0.1, dt)
		for clan in anger.size():
			var distance := player.distance_to(valley.camps[clan])
			if distance > 17.0:
				warned[clan] = false
			anger[clan] = 0.0 if distance > 26.0 else maxf(0.0, anger[clan] - step)
		for g in guards:
			if g.action == "dead":
				continue
			if g.life > 0:
				_update(g, step, player)
			else:
				g.phase += step
				if g.phase >= 1.2:
					g.action = "dead"
			g.actor.pose(g.action, g.phase, step)
		dt -= step

func _update(g: Guard, dt: float, player: Vector2) -> void:
	var clan := g.clan
	var camp: Vector2 = valley.camps[clan]
	var delta := player - g.point
	var distance := delta.length()
	var near_camp := player.distance_to(camp)
	var alert := near_camp <= 12.0 and distance <= 10.0 and not (clan == 0 and saved)
	if clan == 5:
		alert = near_camp <= 14.0 or player.distance_to(g.post) <= 14.0
	if alert and not warned[clan] and anger[clan] <= 0.0:
		warned[clan] = true
		notice.emit(WARNINGS[clan])
		if clan == 5:
			anger[clan] = 16.0
	var hostile := anger[clan] > 0.0
	var previous := g.phase
	g.phase += dt
	g.cooldown -= dt
	if hostile and g.action == "stab" and g.phase < 1.0:
		if previous < IMPACT and g.phase >= IMPACT and distance <= 2.15:
			if delta.dot(g.facing) >= distance * 0.7 and _clear(g.point, player):
				hit.emit(18 if clan == 5 else 14)
		return
	var goal := g.post
	var action := "idle"
	if hostile and distance <= 1.85 and _clear(g.point, player):
		goal = g.point
		action = "warn"
		if g.cooldown <= 0.0:
			g.cooldown = 1.7
			g.phase = 0.0
			action = "stab"
	elif hunting(clan):
		goal = player
		if clan == 5:
			goal += delta.normalized().orthogonal() * g.side * clampf((distance - 2.0) * 0.4, 0.0, 1.6)
	elif alert or hostile:
		action = "idle" if clan == 3 else "warn"
		match clan:
			0:
				goal = g.post.move_toward(player, clampf(g.post.distance_to(player) - 2.0, 0.0, 2.4))
			1:
				var bank := camp.direction_to(valley.ford).orthogonal()
				goal += bank * clampf((player - g.post).dot(bank), -1.2, 1.2)
			4:
				goal = camp.move_toward(player, 2.4)
	var look := delta if alert or hostile else camp.direction_to(g.post).rotated(0.3 * sin(g.phase * 0.63))
	if goal.distance_squared_to(g.point) > 0.01:
		var speed := 1.25
		if hunting(clan):
			speed = 3.65 if clan == 5 else 3.0
		var motion := _move(g, goal, speed * dt)
		if not motion.is_zero_approx():
			look = motion
			action = "chase" if hunting(clan) else "walk"
	if not look.is_zero_approx():
		var turn := g.facing.angle_to(look)
		g.facing = g.facing.rotated(turn if action == "stab" else clampf(turn, -dt * 6.0, dt * 6.0))
		g.actor.rotation.y = atan2(-g.facing.x, -g.facing.y)
	g.action = action

func _move(g: Guard, goal: Vector2, stride: float) -> Vector2:
	var step := (goal - g.point).limit_length(stride)
	for angle in STEERING:
		var motion := step.rotated(angle * g.side)
		var next := g.point + motion
		if valley.walkable(next) and _room(next, g):
			g.point = next
			g.actor.position = valley.at(next)
			return motion
	return Vector2.ZERO
