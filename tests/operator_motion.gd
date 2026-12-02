extends "res://tests/game_test_tree.gd"

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func ticks(count: int) -> void:
	for index in count:
		await physics_frame

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	failures += int(not ok)

func run() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	var slab := StaticBody3D.new()
	slab.position.y = -.3
	arena.add_child(slab)
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(85, .6, 3.0)
	floor_shape.shape = box
	slab.add_child(floor_shape)
	var scene: PackedScene = load("res://scenes/actors/riftcore_player.tscn")
	var actor = scene.instantiate()
	actor.position.y = .90
	actor.remote_input = true
	arena.add_child(actor)
	await ticks(19)
	actor.remote_axis.x = .38
	await ticks(23)
	var animation: AnimationPlayer = actor.animation_player
	check(actor.current_animation == "walk", "Light stick tilt transitions to the walk cycle")
	var phase := animation.current_animation_position / animation.current_animation_length
	actor.remote_axis.x = 1.0
	await ticks(2)
	var running_phase := animation.current_animation_position / animation.current_animation_length
	check(actor.current_animation == "run" and absf(phase - running_phase) < .15, "Walk-to-run preserves stride phase")
	actor.remote_axis.x = -1.0
	await ticks(2)
	check(actor.facing == -1.0 and absf(actor.model_root.rotation.y) < 1.55, "Turn input updates direction immediately with a blended pose")
	actor.remote_axis.x = 1.0
	await ticks(12)
	actor.remote_pressed[&"dash"] = true
	await ticks(2)
	check(actor.current_animation == "slide" and actor.grounded(), "Ground dash immediately uses the low slide pose")
	await ticks(43)
	actor.remote_pressed[&"jump"] = true
	actor.remote_held[&"jump"] = true
	await ticks(2)
	check(actor.current_animation == "jump" and actor.velocity.y > 0.0, "The jump pose starts at liftoff")
	actor.remote_pressed[&"dash"] = true
	await ticks(2)
	check(actor.current_animation == "dash" and not actor.grounded(), "Air dash switches to the airborne pose")
	await ticks(62)
	actor.saber_equipped = true
	actor.perform_melee()
	await ticks(3)
	check(actor.current_animation == "saber_cut" and actor.velocity.x > 1.0, "A saber cut keeps the operator moving")

	var vine = load("res://scripts/jungle_swing_vine.gd").new()
	vine.position = Vector3(26, 9, 0)
	arena.add_child(vine)
	var grip: Vector3 = vine.hang_at(0.0)
	var approach := grip + Vector3(-.72, -.10, 0)
	actor.reset_predicted_position(approach, Vector3.ZERO, 1.0)
	actor.remote_axis = Vector2(0, 1)
	await ticks(2)
	check(actor.jungle_vine == vine and actor.position.distance_to(approach) < .31, "Vine grabs blend in from the operator position")
	await ticks(25)
	check(actor.position.distance_to(vine.hang_at(actor.jungle_swing_time)) < .04, "The operator catches up to the live swing arc")
	check(absf(vine.links.front().rotation.z - vine.links.back().rotation.z) > .09 and absf(vine.bend) > .09,
		"The vine bends as the grip swings")
	check(actor.climb_pose.vine_swing and actor.climb_pose.influence > .90, "The operator settles into the two-handed vine pose")
	actor.remote_pressed[&"jump"] = true
	await ticks(2)
	check(not is_instance_valid(actor.jungle_vine) and actor.velocity.x > 7.0 and actor.current_animation == "jump",
		"Release immediately carries vine momentum into the jump pose")

	arena.queue_free()
	await process_frame
	finish(int(failures > 0))
