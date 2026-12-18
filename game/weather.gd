extends Node3D

const RATE := 12000
const STEP_TIMES := [0.0, 0.22, 0.61, 0.83, 1.22, 1.97]

var _map
var _camera: Camera3D
var _rng := RandomNumberGenerator.new()
var _sky := ShaderMaterial.new()
var _air := Environment.new()
var _sun := DirectionalLight3D.new()
var _moon := DirectionalLight3D.new()
var _bearing: Vector2
var _ford_y: float
var _last_dusk := -1.0
var _grain := CanvasLayer.new()
var _wind := AudioStreamPlayer.new()
var _hearth: AudioStreamPlayer3D
var _bird := AudioStreamPlayer3D.new()
var _steps := AudioStreamPlayer3D.new()
var _elapsed := 0.0
var _call_in := 4.0
var _echo_in := 0.0
var _travel := 0.0
var _previous: Vector2
var _figure: Node3D
var _cloak := StandardMaterial3D.new()
var _sites: Array[Vector2] = []
var _site := 0
var _seen := false
var _unwatched := 0.0

func setup(m, camera: Camera3D) -> void:
	_map = m
	_camera = camera
	_rng.seed = m.world_seed
	_previous = m.start
	_ford_y = m.local(m.ford).y
	_bearing = m.start.direction_to(m.fire).rotated(-2.01 if m.aramis else 0.32)
	_sky.shader = preload("res://game/weather_sky.gdshader")
	_sky.set_shader_parameter("early", m.aramis)
	_air.background_mode = Environment.BG_SKY
	_air.sky = Sky.new()
	_air.sky.sky_material = _sky
	_air.sky.radiance_size = Sky.RADIANCE_SIZE_64
	_air.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_air.ambient_light_sky_contribution = 0.0
	_air.fog_enabled = true
	_air.fog_sky_affect = 0.0
	_air.fog_sun_scatter = 0.14
	var world := WorldEnvironment.new()
	world.environment = _air
	add_child(world)
	for light in [_sun, _moon]:
		light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		light.directional_shadow_max_distance = 51.0
		light.directional_shadow_blend_splits = true
		add_child(light)
	_lighting(0.0)
	_grain.layer = 1
	_grain.visible = false
	add_child(_grain)
	var film := ColorRect.new()
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.material = ShaderMaterial.new()
	film.material.shader = preload("res://game/weather_vhs.gdshader")
	_grain.add_child(film)
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_forest_sound()
	if m.aramis:
		_voice()
	else:
		_camp_sounds()
		_make_figure()

func set_vhs(enabled: bool) -> void:
	_grain.visible = enabled

func hush(paused: bool) -> void:
	_wind.stream_paused = paused
	if _hearth:
		_hearth.stream_paused = paused
	_bird.stream_paused = paused
	_steps.stream_paused = paused

func advance(dt: float, dusk: float, player: Vector2) -> void:
	_elapsed += dt
	if _last_dusk != dusk:
		_lighting(dusk)
	_sky.set_shader_parameter("drift", 0.004 * _elapsed)
	var north: float = _ford_y - _map.local(player).y
	_listen(dt, player, north)
	_watch(dt, player, north)
	_previous = player

func _lighting(dusk: float) -> void:
	_last_dusk = dusk
	var night := smoothstep(0.08, 0.92, dusk)
	var sun := Vector3(_bearing.x, 0.47 if _map.aramis else 0.185 - 0.35 * dusk, _bearing.y).normalized()
	var opposite := _bearing.rotated(-2.16)
	var moon := Vector3(opposite.x, -0.22 + 0.69 * dusk, opposite.y).normalized()
	_sky.set_shader_parameter("dusk", dusk)
	_sky.set_shader_parameter("sun", sun)
	_sky.set_shader_parameter("moon", moon)
	_sun.look_at(-sun)
	_sun.light_color = Color("ffe6bf").lerp(Color("ff9865"), night)
	_sun.light_energy = 1.26 * (1.0 - smoothstep(0.0, 0.53, dusk))
	_sun.visible = dusk < 0.53
	_sun.shadow_enabled = _sun.visible
	_moon.look_at(-moon)
	_moon.light_color = Color("a8cdfb")
	_moon.light_energy = 0.63 * smoothstep(0.47, 0.96, dusk)
	_moon.visible = dusk > 0.47
	_moon.shadow_enabled = dusk >= 0.53
	if _map.aramis:
		_sun.light_color = Color("ffdfaa")
		_sun.light_energy = 1.46
		_air.ambient_light_color = Color("dad9c8")
		_air.ambient_light_energy = 0.64
		_air.fog_light_color = Color("dab884")
		_air.fog_density = 0.014
		return
	_air.ambient_light_color = Color("c1d1d9").lerp(Color("85a4ba"), night)
	_air.ambient_light_energy = lerpf(0.55, 0.34, night)
	_air.fog_light_color = Color("b0b6af").lerp(Color("385369"), night)
	_air.fog_density = lerpf(0.0105, 0.027, night)

