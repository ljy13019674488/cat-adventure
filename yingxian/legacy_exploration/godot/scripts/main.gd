extends Node3D
## Editable exploration wrapper. Imported architecture is never edited in place.
## All positions in model_manifest.json are Godot metres (Y up).

const MODEL_PATH := "res://assets/pagoda.glb"
const MANIFEST_PATH := "res://assets/model_manifest.json"
const BUNDLED_FONT_PATH := "res://assets/fonts/NotoSansSC-subset.ttf"
const EYE_HEIGHT := 1.68
const WALK_SPEED := 3.6
const RUN_SPEED := 6.2
const MOUSE_SENSITIVITY := 0.0022
const INK := Color(0.86, 0.88, 0.81)
const MUTED := Color(0.52, 0.62, 0.59)
const GOLD := Color(0.84, 0.66, 0.37)
const PANEL := Color(0.055, 0.085, 0.078, 0.93)

var manifest: Dictionary = {}
var model: Node3D
var player: CharacterBody3D
var camera: Camera3D
var sun: DirectionalLight3D
var overlay: CanvasLayer
var ui_root: Control
var status_label: Label
var location_label: Label
var mode_button: Button
var help_label: Label
var toast_label: Label
var detail_panel: PanelContainer
var detail_body: RichTextLabel
var floor_buttons: Array[Button] = []
var body_pitch := 0.0
var body_yaw := 0.0
var mode := "orbit"
var orbit_yaw := 0.63
var orbit_pitch := 0.17
var orbit_radius := 104.0
var orbit_center := Vector3(0, 29.5, 0)
var orbit_drag := false
var show_structure := false
var show_game := false
var sound_preview := false
var game_root: Node3D
var game_nodes: Dictionary = {}
var sound_nodes: Array[AudioStreamPlayer3D] = []
var sound_hammers: Array[Node3D] = []
var sound_elapsed := 0.0
var toast_time := 0.0
var last_safe_position := Vector3(0, 0.5, 38)
var model_load_error := ""
var benchmark_elapsed := 0.0
var benchmark_frames := 0
var benchmark_min_fps := 10000.0
var benchmark_max_fps := 0.0
var benchmark_sum_fps := 0.0
var capture_path := ""
var capture_frame := 180
var rendered_frames := 0
var capture_requested := false
var capture_expected_size := Vector2i.ZERO
var ui_font: Font
var bundled_font_loaded := false
var current_view_id := "orbit"

func _ready() -> void:
	ui_font = _select_ui_font()
	_load_manifest()
	_setup_environment()
	_load_architecture()
	_setup_player()
	_setup_game_anchors()
	_build_ui()
	_update_orbit_camera()
	_show_toast("拖动环绕木塔 · 滚轮缩放 · %s 进入步行探索" % _mode_key(), 7.0)
	if not model_load_error.is_empty():
		_show_toast(model_load_error, 30.0)
	_parse_cli_view()
	print("PAGODA_READY floors=%d observations=%d model=%s" % [manifest.get("floors", []).size(), manifest.get("observations", []).size(), str(model != null)])
	_publish_browser_state()
	_publish_browser_state()

func _select_ui_font() -> Font:
	if ResourceLoader.exists(BUNDLED_FONT_PATH):
		var bundled: Font = load(BUNDLED_FONT_PATH) as Font
		if bundled:
			bundled_font_loaded = true
			return bundled
	if OS.has_feature("web"):
		push_error("Web export requires the bundled Chinese font: " + BUNDLED_FONT_PATH)
		return ThemeDB.fallback_font
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	return system_font

func _mode_key() -> String:
	return "V" if OS.has_feature("web") else "Tab"

func _set_pointer_capture(capture: bool) -> void:
	# Embedded Web views may prohibit pointer lock. Web always uses drag-to-look.
	orbit_drag = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture and not OS.has_feature("web") else Input.MOUSE_MODE_VISIBLE

