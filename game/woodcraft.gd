extends RefCounted

const Windbreak := preload("res://game/windbreak.gd")
const FordMark := preload("res://game/ford_mark.gd")

var game
var wind: Windbreak
var mark: FordMark
var wood := 0
var bark := 0
var read_wind := false
var knows_ford := false
var returning := false
var _in_ford := false

func _init(expedition) -> void:
	game = expedition
	if game.m.aramis:
		return
	wind = Windbreak.new()
	game.camp.add_child(wind)
	wind.setup(game.m, game.camp.flame)
	mark = FordMark.new()
	game.camp.add_child(mark)
	mark.setup(game.m)

func harvest() -> void:
	wood += 1
	bark += 1
	game.say("Drewno na opał albo osłonę. Z kory zrobię znak przy brodzie.")

func _at_bank() -> bool:
	return game.near(mark.site) and game.m.height_at(game.traveler) >= 0.0

func hint() -> String:
	if not wind or game.carrying or game.attack > 0.0:
		return ""
	if game.near(game.m.fire):
		if wind.stage:
			return "C   Obróć osłonę      R   Rozbierz"
		var cost := "C   Osłona od wiatru   ·   2 drewna i 1 kora"
		if not game.burning and wood == 2:
			return cost + "   ·   zużyjesz cały opał"
		return cost
	if _at_bank():
		return "R   Rozbierz znak" if mark.built else "C   Oznacz bród   ·   1 kora i kamień z brzegu"
	return ""

func work(dismantle: bool) -> void:
	if not wind or game.carrying or game.attack > 0.0:
		return
	if game.near(game.m.fire):
		_shelter(dismantle)
	elif _at_bank():
		_marker(dismantle)

func _shelter(dismantle: bool) -> void:
	if dismantle:
		if wind.stage:
			wind.set_stage(0)
			wood += 2
			bark += 1
			game.say("Odzyskujesz obie żerdzie i korę.")
		return
	if wind.stage == 0:
		if wood < 2 or not bark:
			game.say("Zbierz gałęzie na drodze od kapsuły albo zetnij drzewo.")
			return
		wood -= 2
		bark -= 1
		wind.set_stage(1)
	else:
		wind.set_stage(3 - wind.stage)
	game.say("Dym idzie na ścieżkę. Trzeba obrócić osłonę." if wind.stage == 1 else "Dym skręca w bok. Sprawdzę drogę do rzeki.")

func _marker(dismantle: bool) -> void:
	if dismantle:
		if mark.built:
			mark.set_built(false)
			returning = false
			_in_ford = false
			bark += 1
			game.say("Kora wraca do torby. Kamień zostaje na brzegu.")
	elif not mark.built:
		if not bark:
			game.say("Potrzebuję kory. Zdejmę ją z gałęzi albo ze ściętego pnia.")
			return
		if game.traveler.distance_squared_to(mark.center) < 0.75 * 0.75:
			game.say("Stoję na kamieniu. Muszę się cofnąć o krok.")
			return
		bark -= 1
		mark.set_built(true)
		game.say("W drodze powrotnej wypatruj jasnego kamienia na korze.")

func observe() -> void:
	var m = game.m
	var here: Vector2 = game.traveler
	if not read_wind and wind.stage == 2:
		var path: Vector2 = m.fire.move_toward(m.trail[2], 4.5)
		if here.distance_squared_to(path) < 4.0:
			read_wind = true
			game.say("Na ścieżce ani śladu dymu. Tak trzeba ustawiać osłonę.")
	if not mark.built or knows_ford:
		return
	if not returning:
		var q: Vector2 = m.local(here)
		returning = q.y < m.river(q.x) - m.width(q.x)
	elif not _in_ford:
		_in_ford = game.near(m.ford)
	elif _at_bank():
		knows_ford = true
		returning = false
		game.say("Poznaję te kamienie. Trafię tędy nawet bez znaku.")