func _make_figure() -> void:
	_figure = Node3D.new()
	add_child(_figure)
	_figure.visible = false
	_cloak.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cloak.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var shape := SphereMesh.new()
	shape.radial_segments = 10
	shape.rings = 6
	shape.material = _cloak
	_part(shape, Vector3(-0.09, 0.41, 0.0), Vector3(0.14, 0.98, 0.16), -0.05)
	_part(shape, Vector3(0.11, 0.4, 0.04), Vector3(0.13, 1.02, 0.16), 0.06)
	_part(shape, Vector3(0.0, 1.04, 0.0), Vector3(0.47, 1.4, 0.38), -0.06)
	_part(shape, Vector3(0.03, 1.47, 0.0), Vector3(0.56, 0.52, 0.39), -0.15)
	_part(shape, Vector3(0.075, 1.77, -0.08), Vector3(0.235, 0.36, 0.27), -0.12)
	_part(shape, Vector3(-0.24, 1.12, 0.0), Vector3(0.14, 1.0, 0.19), -0.12)
	_part(shape, Vector3(0.27, 1.07, 0.0), Vector3(0.15, 1.03, 0.2), 0.06)
	var bend: Vector2 = _map.trail[4]
	var axis: Vector2 = (_map.wound - bend).normalized()
	for offset in [3.0, -3.4, 4.6, -2.6]:
		for distance in [13.5, 16.0, 11.5, 18.0]:
			var point: Vector2 = _map.wound - axis * distance + axis.orthogonal() * offset
			if _map.walkable(point) and _map.height_at(point) > 0.15 and not _map.on_trail(point, 1.7):
				_sites.append(point)
				break
	if not _sites.is_empty():
		_figure.position = _map.at(_sites[0])
		_figure.look_at(Vector3(_map.ford.x, _figure.position.y, _map.ford.y))

func _part(mesh: Mesh, center: Vector3, size: Vector3, tilt: float) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = center
	part.rotation.z = tilt
	part.scale = size
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_figure.add_child(part)

func _watch(dt: float, player: Vector2, north: float) -> void:
	if _sites.is_empty():
		return
	if north <= 0.0:
		_figure.visible = false
		_seen = false
		return
	var distance := player.distance_to(_sites[_site])
	var opacity := smoothstep(0.0, 8.0, north) * smoothstep(7.0, 13.0, distance) * (1.0 - smoothstep(23.0, 35.0, distance))
	_figure.visible = opacity > 0.0
	_cloak.albedo_color = Color(0.045, 0.049, 0.054, opacity)
	var forward := -_camera.global_basis.z
	var eye := _camera.global_position
	if forward.dot(_figure.global_position - eye) >= -1.0:
		_unwatched = 0.0
		if opacity > 0.35 and _camera.is_position_in_frustum(_figure.global_position + Vector3.UP):
			_seen = true
		return
	if not _seen:
		return
	_unwatched += dt
	if _unwatched < 0.65:
		return
	for i in range(1, _sites.size()):
		var next := (_site + i) % _sites.size()
		var point := _sites[next]
		if player.distance_squared_to(point) < 169.0 or point.distance_squared_to(_sites[_site]) < 9.0:
			continue
		var target: Vector3 = _map.at(point)
		if forward.dot(target - eye) < -1.0:
			_figure.position = target
			_figure.look_at(Vector3(eye.x, target.y, eye.z))
			_site = next
			_seen = false
			break

func _listen(dt: float, player: Vector2, north: float) -> void:
	_wind.volume_db = -15.0 + 2.7 * sin(_elapsed * 0.39) + 1.9 * sin(_elapsed * 0.63)
	_call_in -= dt
	if _call_in <= 0.0:
		var source := player + Vector2.from_angle(_rng.randf_range(-PI, PI)) * 14.0
		_bird.position = _map.at(source, 5.0)
		_bird.pitch_scale = _rng.randf_range(0.84, 1.13) - _last_dusk * 0.24
		_bird.play()
		_call_in = _rng.randf_range(12.0, 26.0)
	if _map.aramis:
		return
	_echo_in -= dt
	if north < 4.0 or player.distance_squared_to(_map.trail[4]) > 225.0:
		_travel = 0.0
	elif _echo_in <= 0.0:
		_travel += player.distance_to(_previous)
		if _travel > 2.5:
			var side := (player - _previous).normalized().orthogonal()
			_steps.position = _map.at(player + side * 6.5, 0.6)
			_steps.play()
			_echo_in = _rng.randf_range(27.0, 44.0)
			_travel = 0.0