func _publish_browser_state() -> void:
	if not OS.has_feature("web"):
		return
	# Fixed, read-only diagnostic data. There is no browser-to-game execution API.
	var state := {
		"version": 1,
		"ready": model != null and ui_root != null and bundled_font_loaded,
		"modelLoaded": model != null,
		"mode": mode,
		"view": current_view_id,
		"location": location_label.text if location_label else "",
		"fps": Engine.get_frames_per_second(),
		"frames": rendered_frames,
		"pointerCaptured": Input.mouse_mode == Input.MOUSE_MODE_CAPTURED,
		"lookControl": "drag" if OS.has_feature("web") else "pointer_lock",
		"structureVisible": show_structure,
		"gameVisible": show_game,
		"soundPreview": sound_preview,
		"fontBundled": bundled_font_loaded,
		"fontPath": ui_font.resource_path if ui_font else "",
		"floorCount": manifest.get("floors", []).size(),
		"observationCount": manifest.get("observations", []).size(),
		"cameraPosition": [camera.position.x, camera.position.y, camera.position.z],
		"cameraRotation": [camera.rotation.x, camera.rotation.y, camera.rotation.z],
		"playerPosition": [player.position.x, player.position.y, player.position.z],
		"viewport": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
		"modelError": model_load_error
	}
	var serialized := JSON.stringify(state)
	JavaScriptBridge.eval("window.__pagodaState = Object.freeze(" + serialized + "); if (document.body) document.body.dataset.pagodaState = JSON.stringify(window.__pagodaState);", true)

func _load_manifest() -> void:
	if FileAccess.file_exists(MANIFEST_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
		if parsed is Dictionary:
			manifest = parsed
	if not manifest.has("floors"):
		manifest["floors"] = []
	if not manifest.has("observations"):
		manifest["observations"] = []

func _vec(value: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return fallback

func _setup_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.30, 0.43, 0.52)
	sky_material.sky_horizon_color = Color(0.80, 0.79, 0.69)
	sky_material.ground_bottom_color = Color(0.24, 0.25, 0.20)
	sky_material.ground_horizon_color = Color(0.70, 0.71, 0.63)
	sky_material.sun_angle_max = 6.0
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.69, 0.75, 0.78)
	environment.ambient_light_energy = 0.66
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.70, 0.74, 0.71)
	environment.fog_light_energy = 0.55
	environment.fog_density = 0.0007
	world.environment = environment
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.name = "LateAfternoonSun"
	sun.rotation_degrees = Vector3(-27, -32, 0)
	sun.light_color = Color(1.0, 0.84, 0.62)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 190.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 0.8
	add_child(sun)

func _load_architecture() -> void:
	if ResourceLoader.exists(MODEL_PATH):
		var packed: PackedScene = load(MODEL_PATH) as PackedScene
		if packed:
			model = packed.instantiate() as Node3D
			add_child(model)
			model.name = "Architecture"
			return
	model_load_error = "建筑资产尚未导入：请确认 assets/pagoda.glb 已生成。"
	push_error(model_load_error)

func _setup_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Explorer"
	player.floor_max_angle = deg_to_rad(52)
	player.floor_snap_length = 0.42
	player.safe_margin = 0.015
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.72
	var collider := CollisionShape3D.new()
	collider.name = "BodyCollision"
	collider.shape = capsule
	collider.position.y = 0.88
	player.add_child(collider)
	add_child(player)
	player.position = _entrance_position()
	last_safe_position = player.position
	camera = Camera3D.new()
	camera.name = "ExplorerCamera"
	camera.fov = 62.0
	camera.near = 0.08
	camera.far = 600.0
	camera.current = true
	add_child(camera)

func _entrance_position() -> Vector3:
	var entrance: Dictionary = manifest.get("entrance", {})
	return _vec(entrance.get("position", []), Vector3(0, 0.3, 38))

