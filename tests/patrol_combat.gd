extends "res://tests/game_test_tree.gd"

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	failures += int(not ok)

func slab(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	body.position = at
	return body

func run() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	arena.add_child(slab(Vector3(0, -.3, 0), Vector3(4, .6, 3)))
	var patrol_script: GDScript = load("res://scripts/enemy.gd")
	var scout = patrol_script.new()
	scout.position.y = .76
	arena.add_child(scout)
	scout.set_physics_process(false)
	var operator: PackedScene = load("res://scenes/actors/riftcore_player.tscn")
	var hidden = operator.instantiate()
	hidden.position = Vector3(4, .9, 0)
	arena.add_child(hidden)
	hidden.set_physics_process(false)
	var visible = operator.instantiate()
	visible.position = Vector3(-5, .9, 0)
	arena.add_child(visible)
	visible.set_physics_process(false)
	var wall := slab(Vector3(2.25, 1.1, 0), Vector3(.5, 2.2, 3))
	arena.add_child(wall)
	await physics_frame
	await physics_frame

	var party := Array([hidden, visible], TYPE_OBJECT, &"CharacterBody3D", hidden.get_script())
	scout.target = hidden
	scout.select_squad_target(party, .3)
	check(scout.target == visible, "Patrol targets the visible operator when the closer operator is behind a wall")
	scout.target = hidden
	check(not scout.update_sight(.2), "A solid wall hides an operator")
	scout.prepare_shot()
	check(scout.shot_windup == 0.0, "A blocked lane cannot start a shot")

	scout.target = visible
	scout.direction = -1.0
	scout.prepare_shot()
	check(scout.shot_windup > 0.0, "A clear lane starts the firing tell")
	var aim_before: Vector3 = scout.locked_aim
	visible.position.y += 1.0
	await physics_frame
	scout.release_shot()
	check(scout.attacks_launched == 1 and scout.locked_aim == aim_before, "A player dodge does not change the aim after the firing tell")
	scout.prepare_shot()
	wall.position.x = -2.25
	await physics_frame
	await physics_frame
	scout.release_shot()
	check(scout.attacks_launched == 1, "A wall that closes after the tell suppresses the shot")

	wall.queue_free()
	await physics_frame
	await physics_frame
	scout.prepare_shot()
	scout.take_damage(5.0, visible.global_position)
	check(scout.shot_windup == 0.0, "A damaging hit interrupts a patrol windup")

	scout.stagger_left = 0.0
	scout.shot_windup = 0.0
	scout.last_seen_x = -1.65
	scout.alert_left = .9
	check(scout.walk_speed(true, -1.65) > 0.0, "A scout backs off from a close operator")
	scout.variant = patrol_script.Variant.QUAD
	scout.last_seen_x = -4.0
	check(scout.walk_speed(true, -4.0) < 0.0, "A quadruped closes toward the operator")
	scout.variant = patrol_script.Variant.TURRET
	check(is_zero_approx(scout.walk_speed(true, -4.0)), "A turret stays planted")

	scout.variant = patrol_script.Variant.FLYER
	scout.patrol_model = 4
	var shot_vectors: Array[Vector3] = []
	scout.shot_fired.connect(func(shot): shot_vectors.append(shot.direction))
	scout.locked_aim = Vector3.LEFT
	scout.fire_at_player()
	check(shot_vectors.size() == 2 and shot_vectors.all(func(heading: Vector3): return heading.x < 0.0 and heading.y < 0.0),
		"A left-facing flyer still angles its spread downward")

	scout.variant = patrol_script.Variant.SCOUT
	scout.target = null
	scout.alert_left = 0.0
	scout.set_physics_process(true)
	var stayed_on_deck := true
	for tick in 230:
		await physics_frame
		stayed_on_deck = stayed_on_deck and absf(scout.position.x) < 1.9 and scout.position.y > .5
	check(stayed_on_deck, "The patrol reverses at both unsupported deck edges")
	arena.queue_free()
	await process_frame
	finish(int(failures > 0))