func _forest_sound() -> void:
	var wind := PackedFloat32Array()
	wind.resize(RATE * 7)
	var leaves := 0.0
	var low := 0.0
	for i in wind.size():
		var noise := _rng.randf_range(-1.0, 1.0)
		leaves += 0.25 * (noise - leaves)
		low += 0.045 * (leaves - low)
		wind[i] = low + 0.17 * leaves
	for i in 120:
		var fade := float(i) / 120.0
		wind[i] *= fade
		wind[-i - 1] *= fade
	_wind.stream = _wav(wind, true)
	_wind.volume_db = -15.0
	add_child(_wind)
	_wind.play()
	var call := PackedFloat32Array()
	call.resize(RATE * 2)
	var phase := 0.0
	for i in call.size():
		var t := float(i) / RATE
		var envelope := smoothstep(0.0, 0.11, t) * (1.0 - smoothstep(0.13, 0.42, t))
		envelope += 0.76 * smoothstep(0.48, 0.63, t) * (1.0 - smoothstep(0.89, 1.75, t))
		phase += TAU * (470.0 - 92.0 * smoothstep(0.1, 0.85, t) + 6.0 * sin(t * 25.0)) / RATE
		call[i] = envelope * (sin(phase) * 0.44 + sin(phase * 2.0) * 0.055 + _rng.randf_range(-0.012, 0.012))
	_bird.stream = _wav(call)
	_bird.volume_db = -18.0
	_bird.unit_size = 5.0
	add_child(_bird)

func _voice() -> void:
	var cry := PackedFloat32Array()
	cry.resize(int(RATE * 0.89))
	var angle := 0.0
	var breath := 0.0
	for i in cry.size():
		var t := float(i) / RATE
		var growl := smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.17, 0.28, t))
		var bark := smoothstep(0.28, 0.32, t) * (1.0 - smoothstep(0.43, 0.89, t))
		breath += 0.41 * (_rng.randf_range(-1.0, 1.0) - breath)
		angle += TAU * (102.0 + bark * 80 + 11 * sin(45.0 * t) + 32 * breath) / RATE
		var rasp := 0.44 * sin(angle) + 0.26 * sin(angle * 2.0) + 0.13 * sin(angle * 4.0)
		cry[i] = (growl * 0.6 + bark) * (rasp * (0.8 + 0.21 * sin(angle * 0.5)) + breath * 0.55)
	_steps.stream = _wav(cry)
	_steps.volume_db = -6
	_steps.unit_size = 3.0
	add_child(_steps)

func call_from(at: Vector3, pitch: float) -> void:
	_steps.position = at
	_steps.pitch_scale = pitch
	_steps.play()

func _camp_sounds() -> void:
	var fire := PackedFloat32Array()
	fire.resize(RATE * 5)
	var pop := 0.0
	var rumble := 0.0
	for i in fire.size():
		if _rng.randf() < 0.0016:
			pop = _rng.randf_range(0.17,0.87)
		var sample := _rng.randf_range(-1,1)
		rumble += (sample - rumble) * 0.042
		fire[i] = (rumble*0.84 + sample*(0.024 + pop)) * minf(1.0,mini(i,fire.size()-i)/120.0)
		pop *= 0.989
	_hearth = AudioStreamPlayer3D.new()
	_hearth.stream = _wav(fire,true)
	_hearth.position = _map.at(_map.fire,0.5)
	_hearth.volume_db = -12.0
	_hearth.unit_size = 2.3
	_hearth.max_distance = 15.0
	add_child(_hearth)
	_hearth.play()
	var steps := PackedFloat32Array()
	var step_length := int(RATE * 0.45)
	steps.resize(int(STEP_TIMES[-1] * RATE) + step_length)
	for j in STEP_TIMES.size():
		var start := int(STEP_TIMES[j] * RATE)
		var echo := j % 2 == 1
		var crunch := 0.0
		for i in step_length:
			var t := float(i) / RATE
			crunch += (0.13 if echo else 0.35) * (_rng.randf_range(-1.0, 1.0) - crunch)
			var thud := sin(TAU * t * (96.0 - 90.0 * t)) * exp(-31.0 * t)
			var scuff := crunch * (exp(-14.0 * t) + 0.42 * exp(-absf(t - 0.1) * 35.0))
			steps[start + i] += (thud + scuff) * smoothstep(0.0, 0.012, t) * (0.26 if echo else 0.62)
	_steps.stream = _wav(steps)
	_steps.volume_db = -8.0
	_steps.unit_size = 6.0
	add_child(_steps)

func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	sound.data = bytes
	if loop:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = samples.size()
	return sound