func _parse_cli_view() -> void:
	# Repeatable visual checks: -- --view=ming2, --view=an1, --structure.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture_path = arg.trim_prefix("--capture=")
		if arg.begins_with("--capture-frame="):
			capture_frame = int(arg.trim_prefix("--capture-frame="))
		if arg.begins_with("--expected-size="):
			var parts := arg.trim_prefix("--expected-size=").split("x")
			if parts.size() == 2:
				capture_expected_size = Vector2i(int(parts[0]), int(parts[1]))
		if arg.begins_with("--orbit="):
			match arg.trim_prefix("--orbit="):
				"front":
					orbit_yaw = 0
					orbit_pitch = 0.03
					orbit_radius = 105
				"top":
					orbit_yaw = 0.65
					orbit_pitch = 0.95
					orbit_radius = 85
				"detail":
					orbit_yaw = 0.3
					orbit_pitch = 0.1
					orbit_radius = 35
					orbit_center = Vector3(0, 35, 0)
		if arg.begins_with("--view="):
			var view_id: String = arg.trim_prefix("--view=")
			for floor_data in manifest.get("floors", []):
				if str(floor_data.get("id", "")) == view_id:
					_goto_floor(floor_data, false)
			for observation in manifest.get("observations", []):
				if str(observation.get("id", "")) == view_id:
					_goto_observation(observation, false)
		if arg == "--structure":
			_toggle_structure()
		if arg == "--game":
			_toggle_game()
		if arg == "--hide-ui":
			ui_root.hide()
	if not capture_path.is_empty() and DisplayServer.get_name() == "headless":
		capture_path = ""
		push_error("Screenshot capture requires a graphical display; headless cannot verify pixels or FPS.")
		get_tree().quit(2)

func _physics_process(delta: float) -> void:
	if mode != "walk":
		return
	var direction := Vector3.ZERO
	var movement_allowed := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if OS.has_feature("web"):
		movement_allowed = not detail_panel.visible and not Input.is_key_pressed(KEY_CTRL) and not Input.is_key_pressed(KEY_META) and not Input.is_key_pressed(KEY_ALT)
		if not movement_allowed:
			player.velocity.x = 0.0
			player.velocity.z = 0.0
	if movement_allowed:
		var x := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		var z := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		direction = Vector3(x, 0, z).rotated(Vector3.UP, body_yaw).normalized()
	var speed := RUN_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED
	player.velocity.x = move_toward(player.velocity.x, direction.x * speed, delta * 18.0)
	player.velocity.z = move_toward(player.velocity.z, direction.z * speed, delta * 18.0)
	if not player.is_on_floor():
		player.velocity.y -= 18.0 * delta
	else:
		player.velocity.y = -0.05
		last_safe_position = player.position
	player.move_and_slide()
	if player.position.y < -5:
		player.position = last_safe_position + Vector3.UP * 0.4
		player.velocity = Vector3.ZERO
		_show_toast("已返回最近的安全位置。")
	camera.position = player.position + Vector3.UP * EYE_HEIGHT
	camera.rotation = Vector3(body_pitch, body_yaw, 0)

func _process(delta: float) -> void:
	rendered_frames += 1
	if orbit_drag and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		orbit_drag = false
	if not capture_path.is_empty() and rendered_frames >= capture_frame and not capture_requested:
		capture_requested = true
		_capture_and_exit.call_deferred()
	if mode == "orbit":
		_update_orbit_camera()
	if toast_time > 0:
		toast_time -= delta
		toast_label.visible = toast_time > 0
	_update_sound_preview(delta)
	benchmark_elapsed += delta
	if benchmark_elapsed >= 0.5:
		var fps := float(Engine.get_frames_per_second())
		if fps > 0 and rendered_frames > 45:
			benchmark_frames += 1
			benchmark_min_fps = minf(benchmark_min_fps, fps)
			benchmark_max_fps = maxf(benchmark_max_fps, fps)
			benchmark_sum_fps += fps
		benchmark_elapsed = 0
		status_label.text = "公开资料比例复原  ·  %d FPS" % int(fps)
		_publish_browser_state()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		# Leave browser/OS shortcuts such as Cmd/Ctrl+R, Cmd+H and Alt+Tab alone.
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
			return
		match event.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				detail_panel.hide()
			KEY_TAB:
				if not OS.has_feature("web"):
					_toggle_mode()
			KEY_V:
				_toggle_mode()
			KEY_R:
				_return_entrance()
			KEY_H:
				ui_root.visible = not ui_root.visible
			KEY_C:
				_toggle_structure()
			KEY_G:
				_toggle_game()
			KEY_E:
				_show_game_detail()
			KEY_F12:
				if not OS.has_feature("web"):
					_save_screenshot()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				var index: int = event.physical_keycode - KEY_1
				var floors: Array = manifest.get("floors", [])
				if index < floors.size():
					_goto_floor(floors[index])
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if mode == "orbit" or OS.has_feature("web"):
				orbit_drag = event.pressed
			elif event.pressed:
				_set_pointer_capture(true)
		if mode == "orbit" and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				orbit_radius = maxf(18, orbit_radius * 0.92)
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				orbit_radius = minf(190, orbit_radius * 1.08)
	if event is InputEventMouseMotion:
		var look_allowed := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if OS.has_feature("web"):
			look_allowed = orbit_drag and not detail_panel.visible
		if mode == "orbit" and orbit_drag:
			orbit_yaw -= event.relative.x * 0.006
			orbit_pitch = clampf(orbit_pitch + event.relative.y * 0.004, -0.18, 1.25)
		elif mode != "orbit" and look_allowed:
			body_yaw -= event.relative.x * MOUSE_SENSITIVITY
			body_pitch = clampf(body_pitch - event.relative.y * MOUSE_SENSITIVITY, -1.42, 1.42)
			if mode == "observe":
				camera.rotation = Vector3(body_pitch, body_yaw, 0)

