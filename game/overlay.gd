extends Control

const BONE := Color("f6e8cd")
const EMBER := Color("ffbc72")
const ASH := Color("d0c8b7")
var game
var serif := SystemFont.new()
var plain := ThemeDB.fallback_font
var cursor := 0
var rows: Array[Rect2] = []
var options: Array[String] = []
var shade := GradientTexture2D.new()
var wordmark := preload("res://game/wordmark.gd").make()
enum Page { TITLE, GEAR, SETTINGS }
var page := Page.TITLE

func bind(node) -> void:
	game = node
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	serif.font_names = PackedStringArray(["Baskerville", "Georgia", "Times New Roman", "DejaVu Serif"])
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0.0,0.34,0.66,1.0])
	shade.gradient.colors = PackedColorArray([Color("04090bf2"), Color("080b0cd1"), Color("0d0e1000"), Color("03070a21")])
	shade.fill_to = Vector2.RIGHT

func select_first() -> void:
	page = Page.TITLE
	cursor = 0
	rows.clear()
	options.clear()
	if game.paused:
		options.assign(["Wróć do gry", "Powtórz tę dolinę", "Do menu", "Wyjdź"])
	elif game.mode == game.Mode.END:
		options.assign(["Powtórz tę dolinę", "Nowa wyprawa", "Do menu", "Wyjdź"])
	else:
		options.assign(["Nowa wyprawa", "Narzędzia i sterowanie", "Ustawienia", "Wyjdź"])

func back() -> void:
	var previous := page
	select_first()
	cursor = 1 if previous == Page.GEAR else 2

func adjust(step: int) -> void:
	match options[cursor]:
		"Głośność":
			game.volume = clampi(game.volume + step, 0, 10)
			AudioServer.set_bus_volume_linear(0, game.volume * 0.1)
		"Czułość myszy":
			game.sensitivity = clampi(game.sensitivity + step, 1, 10)
		"Ziarno VHS": game.toggle_vhs()

func handle(event: InputEvent) -> void:
	if event is InputEventMouse:
		for i in rows.size():
			if rows[i].has_point(event.position):
				cursor = i
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					if page == Page.SETTINGS and cursor < 3:
						adjust(-1 if event.position.x < rows[i].position.x + 337 else 1)
					else:
						choose()
				return
	if event is InputEventKey:
		match event.keycode:
			KEY_ESCAPE:
				if page != Page.TITLE:
					back()
			KEY_LEFT, KEY_A: adjust(-1)
			KEY_RIGHT, KEY_D: adjust(1)
			KEY_UP, KEY_W: cursor = wrapi(cursor-1, 0, options.size())
			KEY_DOWN, KEY_S: cursor = wrapi(cursor+1, 0, options.size())
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: choose()

func choose() -> void:
	match options[cursor]:
		"Narzędzia i sterowanie":
			page = Page.GEAR
			options.assign(["Wróć"])
			rows.clear()
			cursor = 0
		"Ustawienia":
			page = Page.SETTINGS
			options.assign(["Głośność", "Czułość myszy", "Ziarno VHS", "Wróć"])
			rows.clear()
			cursor = 0
		"Wróć": back()
		"Głośność", "Czułość myszy", "Ziarno VHS": adjust(1)
		"Wróć do gry": game.suspend(false)
		"Nowa wyprawa": game.start(game.mode != game.Mode.MENU)
		"Powtórz tę dolinę": game.start(false)
		"Do menu":
			game.new_valley(randi())
			game.home()
		"Wyjdź": get_tree().quit()

func text(value: String, p: Vector2, height: int, color := BONE, title := false, centered := false) -> void:
	var font := serif if title else plain
	if centered:
		p.x -= font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x/2
	draw_string_outline(font, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, 4, Color(0.02,0.01,0,0.52*color.a))
	draw_string(font, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)

func gear(origin: Vector2) -> void:
	text("Narzędzia", origin, 55, BONE, true)
	for i in 3:
		var pos := origin + Vector2(0,62+i*71)
		text(["Włócznia", "Siekiera", "Bukłak"][i], pos, 24, EMBER, true)
		text(["LPM   Pchnij. Niosąc rannego, zostawiasz broń.",
			"LPM   Celuj w pień. Gdy upadnie, zbierz drewno.",
			"E   Napełnij przy brodzie. Zanieś wodę do ognia."][i], pos+Vector2(0,26), 16)
	draw_line(origin+Vector2(0,272),origin+Vector2(401,272),Color(ASH,0.35),1)
	for i in 6:
		var pos := origin + Vector2(0,308+i*28)
		text(["WASD   /   Shift", "E", "C", "R", "F", "Esc"][i], pos, 16, ASH)
		text(["Ruch i bieg", "Użyj, podnieś lub odłóż", "Postaw znak lub ustaw osłonę",
			"Rozbierz i odzyskaj materiały", "Przeczekaj noc przy ogniu", "Pauza"][i],pos+Vector2(153,0),17)

