extends SceneTree

const Valley := preload("res://game/valley.gd")
const Encounters := preload("res://game/encounters.gd")

var damage := 0
var messages := 0
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, scenario: String) -> void:
	if not condition:
		push_error(scenario)
		failed = true

func _run() -> void:
	var human: Script = load("res://game/human.gd")
	if not human:
		quit(1)
		return
	for seed_value in [47, 313]:
		var m := Valley.new(seed_value)
		var watch := Encounters.new()
		root.add_child(watch)
		watch.setup(m, human)
		watch.hit.connect(func(amount: int): damage += amount)
		watch.notice.connect(func(_text: String): messages += 1)
		damage = 0
		for clan in 5:
			var post := watch.guard_position(clan)
			_check(m.walkable(post), "Guard spawned out of bounds")
			var visitor := post.move_toward(m.camps[clan], 1.3)
			watch.advance(0.1, visitor)
			var initial := messages
			watch.advance(1.7, visitor)
			_check(messages == initial, "Warning repeated without leaving")
			_check(not watch.hunting(clan) and damage == 0, "Peaceful visitor attacked")
			watch.advance(0.2, m.start)

		var hearth := watch.guard_position(0).move_toward(m.camps[0], 1.2)
		watch.theft(0)
		_check(watch.hunting(0), "Theft ignored")
		watch.advance(0.2, hearth)
		watch.help_fire()
		watch.advance(1.5, hearth)
		_check(not watch.hunting(0) and damage == 0, "Rescue did not defuse the attack")

		watch.theft(4)
		var outside := m.camps[4].move_toward(m.start, 9.0)
		watch.advance(2.0, outside)
		_check(not watch.hunting(4) and watch.guard_position(4).distance_to(m.camps[4]) < 3.0, "Rite abandoned")

		var echo := watch.guard_position(3)
		var attacker := echo.move_toward(m.camps[3], 1.4)
		var aim := attacker.direction_to(echo)
		_check(not watch.strike(attacker, -aim), "Backwards strike connected")
		_check(not watch.strike(echo - aim * 3.2, aim), "Spear reached too far")
		_check(watch.strike(attacker, aim) and watch.hunting(3), "No retaliation after first hit")
		watch.advance(0.3, attacker)
		_check(damage == 0, "Stab landed before impact")
		watch.advance(0.4, echo - aim * 3.2)
		_check(damage == 0, "Dodged stab landed")
		watch.advance(2.0, attacker)
		_check(damage > 0, "Retaliation did not inflict damage")
		for i in 2:
			_check(watch.strike(attacker, aim), "Follow-up strike missed")
		_check(not watch.hunting(3) and not watch.strike(attacker, aim), "Fallen guard still fighting")

		var flint := watch.guard_position(2)
		var thief := flint.move_toward(m.camps[2], 1.6)
		damage = 0
		watch.theft(2)
		watch.advance(0.2, thief)
		m.block(thief.lerp(flint, 0.5), 0.22)
		_check(not watch.strike(thief, thief.direction_to(flint)), "Strike crossed an obstacle")
		watch.advance(0.5, thief)
		_check(damage == 0, "Stab crossed an obstacle")

		var bait := m.camps[5] + Vector2.UP.rotated(m.angle) * 13.5
		var first := watch.guard_position(5)
		watch.advance(0.6, bait)
		_check(watch.hunting(5) and watch.guard_position(5).distance_to(bait) < first.distance_to(bait), "No ambush on approach")
		first = watch.guard_position(5)
		var fighter := first.move_toward(bait, 0.7)
		for i in 3:
			_check(watch.strike(fighter, fighter.direction_to(first)), "Hunter could not be struck")
		_check(watch.hunting(5) and watch.guard_position(5) != first, "Second hunter missing")
		watch.advance(3.0, fighter)
		_check(damage > 0, "Surviving hunter did not attack")
		var before := damage
		watch.advance(2.0, m.start)
		_check(not watch.hunting(5) and damage == before, "Hunters followed past the escape boundary")
		watch.free()
	quit(1 if failed else 0)