func _update_orbit_camera() -> void:
	var offset := Vector3(sin(orbit_yaw) * cos(orbit_pitch), sin(orbit_pitch), cos(orbit_yaw) * cos(orbit_pitch)) * orbit_radius
	camera.position = orbit_center + offset
	camera.look_at(orbit_center)

func _toggle_mode() -> void:
	if mode == "orbit":
		mode = "walk"
		current_view_id = "walk"
		body_pitch = 0.15
		body_yaw = 0
		_set_pointer_capture(true)
		location_label.text = "庭院 · 自由步行"
	else:
		mode = "orbit"
		current_view_id = "orbit"
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		location_label.text = "全塔 · 环绕观察"
	_update_mode_ui()

func _update_mode_ui() -> void:
	mode_button.text = "进入步行  ↗" if mode == "orbit" else "返回环绕  ↗"
	help_label.text = ("拖动环绕   滚轮缩放   %s 步行   H 隐藏界面" % _mode_key()) if mode == "orbit" else "WASD 行走   Shift 快走   鼠标环顾   Esc 释放鼠标   R 入口"
	if OS.has_feature("web") and mode == "walk":
		help_label.text = "WASD 行走   Shift 快走   左键拖动环顾   V 环绕   R 入口"
	if mode == "observe":
		help_label.text = "暗层观察点 · 左键拖动环顾   点击楼层返回步行" if OS.has_feature("web") else "暗层观察点 · 鼠标环顾   点击楼层返回步行   Esc 释放鼠标"

func _goto_floor(data: Dictionary, capture_mouse: bool = true) -> void:
	mode = "walk"
	current_view_id = str(data.get("id", "walk"))
	var y := float(data.get("elevation", 4.4))
	var radius := float(data.get("radius", 11.0))
	player.position = _vec(data.get("spawn", []), Vector3(0, y + 0.12, radius))
	player.velocity = Vector3.ZERO
	last_safe_position = player.position
	body_yaw = float(data.get("yaw", 0.0))
	body_pitch = 0
	camera.position = player.position + Vector3.UP * EYE_HEIGHT
	camera.rotation = Vector3(0, body_yaw, 0)
	location_label.text = str(data.get("name", "明层")) + " · 步行探索"
	_set_pointer_capture(capture_mouse)
	detail_panel.hide()
	_update_mode_ui()

func _goto_observation(data: Dictionary, capture_mouse: bool = true) -> void:
	mode = "observe"
	current_view_id = str(data.get("id", "observe"))
	camera.position = _vec(data.get("position", []), Vector3(0, 17, 8))
	var look_point := _vec(data.get("look_at", []), Vector3(0, camera.position.y, 0))
	if camera.position.distance_to(look_point) > 0.01:
		camera.look_at(look_point)
	body_yaw = camera.rotation.y
	body_pitch = camera.rotation.x
	location_label.text = str(data.get("name", "暗层观察点")) + " · 保持结构净空"
	_set_pointer_capture(capture_mouse)
	_update_mode_ui()
	_show_toast("观察点模式：保留低矮暗层与斜撑，选择明层即可返回步行。", 5)

