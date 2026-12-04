extends SceneTree
## Run after importing: Godot --headless --path godot --script res://scripts/validate_scene.gd

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not ResourceLoader.exists("res://assets/pagoda.glb"):
		push_error("Missing imported architecture: assets/pagoda.glb")
		quit(1)
		return
	var scene: Variant = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	await physics_frame
	var floors: Array = scene.manifest.get("floors", [])
	var observations: Array = scene.manifest.get("observations", [])
	_check(floors.size() == 5, "Five clear floors")
	_check(observations.size() == 4, "Four hidden-floor viewpoints")
	_check(scene.model != null, "Architecture imported")
	_check(_count_static(scene.model) > 0, "Static collision bodies imported")
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for floor_data in floors:
		var spawn: Vector3 = scene._vec(floor_data.get("spawn", []))
		var query := PhysicsRayQueryParameters3D.create(spawn + Vector3.UP * 0.35, spawn - Vector3.UP * 1.5)
		query.exclude = [scene.player.get_rid()]
		var hit: Dictionary = space.intersect_ray(query)
		_check(not hit.is_empty(), "Floor support at %s" % str(floor_data.get("id", "?")))
		if not hit.is_empty():
			_check(hit.normal.y > 0.5, "Walkable normal at %s" % str(floor_data.get("id", "?")))
		scene._goto_floor(floor_data, false)
		for step in range(30):
			await physics_frame
		_check(scene.player.is_on_floor(), "Character settled on %s" % str(floor_data.get("id", "?")))
		_check(absf(scene.player.position.y - spawn.y) < 0.6, "Character retained floor height at %s" % str(floor_data.get("id", "?")))
	for observation in observations:
		var position: Vector3 = scene._vec(observation.get("position", []))
		var look_at: Vector3 = scene._vec(observation.get("look_at", []))
		_check(position.distance_to(look_at) > 0.5, "Usable view direction at %s" % str(observation.get("id", "?")))
		var sphere := SphereShape3D.new()
		sphere.radius = 0.07
		var overlap := PhysicsShapeQueryParameters3D.new()
		overlap.shape = sphere
		overlap.transform = Transform3D(Basis.IDENTITY, position)
		overlap.exclude = [scene.player.get_rid()]
		_check(space.intersect_shape(overlap, 1).is_empty(), "Camera not inside collision at %s" % str(observation.get("id", "?")))
	_check(scene.game_nodes.size() >= 6, "Game design anchors present")
	_check(scene.sound_nodes.size() == 2, "Two independent sound sources")
	if scene.game_nodes.has("mirror_1") and scene.game_nodes.has("mirror_2") and scene.game_nodes.has("sound_target"):
		var first: Vector3 = scene.game_nodes["mirror_1"].global_position
		var second: Vector3 = scene.game_nodes["mirror_2"].global_position
		var target: Vector3 = scene.game_nodes["sound_target"].global_position
		_check(_clear_segment(space, first, second, scene.player.get_rid()), "Reserved light segment: first mirror to second")
		_check(_clear_segment(space, second, target, scene.player.get_rid()), "Reserved light segment: second mirror to target")
	print("SCENE_VALIDATION: %s" % ("PASS" if failures.is_empty() else "FAIL"))
	for message in failures:
		push_error(message)
	scene.queue_free()
	quit(0 if failures.is_empty() else 1)

func _count_static(node: Node) -> int:
	if node == null:
		return 0
	var count := 1 if node is StaticBody3D else 0
	for child in node.get_children():
		count += _count_static(child)
	return count

func _clear_segment(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude_rid: RID) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [exclude_rid]
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		print("LIGHT_PATH_BLOCKER: ", hit.collider.name, " at ", hit.position)
	return hit.is_empty()

func _check(condition: bool, label: String) -> void:
	print("CHECK %s: %s" % [label, "OK" if condition else "FAIL"])
	if not condition:
		failures.append(label)
