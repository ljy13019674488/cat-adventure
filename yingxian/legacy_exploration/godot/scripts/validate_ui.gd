extends SceneTree
## Headless layout and font audit; does not verify graphics or GPU performance.

var outside: Array[String] = []
var missing_glyphs: Array[String] = []
var current_case := ""
var scanned_controls := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# A headless root Window is a 64x64 dummy. Explicit SubViewports avoid
	# accidentally auditing the 1440x1440 expanded canvas derived from it.
	for target_size in [Vector2i(1440, 900), Vector2i(1600, 900)]:
		await _audit_size(target_size)
	print("UI_LAYOUT: ", "PASS" if outside.is_empty() and missing_glyphs.is_empty() else "FAIL")
	for issue in outside:
		push_error(issue)
	for issue in missing_glyphs:
		push_error(issue)
	quit(0 if outside.is_empty() and missing_glyphs.is_empty() else 1)

func _audit_size(target_size: Vector2i) -> void:
	current_case = "%dx%d" % [target_size.x, target_size.y]
	scanned_controls = 0
	var viewport := SubViewport.new()
	viewport.name = "Audit_" + current_case
	viewport.size = target_size
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var scene: Variant = load("res://main.tscn").instantiate()
	viewport.add_child(scene)
	for step in range(5):
		await process_frame
	print("UI_CASE %s viewport_size=%s visible_rect=%s ui_rect=%s" % [current_case, viewport.size, viewport.get_visible_rect(), scene.ui_root.get_global_rect()])
	var bounds := Rect2(Vector2.ZERO, Vector2(target_size))
	if scene.ui_root.get_global_rect().size.distance_to(bounds.size) > 0.1:
		outside.append("%s: root UI does not match the requested audit size" % current_case)
	_scan(scene.ui_root, bounds)
	scene._show_game_detail()
	for step in range(5):
		await process_frame
	_scan(scene.detail_panel, bounds)
	var font: Font = scene.ui_root.theme.default_font
	var missing := ""
	for character in "应县木塔听声借光明暗层探索":
		if not font.has_char(character.unicode_at(0)):
			missing += character
	print("UI_FONT %s Chinese missing characters: %s; scanned_controls=%d" % [current_case, missing if not missing.is_empty() else "none", scanned_controls])
	if not missing.is_empty():
		missing_glyphs.append("%s: missing Chinese glyphs %s" % [current_case, missing])
	if scanned_controls < 10:
		outside.append("%s: insufficient visible controls checked (%d)" % [current_case, scanned_controls])
	viewport.queue_free()
	await process_frame

func _scan(node: Node, bounds: Rect2) -> void:
	if node is Control and node.is_visible_in_tree():
		scanned_controls += 1
		var rect: Rect2 = node.get_global_rect()
		if not bounds.grow(2.0).encloses(rect):
			outside.append("%s: control outside root bounds: %s %s" % [current_case, node.get_path(), rect])
	for child in node.get_children():
		_scan(child, bounds)