func _return_entrance() -> void:
	current_view_id = "entrance"
	player.position = _entrance_position()
	player.velocity = Vector3.ZERO
	last_safe_position = player.position
	body_yaw = 0
	body_pitch = 0.22
	mode = "walk"
	_set_pointer_capture(true)
	location_label.text = "庭院入口 · 步行探索"
	_update_mode_ui()

func _toggle_structure() -> void:
	show_structure = not show_structure
	if model:
		_set_envelope_visibility(model, not show_structure)
	_show_toast("结构视图：屋面与墙体已隐藏，碰撞仍保留。" if show_structure else "完整建筑外观已恢复。")

func _set_envelope_visibility(node: Node, visible_value: bool) -> void:
	var lower_name := str(node.name).to_lower()
	if node is MeshInstance3D and (lower_name.begins_with("roof") or lower_name.begins_with("tile") or lower_name.begins_with("wall") or lower_name.begins_with("plaque")):
		node.visible = visible_value
	for child in node.get_children():
		_set_envelope_visibility(child, visible_value)

func _setup_game_anchors() -> void:
	game_root = Node3D.new()
	game_root.name = "ListenAndLight_DesignAnchors"
	add_child(game_root)
	var anchors: Array = manifest.get("game_anchors", [])
	for data in anchors:
		var kind := str(data.get("kind", "inspect"))
		var marker := Marker3D.new()
		marker.name = str(data.get("id", "Anchor"))
		marker.position = _vec(data.get("position", []))
		marker.set_meta("kind", kind)
		marker.set_meta("label", str(data.get("label", marker.name)))
		marker.set_meta("base_y", float(data.get("base_y", marker.position.y - 1.3)))
		game_root.add_child(marker)
		game_nodes[marker.name] = marker
		var label := Label3D.new()
		label.font = ui_font
		label.text = str(data.get("label", marker.name)).replace(" · ", "\n")
		label.font_size = 42
		label.pixel_size = 0.0025
		label.visibility_range_begin = 1.5
		match kind:
			"mirror":
				label.position.y = 0.62
			"listen":
				label.position.y = -1.10
			"observe":
				label.position.y = -0.48
			_:
				label.position.y = 0.55
		label.modulate = GOLD
		label.outline_modulate = Color(0.02, 0.04, 0.03)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = false
		marker.add_child(label)
		if kind == "mirror":
			_make_mirror(marker)
		elif kind in ["sound", "sound_source", "sounder"]:
			_make_sounder(marker)
		else:
			var mesh := MeshInstance3D.new()
			var ring := TorusMesh.new()
			ring.inner_radius = 0.30
			ring.outer_radius = 0.34
			mesh.mesh = ring
			mesh.material_override = _material(GOLD, 0.6)
			mesh.visibility_range_begin = 0.65
			if kind == "listen":
				mesh.position.y = -1.57
			elif kind == "observe":
				mesh.position.y = -0.93
			marker.add_child(mesh)
	_orient_mirrors()
	game_root.visible = false