func menu() -> void:
	draw_texture_rect(shade, Rect2(Vector2.ZERO,size), false)
	var x := size.x*0.082
	var top := (size.y-720.0)*0.5
	var first := top+404
	var hint := "↑  ↓    Wybierz        Enter    Zatwierdź"
	if game.paused or game.mode == game.Mode.END:
		var heading := "Dwie dłonie" if game.saved else "Jedna dłoń"
		var desc := "Obok twojej ktoś zostawił swoją." if game.saved else "Po rannym nie został nawet ślad."
		if game.paused:
			heading = "Pauza"
			desc = ("Aramis" if game.m.aramis else game.m.RIVERS[game.m.shape]) + "   /   " + str(game.m.world_seed)
		elif game.outcome:
			heading = "Pierwszy kontakt" if game.m.aramis else "Zimny popiół"
			desc = game.outcome
		text(heading, Vector2(x-3,top+233), 73, BONE, true)
		text(desc, Vector2(x,top+289), 18, ASH)
		first -= 30
	elif page == Page.GEAR:
		gear(Vector2(x,top+132))
		first = top+630
		hint = ""
	elif page == Page.SETTINGS:
		text("Ustawienia", Vector2(x-3,top+210), 59, BONE, true)
		first = top+312
		hint = "←  →    Zmień        Esc    Wróć"
	else:
		draw_texture_rect(wordmark, Rect2(x-5,top+77,419,222),false)
		text("P I E R W S Z A    N O C",Vector2(x+2,top+332),14,Color("d4ad7e"))
		draw_line(Vector2(x+185,top+327),Vector2(x+401,top+327),Color("bb8c5782"),1)
	rows.clear()
	for i in options.size():
		var pos := Vector2(x,first+i*53)
		var selected := cursor == i
		var tone := EMBER if selected else BONE
		var setting := page == Page.SETTINGS and i < 3
		rows.append(Rect2(pos-Vector2(10,35), Vector2(444 if setting else 305,50)))
		if selected:
			var p := pos + Vector2(26,-9)
			draw_line(p-Vector2(27,0),p,EMBER,1.3,true)
			draw_colored_polygon(PackedVector2Array([p+Vector2(0,-4),p+Vector2(9,0),p+Vector2(0,4),p-Vector2(4,0)]), EMBER)
		text(options[i], pos + Vector2(51,0), 27, tone, true)
		if setting:
			var value: String = [str(game.volume*10)+"%", str(game.sensitivity), "Wł." if game.vhs else "Wył."][i]
			text("‹",pos+Vector2(269,0),28,tone,true)
			text(value,pos+Vector2(327,-2),19,tone,false,true)
			text("›",pos+Vector2(375,0),28,tone,true)
	if hint:
		text(hint,Vector2(x,size.y-47),15,ASH)

func guide() -> void:
	var m = game.m
	var aim: Vector2 = m.fire
	var task := "Wróć do ognia"
	var here: Vector2 = game.traveler
	var q: Vector2 = m.local(here)
	if game.carrying:
		task = "Donieś rannego do ognia"
	elif not game.burning and not game.craft.wood:
		if game.craft.wind.stage:
			task = "Odzyskaj opał z osłony przy ogniu"
		elif not game.camp.branches.is_empty():
			for spot: Vector2 in game.camp.branches:
				aim = spot
				break
			task = "Zbierz gałęzie lub zetnij drzewo"
		else:
			task = "Zetnij drzewo na opał"
	elif not game.burning:
		task = "Podtrzymaj ogień"
	elif game.filled:
		task = "Zanieś wodę do ognia"
	elif not game.supplied:
		aim = m.ford
		task = "Nabierz wody przy brodzie"
	elif not game.saved:
		aim = game.victim
		task = "Opcjonalnie: pomóż rannemu"
	elif game.near(m.fire):
		task = "Przeczekaj noc przy ogniu"
	var goal: Vector2 = m.local(aim)
	var bank: float = m.local(m.ford).y
	var south := 14.0
	var north := -14.0
	if goal.y > bank and q.y < south-0.8 and goal.y > south:
		aim = m.trail[4] if q.y < north-0.8 else m.trail[2]
	elif goal.y < bank and q.y > north+0.8 and goal.y < north:
		aim = m.trail[2] if q.y > south+0.8 else m.trail[4]
	elif aim == m.ford:
		if q.y > south+0.8:
			aim = m.trail[2]
		elif q.y < north-0.8:
			aim = m.trail[4]
	if aim == m.trail[2] and goal.y > bank and q.y < bank:
		if game.craft.returning:
			aim = game.craft.mark.site
			task = "Wypatruj jasnego kamienia"
		elif game.craft.knows_ford:
			aim = m.ford
			task = "Wróć znaną płycizną"
	var angle: float = game.direction().angle_to(here.direction_to(aim))
	var center := Vector2(size.x*0.5, 41)
	var pointer := Vector2.UP.rotated(angle)
	var side := pointer.orthogonal()
	draw_circle(center, 16, Color(0.02,0.02,0.01,0.47))
	draw_colored_polygon(PackedVector2Array([center+pointer*12,center+side*5-pointer*6,center,center-side*5-pointer*6]),EMBER)
	text(task + "   ·   %d m" % ceili(aim.distance_to(here)), center+Vector2(0,39), 17, BONE,false,true)

