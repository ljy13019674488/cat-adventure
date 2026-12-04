extends SceneTree
## Physics traversal from courtyard through entrance, and all four stair connections.
## Run with --headless --fixed-fps 60 --script res://scripts/validate_stairs.gd.

var scene: Variant
var errors: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	scene.set_physics_process(false)
	var floors: Array = scene.manifest.get("floors", [])
	scene.player.position = scene._entrance_position()
	scene.player.velocity = Vector3.ZERO
	for settle in range(20):
		_step(Vector3.ZERO)
		await physics_frame
	var entry_route: Array[Vector3] = [Vector3(0, 0, 28.2), Vector3(0, 4.4, 17.5), Vector3(0, 4.4, 8.2)]
	var entry_ok := true
	for point in entry_route:
		var reached: bool = await _walk_to(point)
		if not reached:
			entry_ok = false
			errors.append("Entrance stairs blocked: position=%s target=%s" % [scene.player.position, point])
			break
	print("COURTYARD -> MING1: %s final_position=%s" % ["PASS" if entry_ok else "FAIL", scene.player.position])
	for i in range(floors.size() - 1):
		var bottom: float = floors[i].elevation
		var top: float = floors[i + 1].elevation
		var middle: float = (bottom + top) / 2.0
		scene.player.position = Vector3(-9, bottom + 0.12, 4.2)
		scene.player.velocity = Vector3.ZERO
		for settle in range(20):
			_step(Vector3.ZERO)
			await physics_frame
		var route: Array[Vector3] = [Vector3(-9, middle, -4.65), Vector3(-7, middle, -4.65), Vector3(-7, top, 4.75), Vector3(-7, top, 5.6)]
		var route_ok := true
		for point in route:
			var reached: bool = await _walk_to(point)
			if not reached:
				route_ok = false
				errors.append("Stair %d blocked: position=%s target=%s" % [i + 1, scene.player.position, point])
				break
		print("STAIR %d -> %d: %s final_position=%s" % [i + 1, i + 2, "PASS" if route_ok else "FAIL", scene.player.position])
	print("STAIR_VALIDATION: ", "PASS" if errors.is_empty() else "FAIL")
	for message in errors:
		push_error(message)
	scene.queue_free()
	quit(0 if errors.is_empty() else 1)

func _walk_to(target: Vector3) -> bool:
	for tick in range(900):
		var offset: Vector3 = target - scene.player.position
		var horizontal := Vector3(offset.x, 0, offset.z)
		if horizontal.length() < 0.09:
			return absf(offset.y) < 0.35
		_step(horizontal.normalized() * minf(2.5, horizontal.length() * 15.0))
		await physics_frame
	for index in range(scene.player.get_slide_collision_count()):
		var collision: KinematicCollision3D = scene.player.get_slide_collision(index)
		print("STAIR_BLOCKER collider=%s normal=%s position=%s" % [collision.get_collider().name, collision.get_normal(), collision.get_position()])
	return false

func _step(desired: Vector3) -> void:
	scene.player.velocity.x = desired.x
	scene.player.velocity.z = desired.z
	if scene.player.is_on_floor():
		scene.player.velocity.y = -0.05
	else:
		scene.player.velocity.y -= 18.0 / 60.0
	scene.player.move_and_slide()