func _material(color: Color, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.65 if metallic < 0.5 else 0.25
	return material

func _mesh_box(parent: Node3D, dimensions: Vector3, pos: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh.mesh = box
	mesh.position = pos
	mesh.material_override = material
	parent.add_child(mesh)
	return mesh

func _make_mirror(parent: Node3D) -> void:
	var bronze := _material(Color(0.36, 0.22, 0.10), 0.65)
	var stand_height: float = parent.position.y - float(parent.get_meta("base_y", parent.position.y - 1.3))
	_mesh_box(parent, Vector3(0.68, 0.06, 0.50), Vector3(0, -stand_height + 0.03, 0), bronze)
	_mesh_box(parent, Vector3(0.05, stand_height, 0.05), Vector3(0, -stand_height / 2.0, 0), bronze)
	var frame := _mesh_box(parent, Vector3(0.74, 0.86, 0.055), Vector3.ZERO, bronze)
	frame.name = "MirrorPlate"
	var reflective := _material(Color(0.62, 0.70, 0.71), 0.88)
	_mesh_box(frame, Vector3(0.65, 0.77, 0.02), Vector3(0, 0, 0.037), reflective)

func _orient_mirrors() -> void:
	if not game_nodes.has("mirror_1") or not game_nodes.has("mirror_2") or not game_nodes.has("sound_target"):
		return
	var first: Node3D = game_nodes["mirror_1"]
	var second: Node3D = game_nodes["mirror_2"]
	var target: Node3D = game_nodes["sound_target"]
	var incoming := -sun.global_basis.z.normalized()
	var middle := first.global_position.direction_to(second.global_position)
	var outgoing := second.global_position.direction_to(target.global_position)
	var first_normal := (incoming - middle).normalized()
	var second_normal := (middle - outgoing).normalized()
	(first.get_node("MirrorPlate") as Node3D).look_at(first.global_position + first_normal, Vector3.UP, true)
	(second.get_node("MirrorPlate") as Node3D).look_at(second.global_position + second_normal, Vector3.UP, true)

func _make_sounder(parent: Node3D) -> void:
	var wood := _material(Color(0.26, 0.13, 0.065))
	_mesh_box(parent, Vector3(0.65, 0.06, 0.34), Vector3(0, -0.77, 0), wood)
	_mesh_box(parent, Vector3(0.045, 1.05, 0.045), Vector3(-0.26, -0.245, 0), wood)
	_mesh_box(parent, Vector3(0.045, 1.05, 0.045), Vector3(0.26, -0.245, 0), wood)
	_mesh_box(parent, Vector3(0.59, 0.05, 0.045), Vector3(0, 0.28, 0), wood)
	_mesh_box(parent, Vector3(0.38, 0.34, 0.045), Vector3.ZERO, _material(Color(0.44, 0.25, 0.11)))
	var hammer := Node3D.new()
	hammer.position = Vector3(0, 0.24, 0.10)
	parent.add_child(hammer)
	_mesh_box(hammer, Vector3(0.05, 0.38, 0.05), Vector3(0, -0.19, 0), wood)
	sound_hammers.append(hammer)
	var audio := AudioStreamPlayer3D.new()
	audio.name = "OriginalSynthesizedWoodKnock"
	audio.position = Vector3.ZERO
	audio.unit_size = 4.0
	audio.max_distance = 45.0
	audio.volume_db = -7
	if ResourceLoader.exists("res://assets/audio/wood_knock.wav"):
		audio.stream = load("res://assets/audio/wood_knock.wav")
	parent.add_child(audio)
	sound_nodes.append(audio)

func _toggle_game() -> void:
	show_game = not show_game
	game_root.visible = show_game
	if not show_game:
		sound_preview = false
		for sound in sound_nodes:
			sound.stop()
		for hammer in sound_hammers:
			hammer.rotation.x = 0.0
	_show_toast("听声借光 · 设计锚点与独立道具已显示，按 E 查看玩法。" if show_game else "已隐藏游戏设计道具。", 5)

func _toggle_sound_preview() -> void:
	# Called directly by the UI button: the first play() remains in the user gesture.
	show_game = true
	game_root.show()
	sound_preview = not sound_preview
	sound_elapsed = 0.0
	for index in range(sound_nodes.size()):
		if sound_preview:
			_strike_sound(index)
		else:
			sound_nodes[index].stop()
			if index < sound_hammers.size():
				sound_hammers[index].rotation.x = 0.0
	_show_toast("木响试听已开启。请选择明二层或相邻暗层观察点。" if sound_preview else "木响试听已停止。", 5)

func _strike_sound(index: int) -> void:
	sound_nodes[index].play()
	if index < sound_hammers.size():
		sound_hammers[index].rotation.x = -0.55

func _update_sound_preview(delta: float) -> void:
	if not sound_preview:
		return
	var previous_time := sound_elapsed
	sound_elapsed += delta
	for index in range(sound_nodes.size()):
		var beats: Array = [0.0, 0.35, 1.8] if index == 0 else [0.0, 0.9, 1.8]
		for beat in beats:
			var before_cycle := int(floor((previous_time - float(beat)) / 6.0))
			var after_cycle := int(floor((sound_elapsed - float(beat)) / 6.0))
			if after_cycle > before_cycle:
				_strike_sound(index)
		if index < sound_hammers.size():
			sound_hammers[index].rotation.x = move_toward(sound_hammers[index].rotation.x, 0, delta * 3.2)

func _style(bg: Color, border: Color = Color(0.22, 0.30, 0.25, 0.5), padding: int = 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	return box

func _label(text: String, size: int, color: Color = INK) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 36
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_stylebox_override("normal", _style(Color(0.09, 0.13, 0.11, 0.9)))
	button.add_theme_stylebox_override("hover", _style(Color(0.18, 0.23, 0.19, 0.96), GOLD))
	button.add_theme_stylebox_override("pressed", _style(Color(0.27, 0.29, 0.20, 0.98), GOLD))
	button.pressed.connect(callback)
	return button

func _build_ui() -> void:
	overlay = CanvasLayer.new()
	add_child(overlay)
	ui_root = Control.new()
	ui_root.name = "ExplorationUI"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = ui_font
	ui_root.theme = theme
	overlay.add_child(ui_root)
	var top := PanelContainer.new()
	top.position = Vector2(28, 26)
	top.size = Vector2(304, 150)
	top.add_theme_stylebox_override("panel", _style(PANEL, Color(0.3, 0.35, 0.28, 0.65), 20))
	ui_root.add_child(top)
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 6)
	top.add_child(title_box)
	title_box.add_child(_label("YINGXIAN  /  TIMBER & LIGHT", 11, GOLD))
	title_box.add_child(_label("应县木塔", 36))
	title_box.add_child(_label("五明四暗 · 八角叠构", 15, MUTED))
	status_label = _label("公开资料比例复原", 11, MUTED)
	title_box.add_child(status_label)
	var floor_panel := PanelContainer.new()
	floor_panel.position = Vector2(28, 204)
	floor_panel.custom_minimum_size.x = 220
	floor_panel.add_theme_stylebox_override("panel", _style(PANEL, Color(0.25, 0.3, 0.24, 0.5), 16))
	ui_root.add_child(floor_panel)
	var floor_box := VBoxContainer.new()
	floor_box.add_theme_constant_override("separation", 7)
	floor_panel.add_child(floor_box)
	floor_box.add_child(_label("登塔 / 空间导航", 12, GOLD))
	var floors: Array = manifest.get("floors", [])
	var observations: Array = manifest.get("observations", [])
	for i in range(floors.size() - 1, -1, -1):
		var data: Dictionary = floors[i]
		var button := _button("%s   ·   步行" % str(data.get("name", "明层")), func(): _goto_floor(data))
		floor_box.add_child(button)
		floor_buttons.append(button)
		if i > 0 and i - 1 < observations.size():
			var observation: Dictionary = observations[i - 1]
			var observe_button := _button("  %s   ◦" % str(observation.get("name", "暗层")), func(): _goto_observation(observation))
			observe_button.add_theme_color_override("font_color", MUTED)
			observe_button.add_theme_font_size_override("font_size", 12)
			observe_button.custom_minimum_size.y = 28
			floor_box.add_child(observe_button)
	floor_box.add_child(_button("返回庭院入口", _return_entrance))
	var actions := VBoxContainer.new()
	actions.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	actions.position = Vector2(-238, 26)
	actions.custom_minimum_size.x = 210
	actions.add_theme_constant_override("separation", 8)
	ui_root.add_child(actions)
	mode_button = _button("进入步行  ↗", _toggle_mode)
	actions.add_child(mode_button)
	actions.add_child(_button("结构视图  /  C", _toggle_structure))
	actions.add_child(_button("听声借光  /  G", _toggle_game))
	actions.add_child(_button("设计说明  /  E", _show_game_detail))
	var bottom := PanelContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 28
	bottom.offset_right = -28
	bottom.offset_top = -88
	bottom.offset_bottom = -22
	bottom.add_theme_stylebox_override("panel", _style(PANEL, Color(0.25, 0.3, 0.24, 0.5), 12))
	ui_root.add_child(bottom)
	var bottom_box := VBoxContainer.new()
	bottom_box.add_theme_constant_override("separation", 4)
	bottom.add_child(bottom_box)
	location_label = _label("全塔 · 环绕观察", 16)
	bottom_box.add_child(location_label)
	help_label = _label("拖动环绕   滚轮缩放   %s 步行   H 隐藏界面" % _mode_key(), 12, MUTED)
	bottom_box.add_child(help_label)
	toast_label = _label("", 14, Color(1, 0.9, 0.65))
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.offset_left = -460
	toast_label.offset_right = 460
	toast_label.offset_top = -136
	toast_label.offset_bottom = -108
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	toast_label.add_theme_constant_override("shadow_offset_x", 1)
	toast_label.add_theme_constant_override("shadow_offset_y", 1)
	ui_root.add_child(toast_label)
	_build_detail_panel()

func _build_detail_panel() -> void:
	detail_panel = PanelContainer.new()
	detail_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	detail_panel.offset_left = -320
	detail_panel.offset_right = 320
	detail_panel.offset_top = -260
	detail_panel.offset_bottom = 260
	detail_panel.add_theme_stylebox_override("panel", _style(Color(0.04, 0.07, 0.06, 0.98), GOLD, 28))
	ui_root.add_child(detail_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	detail_panel.add_child(box)
	box.add_child(_label("听声借光", 30))
	box.add_child(_label("玩法设计预览 · 当前交付为场景与交互预留", 13, GOLD))
	detail_body = RichTextLabel.new()
	detail_body.bbcode_enabled = true
	detail_body.custom_minimum_size = Vector2(570, 300)
	detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_body.add_theme_font_size_override("normal_font_size", 16)
	detail_body.add_theme_color_override("default_color", INK)
	detail_body.text = "[b]听声定位 → 引光探查 → 对照动作 → 记录发现[/b]\n\n两件独立木响器藏于相邻暗层。目标节奏是“两下快敲，停顿，再一下”；另一件均匀敲击。声音提示位置，借光看清敲击动作，才能确认对象。\n\n首段预留：两个听音点、两面独立镜架、两件木响器和一个暗层观察点。镜架与道具均为创作，不移动柱梁与斜撑。\n\n[b]当前可查看道具布置、切换楼层、试听原创合成木敲击声。[/b] 完整光路判定、任务进度与完成反馈留作后续可玩原型。\n\n模型为公开资料支持的比例复原；楼梯连接及部分室内细节为数字推演。"
	box.add_child(detail_body)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)
	buttons.add_child(_button("显示设计道具", func():
		show_game = true
		game_root.show()
		detail_panel.hide()
	))
	buttons.add_child(_button("试听 / 停止木响", _toggle_sound_preview))
	buttons.add_child(_button("关闭", func(): detail_panel.hide()))
	detail_panel.hide()

func _show_game_detail() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	detail_panel.show()

func _show_toast(message: String, seconds: float = 4.0) -> void:
	if toast_label:
		toast_label.text = message
		toast_label.show()
		toast_time = seconds

func _save_screenshot() -> void:
	var image := get_viewport().get_texture().get_image()
	var path := "user://pagoda_%s.png" % Time.get_datetime_string_from_system().replace(":", "-")
	var result := image.save_png(path)
	if result == OK:
		_show_toast("截图已保存至 " + ProjectSettings.globalize_path(path), 6)
	print("SCREENSHOT: ", ProjectSettings.globalize_path(path))

func _capture_and_exit() -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var result := image.save_png(capture_path)
	print("CAPTURE %s result=%d frames=%d image_pixels=%s window=%s logical_canvas=%s scale_3d=%.2f" % [capture_path, result, rendered_frames, image.get_size(), get_window().size, get_viewport().get_visible_rect().size, get_viewport().scaling_3d_scale])
	if capture_expected_size != Vector2i.ZERO and image.get_size() != capture_expected_size:
		push_error("Capture size mismatch: expected %s, actual %s. This is not a verified 1080p sample." % [capture_expected_size, image.get_size()])
		result = ERR_INVALID_DATA
	if benchmark_frames > 0:
		print("FPS_SAMPLES count=%d average=%.1f minimum=%.1f maximum=%.1f renderer=%s" % [benchmark_frames, benchmark_sum_fps / benchmark_frames, benchmark_min_fps, benchmark_max_fps, ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	get_tree().quit(0 if result == OK else 1)