func _draw() -> void:
	if not game or not game.m:
		return
	if game.paused or game.mode in [game.Mode.MENU, game.Mode.END]:
		menu()
		return
	var center := size*0.5
	var bottom := Vector2(center.x,size.y-94)
	if game.mode == game.Mode.CROSSING:
		var t: float = game.transition
		var veil := smoothstep(0.0,0.77,t) * (1.0-smoothstep(1.63,3.15,t))
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.035,0.031,0.023,veil))
		text("Galilea",center,43,Color(BONE,veil),true,true)
		text("ok. 57 000 lat temu",center+Vector2(0,45),20,Color(EMBER,veil),false,true)
		return
	if game.mode == game.Mode.SHIFT:
		var blink := smoothstep(0.0,0.5,game.transition) * (1.0-smoothstep(0.56,1.34,game.transition))
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.029,0.025,0.018,blink))
		var caption := smoothstep(0.3,0.6,game.transition) * (1.0-smoothstep(2.15,2.95,game.transition))
		var when := "Aramis, Afryka Wschodnia   ·   4,4 mln lat temu" if game.m.aramis else "Galilea   ·   ok. 57 000 lat temu"
		text(when,bottom,27,Color(BONE,caption),true,true)
		return
	if game.mode == game.Mode.SUNRISE:
		var opacity := clampf(1.34-absf(game.transition-1.19)*1.25, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.029,0.025,0.018,opacity))
		text("57 000 lat później",center,36,Color(BONE,opacity),true,true)
		return
	if game.mode == game.Mode.CAPSULE:
		draw_set_transform(Vector2(0, size.y), -PI * 0.5)
		draw_texture_rect(shade, Rect2(0, 0, 410, size.x), false)
		draw_set_transform(Vector2.ZERO)
		text("Kapsuła czasu",bottom-Vector2(0,54), 39, BONE,true,true)
	else:
		if game.pain > 0:
			draw_rect(Rect2(Vector2.ZERO,size),Color(0.49,0.055,0.016,game.pain*0.46))
		draw_circle(center, 2, BONE)
		if game.mode == game.Mode.CONTACT:
			text("Aramis    /    4,4 mln lat temu",Vector2(40,52),18)
			text("Zdrowie  %d" % game.health,Vector2(40,size.y-41),18)
			text(game.lesson.hint(game.traveler,game.direction()),bottom,21,EMBER,false,true)
			return
		guide()
		var remaining := ceili(game.NIGHT-game.time)
		text("Zmrok   %d:%02d" % [remaining/60,remaining%60],Vector2(40,52),18)
		text("Woda  %d/6     Drewno  %d     Kora  %d" % [6 if game.supplied else 4, game.craft.wood, game.craft.bark], Vector2(40,size.y-75),16)
		text("Zdrowie  %d" % game.health,Vector2(40,size.y-41),18)
		var gear := "Bukłak pełny" if game.filled else ""
		if game.carrying:
			gear = "Niesiesz rannego"
		elif game.armed:
			gear += "   LPM   " + ("Rąb" if game.hands.axe.visible else "Włócznia")
		text(gear,Vector2(size.x-261,size.y-44),16,ASH)
		if game.fade > 0:
			text(game.words,bottom-Vector2(0,51),21,Color(BONE,minf(game.fade*2,1.0)),true,true)
		var hint: String = game.craft.hint()
		if hint:
			text(hint,bottom+Vector2(0,25),17,BONE,false,true)
		if game.near(game.m.fire):
			var action := "F   Przeczekaj noc" if game.supplied and game.burning else "F   Zakończ noc bez zapasów"
			text(action,bottom+Vector2(0,52),16,ASH,false,true)
	if game.prompt:
		text("E    " + game.prompt, bottom, 20, EMBER, false,true)
	if game.mode == game.Mode.CAPSULE:
		text("WASD    Ruch       Shift    Bieg       LPM    Atak / rąbanie       Esc    Pauza",bottom+Vector2(0,48),16,ASH,false,true)
