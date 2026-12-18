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

func bind(node) -> void:
	game = node
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	serif.font_names = PackedStringArray(["Baskerville", "Georgia", "Times New Roman", "DejaVu Serif"])
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color(0.032,0.038,0.036,0.94), Color(0.025,0.024,0.02,0.0)])
	shade.fill_to = Vector2(0.73, 0)

func select_first() -> void:
	cursor = 0
	rows.clear()
	options.clear()
	if game.paused:
		options.assign(["Wróć do gry", "Powtórz tę dolinę", "Do menu", "Wyjdź"])
	elif game.mode == game.Mode.END:
		options.assign(["Powtórz tę dolinę", "Nowa wyprawa", "Do menu", "Wyjdź"])
	else:
		options.assign(["Nowa wyprawa", "Wyjdź"])

func handle(event: InputEvent) -> void:
	if event is InputEventMouse:
		for i in rows.size():
			if rows[i].has_point(event.position):
				cursor = i
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					choose()
				return
	if event is InputEventKey:
		match event.keycode:
			KEY_UP, KEY_W: cursor = wrapi(cursor-1, 0, options.size())
			KEY_DOWN, KEY_S: cursor = wrapi(cursor+1, 0, options.size())
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: choose()

func choose() -> void:
	match options[cursor]:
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

func menu() -> void:
	draw_texture_rect(shade, Rect2(Vector2.ZERO,size), false)
	var x := size.x*0.082
	var y := size.y*0.28
	var heading := "Pamięć ognia"
	var label := "I    /    P I E R W S Z A   N O C"
	var desc := "Wróć do czasów, w których nikt cię nie zna."
	if game.paused:
		heading = "Przystanek"
		label = "P A U Z A"
		desc = game.m.RIVERS[game.m.shape] + "   /   " + str(game.m.world_seed)
	elif game.mode == game.Mode.END:
		heading = "Dwie dłonie" if game.saved else "Jedna dłoń"
		label = "T Y S I Ą C E   L A T   P Ó Ź N I E J"
		desc = "Obok twojej ktoś zostawił swoją." if game.saved else "Po rannym nie został nawet ślad."
		if game.outcome:
			heading = "Zimny popiół"
			label = "K O N I E C   W Y P R A W Y"
			desc = game.outcome
	text(label, Vector2(x, y-44), 14, EMBER)
	draw_line(Vector2(x, y-18), Vector2(x+52, y-18), EMBER, 2)
	text(heading, Vector2(x-3,y+65), 77, BONE, true)
	text(desc, Vector2(x,y+111), 18, ASH)
	rows.clear()
	for i in options.size():
		var pos := Vector2(x,y+197+i*51)
		rows.append(Rect2(pos-Vector2(12,33), Vector2(319,48)))
		if cursor == i:
			draw_line(pos + Vector2(0,-9), pos + Vector2(31,-9), EMBER, 2)
		text(options[i], pos + Vector2(46,0), 26, EMBER if cursor == i else BONE, true)
	text("V    Ziarno VHS: " + ("wł." if game.vhs else "wył."), Vector2(x,size.y-47), 15, ASH)

func guide() -> void:
	var m = game.m
	var aim: Vector2 = m.fire
	var task := "Wróć do ognia"
	var here: Vector2 = game.traveler
	var q: Vector2 = m.local(here)
	if game.carrying:
		task = "Donieś rannego do ognia"
	elif not game.burning and not game.wood:
		aim = m.branch
		task = "Zbierz gałęzie lub zetnij drzewo"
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
	if game.mode in [game.Mode.SHIFT,game.Mode.SUNRISE]:
		var opacity := clampf(1.34-absf(game.transition-1.19)*1.25, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.029,0.025,0.018,opacity))
		text("45 000 lat wcześniej" if game.mode == game.Mode.SHIFT else "45 000 lat później",center,36,Color(BONE,opacity),true,true)
		return
	if game.mode == game.Mode.CAPSULE:
		text("Kapsuła czasu",bottom-Vector2(0,54), 39, BONE,true,true)
	else:
		if game.pain > 0:
			draw_rect(Rect2(Vector2.ZERO,size),Color(0.49,0.055,0.016,game.pain*0.46))
		guide()
		draw_circle(center, 2, BONE)
		var remaining := ceili(game.NIGHT-game.time)
		text("Zmrok   %d:%02d" % [remaining/60,remaining%60],Vector2(40,52),18)
		text("Woda  %d/6     Drewno  %d" % [6 if game.supplied else 4, game.wood], Vector2(40,size.y-75),16)
		text("Zdrowie  %d" % game.health,Vector2(40,size.y-41),18)
		var gear := "Bukłak pełny" if game.filled else ""
		if game.carrying:
			gear = "Niesiesz rannego"
		elif game.armed:
			gear += "   LPM   " + ("Rąb" if game.hands.axe.visible else "Włócznia")
		text(gear,Vector2(size.x-261,size.y-44),16,ASH)
		if game.fade > 0:
			text(game.words,bottom-Vector2(0,51),21,Color(BONE,minf(game.fade*2,1.0)),true,true)
		if game.near(game.m.fire):
			var action := "F   Przeczekaj noc" if game.supplied and game.burning else "F   Zakończ noc bez zapasów"
			text(action,bottom+Vector2(0,42),16,ASH,false,true)
	if game.prompt:
		text("E    " + game.prompt, bottom, 20, EMBER, false,true)
	if game.mode == game.Mode.CAPSULE:
		text("WASD    Ruch       Shift    Bieg       LPM    Atak / rąbanie       Esc    Pauza",bottom+Vector2(0,48),16,ASH,false,true)
