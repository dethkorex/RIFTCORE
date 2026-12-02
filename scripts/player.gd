class_name RiftPlayer
extends Combatant

const SUIT_ASSETS := {
	"frost_lance": preload("res://assets/models/mecha_main/RiftcoreFrostRigged.glb"), "tidal_arc": preload("res://assets/models/mecha_main/RiftcoreTidalRigged.glb"),
	"data_lance": preload("res://assets/models/mecha_main/RiftcoreDataRigged.glb"), "gale_edge": preload("res://assets/models/mecha_main/RiftcoreGaleRigged.glb"),
	"chimera_burst": preload("res://assets/models/mecha_main/RiftcoreChimeraRigged.glb"), "singularity_shot": preload("res://assets/models/mecha_main/RiftcoreSingularityRigged.glb"),
}
const SUIT_MUZZLES := {
	"frost_lance": Vector3(-0.49863, 0.65111, 0.04263),
	"tidal_arc": Vector3(-0.50318, 0.64968, -0.00074),
	"data_lance": Vector3(-0.50203, 0.64698, -0.00515),
	"gale_edge": Vector3(-0.51075, 0.64724, -0.03094),
	"chimera_burst": Vector3(-0.50203, 0.64943, 0.02575),
	"singularity_shot": Vector3(-0.49976, 0.64893, 0.06152),
}
const STANDARD_MUZZLE := Vector3(-0.5, 0.65, -0.042)

const PACK_VFX := preload("res://scripts/pack_combat_vfx.gd")

signal energy_changed(current: float, maximum: float)
signal credits_changed(total: int)
signal bolts_picked_up(amount: int)
signal experience_changed(total: int)
signal experience_earned(amount: int)
signal blueprint_found(id: String)
signal salvage_collected(drop: Dictionary)
signal supply_found(id: String)
signal recovered_resources(hp: float, eng: float, display_amount: bool)
signal hurt

const START_HEALTH := 80.0
const START_ENERGY := 75.0
const HEALTH_GAIN_PER_LEVEL := 8.0
const ENERGY_GAIN_PER_LEVEL := 6.0
const LEVEL_HEAL_FRACTION := 0.50
const LEVEL_UP_TINT := Color("ffcb48")
const BOSS_DEBUFFS := ["", "BURN", "VENOM", "FROST", "SHOCK", "SIGNAL JAM", "TURBULENCE", "CORROSION", "GRAVITY LOCK", "MAGNETIZED", "RIFT SILENCE"]
const Catalog := preload("res://scripts/sector_catalog.gd")
signal fell_into_pit
signal shot_fired(projectile: RiftProjectile)
signal weapon_sound(cue: StringName, at: Vector3)
signal melee_performed
signal projectile_deflected(id: int)
signal weapon_changed(title: String)
signal lives_changed(count: int)
signal life_picked_up

var lives := 3
var buster_damage_multiplier := 1.0
var armor_resistance := 0.0
var damage_taken_scale := 1.0
var charge_cost_multiplier := 1.0
var salvage_multiplier := 1.0
var xp_gain_multiplier := 1.0
var healing_pickup_multiplier := 1.0
var recovery_item_multiplier := 1.0
var low_health_resistance := 0.0
var contact_recoil_scale := 1.0
var extra_hit_immunity := 0.0
var impact_energy_fraction := 0.0
var max_health_multiplier := 1.0
var max_energy_multiplier := 1.0
var dash_guard_time := 0.0
var phoenix_recovery := 0.0
var phoenix_spent := false
var standard_shot_speed := 1.0
var charge_time_scale := 1.0
var burn_damage_multiplier := 1.0
var extra_saber_targets := 0
var echo_power := 0.0
var magma_unlocked := false
var thorn_unlocked := false
var thorn_active := false
var magma_active := false
var run_weapon_ids: Array = []
var special_weapon := ""
var base_suit_meshes: Array[MeshInstance3D] = []
var standard_frame_meshes: Array[MeshInstance3D] = []
var alternate_frame_mesh: MeshInstance3D
var operator_frame := ""
var armor_materials: Dictionary = {}
var armor_finish := ""
const SkinKit := preload("res://scripts/operator_skins.gd")
const Frames := preload("res://scripts/operator_frames.gd")
const Paint := preload("res://assets/ui/operator_armor.gdshader")
var fire_suit_mesh: MeshInstance3D
var nature_suit_mesh: MeshInstance3D
var reward_suit_meshes: Dictionary[String, MeshInstance3D] = {}
var reward_coating: ShaderMaterial

const RUN_THRESHOLD := 0.72
const RUN_RELEASE_THRESHOLD := 0.64
const WALK_SPEED_FRACTION := 0.42

@export_group("Movement")
@export var move_speed := 9.0
@export var acceleration := 55.0
@export var air_acceleration := 63.0
@export var air_braking := 43.0
@export var air_reverse_acceleration := 105.0
@export var jump_velocity := 12.5
@export var gravity := 28.0
@export var pit_floor_y := -3.4
@export var fall_gravity_multiplier := 1.42
@export var max_fall_speed := 21.0
@export var coyote_duration := 0.12
@export var jump_buffer_duration := 0.14
@export_group("Dash")
@export var dash_speed := 20.0
@export var dash_duration := 0.18
@export var dash_cooldown := 0.35
@export var dash_energy_cost := 0.0
@export_group("Combat")
@export var fire_interval := 0.115
@export var charge_time := 0.7
@export var base_buster_damage := 18.0
@export var melee_multiplier := 2.5
@export var damage_gain_per_level := 0.11
@export var melee_range := 2.2
@export var melee_cooldown := 0.42

var faction := "player"
var facing := 1.0
var energy := START_ENERGY
var max_energy := START_ENERGY
var credits := 0
var salvage: Dictionary = {}
var recovered_blueprints: Dictionary = {}
var experience := 0
var coyote := 0.0
var jump_buffer := 0.0
var dash_left := 0.0
var dash_elapsed := 0.0
var dash_evade_used := false
var dash_facing := 1.0
var ground_dash := false
var dash_lock := 0.0
var fire_lock := 0.0
var buster_pitch := 0.0
var queued_buster_pitch := 0.0
var shot_buffer_left := 0.0
var queued_charged := false
var queued_pose := false
var combo_hot := false
var saber_equipped := false
const GUARD_HITS := 3
const GUARD_RECOVERY := 10.0
const GUARD_COLORS := [Color("#248fff"), Color("#ffdb38"), Color("#ff424b")]
var guard_hits := 0
var guard_cooldown := 0.0
var guard_stage := 0
var guard_bubble: MeshInstance3D
var guarding := false:
	set(value):
		guarding = value
		if not value and is_instance_valid(guard_bubble):
			guard_bubble.hide()
var melee_lock := 0.0
var run_module := ""
var charged_damage_multiplier := 1.0
var combo_step := 0
var combo_queued := 0
var combo_grace := 0.0
var combo_time := 0.0
var combo_hit_at := 0.0
var combo_hit := false
var combo_facing := 1.0
var combo_duration := 0.0
const SABER_CLIPS := preload("res://assets/animations/rx07_saber_combo.res")
const SWING_CLIPS := [&"saber_cut", &"saber_return", &"slash_finisher"]
const SWING_DURATIONS := [0.26, 0.25, 0.37]
const SWING_IMPACT := [0.52, 0.49, 0.56]
const SWEEP_START := [0.35, 0.32, 0.43]
const SWEEP_END := 0.78
const SABER_CHARGE_TIME := 0.52
var saber_hold := -1.0
var saber_primed := false
var displayed_saber_charge := -1.0
var saber_shell: ShaderMaterial
var saber_glowing := false
var charge_sparks: Node3D
var combo_wave := false
var combo_trail := false
var sword_pivot: Node3D

var air_dash_available := true
var spawn_position := Vector3.ZERO
var model_root: Node3D
var animation_player: AnimationPlayer
var current_animation := ""
var landing_left := 0.0
var crouching := false
var low_profile := false
var contact_recoil := 0.0
var ladder: Node3D
var jungle_vine: Node3D
var jungle_swing_time := 0.0
var jungle_grab_lock := 0.0
var jungle_grab_blend := 1.0
var jungle_grab_origin := Vector3.ZERO
var jungle_release_left := 0.0
var ladder_lock := 0.0
var drop_through: Dictionary = {}
var ladder_support_exception: StaticBody3D
var hatch_floor: StaticBody3D
var wall_side := 0.0
var wall_grace := 0.0
var wall_launch_lock := 0.0
var wall_sliding := false
@export var wall_slide_speed := 2.4
@export var wall_kick_speed := 6.7
@export var wall_kick_height := 13.5
var climb_pose: SkeletonModifier3D
var slide_pose: SkeletonModifier3D
var standing_capsule := CapsuleShape3D.new()
var charge_held := false
var queued_suit_shot := false
var boss_debuff := 0
var debuff_left := 0.0
var debuff_tick := 0.0
var shock_stun := 0.0
var charge_elapsed := 0.0
const ChargingOrb := preload("res://scripts/buster_charge_orb.gd")
const CHARGE_SHELL := preload("res://assets/vfx/buster_charge_shell.gdshader")
var charge_orb: ChargingOrb
var charge_shell: ShaderMaterial
var restore_shell: ShaderMaterial
var restore_glow: Tween
var restore_aura: Node3D
const HEAL_TINT := Color("6fff94")
const ENERGY_TINT := Color("69c7ff")
var full_charge_visual := false
var showcase_projectiles: Node3D
var suit_showcase_active := false
var muzzle_skeleton: Skeleton3D
var muzzle_bone := -1
var popup_head_bone := -1
var muzzle_offset := Vector3.ZERO
var buster_pose: SkeletonModifier3D
var resume_input_guard := 0.0
var sword_follows_hand := false

func _ready() -> void:
	max_health = START_HEALTH
	super._ready()
	floor_snap_length = 0.24
	slide_on_ceiling = false
	floor_max_angle = deg_to_rad(52.0)
	spawn_position = global_position
	build_visuals()
	var collider := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collider and collider.shape is CapsuleShape3D:
		collider.shape = collider.shape.duplicate()
		standing_capsule.radius = collider.shape.radius
		standing_capsule.height = collider.shape.height
	model_root = get_node_or_null("ModelRoot") as Node3D
	animation_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	bind_sword_to_hand()
	bind_cannon_muzzle()
	var skeleton := find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton:
		climb_pose = preload("res://scripts/climb_pose.gd").new()
		climb_pose.influence = 0.0
		skeleton.add_child(climb_pose)
		slide_pose = preload("res://scripts/ground_slide_pose.gd").new()
		slide_pose.influence = 0.0
		skeleton.add_child(slide_pose)
		slide_pose.configure_stride(self, animation_player)
		var swim_pose := preload("res://scripts/swim_pose.gd").new()
		swim_pose.actor=self
		swim_pose.influence=0.0
		skeleton.add_child(swim_pose)
		var board_pose := preload("res://scripts/rocket_board_pose.gd").new()
		board_pose.actor = self
		board_pose.influence = 0.0
		skeleton.add_child(board_pose)
		if buster_pose:
			skeleton.move_child(buster_pose, -1)
		install_suit_meshes(skeleton)
	if animation_player:
		make_locomotion_in_place()
		build_combat_clips()
		build_wall_slide_clip()
		for clip in [&"idle", &"walk", &"run", &"fall"]:
			if animation_player.has_animation(clip):
				animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR

func install_suit_meshes(skeleton: Skeleton3D) -> void:
	for object in skeleton.find_children("*", "MeshInstance3D", true, false):
		var mesh := object as MeshInstance3D
		if mesh.skin:
			base_suit_meshes.append(mesh)
	standard_frame_meshes = base_suit_meshes.duplicate()
	fire_suit_mesh = attach_suit_mesh(skeleton, preload("res://assets/models/mecha_main/RiftcoreFireRigged.glb"))
	nature_suit_mesh = attach_suit_mesh(skeleton, preload("res://assets/models/mecha_main/RiftcoreNatureRigged.glb"))
	reward_suit_meshes["magma_breaker"] = fire_suit_mesh
	reward_suit_meshes["thorn_swarm"] = nature_suit_mesh

func attach_suit_mesh(skeleton: Skeleton3D, suit: PackedScene) -> MeshInstance3D:
	var imported := suit.instantiate() as Node3D
	model_root.add_child(imported)
	var skin: MeshInstance3D
	for object in imported.find_children("*", "MeshInstance3D", true, false):
		var mesh := object as MeshInstance3D
		if not mesh.skin:
			continue
		skin = mesh
		# Both meshes use the exact same RX-07 bind matrices and named bones.
		# Reuse the live skeleton, so swapping never restarts clips or modifiers.
		mesh.reparent(skeleton, true)
		mesh.skeleton = mesh.get_path_to(skeleton)
		mesh.visible = false
		break
	imported.queue_free()
	return skin

func bind_cannon_muzzle() -> void:
	var skeleton := find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	var bone := skeleton.find_bone("mixamorig_RightForeArm")
	if bone < 0:
		return
	muzzle_skeleton = skeleton
	muzzle_bone = bone
	popup_head_bone = skeleton.find_bone("mixamorig_Head")
	# Barrel rim center measured in the imported mesh's rest coordinates.
	muzzle_offset = skeleton.get_bone_global_rest(bone).affine_inverse() * STANDARD_MUZZLE
	if animation_player:
		buster_pose = preload("res://scripts/buster_pose.gd").new()
		buster_pose.muzzle_bone = bone
		buster_pose.muzzle_offset = muzzle_offset
		buster_pose.influence = 0.0
		skeleton.add_child(buster_pose)
		buster_pose.load_poses(animation_player)
		buster_pose.modification_processed.connect(buster_pose.cache_muzzle)

func bind_sword_to_hand() -> void:
	var skeleton := find_child("Skeleton3D", true, false) as Skeleton3D
	var sword := get_node_or_null("SwordPivot") as Node3D
	sword_pivot = sword
	if skeleton == null or sword == null or skeleton.find_bone("mixamorig_LeftHand") < 0:
		return
	var hand := BoneAttachment3D.new()
	hand.bone_name = "mixamorig_LeftHand"
	skeleton.add_child(hand)
	sword.reparent(hand, false)
	# Grip crosses the curled fingers from the pinky toward the thumb.
	# Mixamo local +Y runs along the fingers, so a quarter turn here
	# points the emitter backwards through the fingertips.
	sword.position = Vector3(0.003, 0.086, -0.020)
	sword.rotation = Vector3(0.0, 0.0, 0.10)
	sword.scale = Vector3.ONE * 0.39
	sword_follows_hand = true

func make_locomotion_in_place() -> void:
	var rest := animation_player.get_animation(&"idle")
	for clip in [&"walk", &"run", &"jump"]:
		if rest == null or not animation_player.has_animation(clip):
			continue
		var animation := animation_player.get_animation(clip)
		for track in range(animation.get_track_count()):
			var path := animation.track_get_path(track)
			if animation.track_get_type(track) != Animation.TYPE_POSITION_3D or not String(path).ends_with(":mixamorig_Hips"):
				continue
			var rest_track := rest.find_track(path, Animation.TYPE_POSITION_3D)
			if rest_track < 0:
				continue
			var neutral: Vector3 = rest.track_get_key_value(rest_track, 0)
			for key in range(animation.track_get_key_count(track)):
				var pose: Vector3 = animation.track_get_key_value(track, key)
				pose.x = neutral.x
				pose.z = neutral.z
				if clip == &"jump":
					pose.y = neutral.y
				animation.track_set_key_value(track, key, pose)

func build_visuals() -> void:
	if get_node_or_null("CollisionShape3D") != null:
		return
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.7
	collision.shape = capsule
	add_child(collision)
	var body_mesh := MeshInstance3D.new()
	body_mesh.name = "BodyMesh"
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.42
	capsule_mesh.height = 1.7
	body_mesh.mesh = capsule_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("1678ff")
	mat.metallic = 0.65
	mat.roughness = 0.22
	body_mesh.material_override = mat
	add_child(body_mesh)
	var core := OmniLight3D.new()
	core.name = "CoreLight"
	core.light_color = Color("3ddcff")
	core.light_energy = 2.2
	core.omni_range = 3.5
	add_child(core)

var remote_input := false
var local_prediction := false
var supplies := {}
var recovered_supplies := {}
var quick_profile

func collect_supply(id: String) -> bool:
	if not quick_profile or not quick_profile.collect_field_supply(id, recovered_supplies):
		return false
	supply_found.emit(id)
	return true

func popup_head_position() -> Vector3:
	if is_instance_valid(muzzle_skeleton) and popup_head_bone >= 0:
		return muzzle_skeleton.to_global(muzzle_skeleton.get_bone_global_pose(popup_head_bone).origin) + Vector3.UP * 0.30
	return global_position + Vector3.UP * 1.0

func apply_supply(item: Dictionary) -> void:
	var hp_before := health
	var eng_before := energy
	if item.get("hp", 0) > 0:
		restore_health(item.hp * recovery_item_multiplier)
	if item.get("energy", 0) > 0:
		restore_energy(item.energy * recovery_item_multiplier)
	report_recovery(health - hp_before, energy - eng_before)
	if item.has("stat"):
		supplies[item.stat] = Vector2(item.gain, item.duration)
	RiftAudio.play_effect(&"pickup")

func supply_bonus(stat: String) -> float:
	var active: Vector2 = supplies.get(stat, Vector2.ZERO)
	return active.x if active.y > 0.0 else 0.0

var remote_axis := Vector2.ZERO
var remote_buster_axis := Vector2.INF
var remote_held: Dictionary = {}
var remote_pressed: Dictionary = {}
var remote_released: Dictionary = {}
var controls_suspended := false
var rocket_course: Node3D
var rocket_speed := 0.0
var rocket_seconds := 0.0

func set_controls_suspended(suspended: bool) -> void:
	if controls_suspended == suspended:
		return
	controls_suspended = suspended
	if suspended:
		guarding = false
		cancel_charge()
		shot_buffer_left = 0.0
		jump_buffer = 0.0
		combo_queued = 0
		cancel_saber_charge()
		remote_pressed.clear()
		remote_released.clear()

func movement_axis(negative: StringName, positive: StringName) -> float:
	if controls_suspended:
		return 0.0
	if not remote_input:
		return Input.get_axis(negative, positive)
	return remote_axis.x if positive == &"move_right" else remote_axis.y

func action_held(action: StringName) -> bool:
	if controls_suspended:
		return false
	return remote_held.has(action) if remote_input else Input.is_action_pressed(action)

func action_pressed(action: StringName) -> bool:
	if controls_suspended:
		return false
	return remote_pressed.has(action) if remote_input else Input.is_action_just_pressed(action)

func action_released(action: StringName) -> bool:
	if controls_suspended:
		return false
	return remote_released.has(action) if remote_input else Input.is_action_just_released(action)

func _physics_process(delta: float) -> void:
	update_boss_debuff(delta)
	if not local_prediction and quick_profile != null and health > 0.0:
		for index in 4:
			if action_pressed(StringName("quick_%d" % index)):
				quick_profile.consume_quick(index, self)
	for stat in supplies.keys():
		var effect: Vector2 = supplies[stat]
		effect.y -= delta
		if effect.y <= 0.0:
			supplies.erase(stat)
		else:
			supplies[stat] = effect
	simulate_movement(delta)
	remote_pressed.clear()
	remote_released.clear()

func simulate_movement(delta: float) -> void:
	resume_input_guard = maxf(0.0, resume_input_guard - delta)
	if suit_showcase_active:
		return
	if health <= 0.0:
		guarding = false
		cancel_charge()
		cancel_saber_charge()
		return
	if not local_prediction:
		if action_pressed("melee"):
			switch_combat_mode()
		update_guard(delta, saber_equipped and action_held("guard") and melee_lock <= 0.0 and dash_left <= 0.0 and contact_recoil <= 0.0 and shock_stun <= 0.0 and not wall_sliding and not is_instance_valid(ladder) and not is_instance_valid(rocket_course))
	if is_instance_valid(rocket_course):
		rocket_course.simulate(self,delta)
		return
	var water:=swim_volume()
	if water:
		water.simulate(self,delta)
		return
	var terrain := environment_control()
	if boss_debuff == 8:
		terrain.y *= 1.30
	landing_left = maxf(0.0, landing_left - delta)
	fire_lock = maxf(0.0, fire_lock - delta)
	dash_lock = maxf(0.0, dash_lock - delta)
	var axis := movement_axis("move_left", "move_right")
	if shock_stun > 0.0:
		axis = 0.0
	elif boss_debuff == 6 and not grounded():
		axis *= .53
	if update_jungle_traverse(delta):
		return
	ladder_lock = maxf(0.0, ladder_lock - delta)
	update_wall_contact(delta, axis)
	var stick_crouch := action_held("crouch_stick") and absf(axis) < 0.35
	var wants_crouch := action_held("crouch") or stick_crouch
	var drop_command := grounded() and action_pressed("dash") and (wants_crouch
		or movement_axis("climb_down", "climb_up") <= -0.45)
	var dropping := drop_command and shock_stun <= 0.0 and not is_instance_valid(ladder) and start_platform_drop()
	if not dropping and update_ladder(delta, axis):
		cancel_saber_charge()
		return
	if climb_pose:
		climb_pose.influence = move_toward(climb_pose.influence, 0.0, 0.28)
	if contact_recoil > 0.0:
		contact_recoil = maxf(0.0, contact_recoil - delta)
		axis = 0.0
	if not guarding and dash_left <= 0.0 and absf(axis) > 0.1:
		facing = signf(axis)
	if dropping:
		coyote = 0.0
	elif grounded():
		coyote = coyote_duration
		air_dash_available = true
	else:
		coyote = maxf(0.0, coyote - delta)
	if shock_stun > 0.0:
		jump_buffer = 0.0
	elif action_pressed("jump"):
		jump_buffer = jump_buffer_duration
	else:
		jump_buffer = maxf(0.0, jump_buffer - delta)
	if not drop_command and shock_stun <= 0.0 and boss_debuff != 9 and resume_input_guard <= 0.0 and contact_recoil <= 0.0 and action_pressed("dash") and dash_lock <= 0.0 and (grounded() or air_dash_available):
		if melee_lock > 0.0:
			melee_lock = 0.0
			combo_queued = 0
			combo_grace = 0.0
			cancel_saber_charge()
		guarding = false
		dash_left = dash_duration
		dash_elapsed = 0.0
		dash_evade_used = false
		dash_facing = facing
		ground_dash = grounded()
		dash_lock = dash_cooldown
		RiftAudio.play_effect(&"ground_slide" if ground_dash else &"dash")
		var flash := preload("res://scripts/dash_flash.gd").new()
		get_parent().add_child(flash)
		flash.global_position = global_position
		flash.ignite(facing)
		if not grounded(): air_dash_available = false
	set_crouch(not dropping and wants_crouch and grounded() and dash_left <= 0.0 and jump_buffer <= 0.0)
	if not local_prediction and melee_lock <= 0.0:
		if action_pressed("swap_weapon"):
			cycle_weapon()
		elif action_pressed("previous_suit"):
			cycle_weapon(-1)
	if not local_prediction:
		update_charge(delta)
		update_melee(delta)
	if dash_left > 0.0:
		update_dash(delta, axis)
	if dash_left <= 0.0:
		var accel := acceleration * terrain.x if grounded() else air_acceleration
		if axis * velocity.x < 0.0:
			accel = acceleration * 1.8 * terrain.x if grounded() else air_reverse_acceleration
			if saber_equipped:
				accel *= 1.4
		elif grounded() and absf(axis) < 0.08:
			accel *= 1.20
		elif not grounded() and absf(axis) < 0.08:
			accel = air_braking
		if contact_recoil <= 0.0 and wall_launch_lock <= 0.0:
			var speed_scale := .66 if boss_debuff == 3 else 1.0
			velocity.x = move_toward(velocity.x, 0.0 if crouching else locomotion_speed(axis, move_speed * speed_scale * (1.10 if saber_equipped else 1.0) * (.48 if guarding else 1.0) * (1.0 + supply_bonus("speed"))), accel * delta)
		if not grounded():
			var gravity_scale := fall_gravity_multiplier if velocity.y < 0.0 else 1.0
			velocity.y = maxf(-max_fall_speed * clampf(terrain.y * 1.4, 0.36, 1.0), velocity.y - gravity * gravity_scale * terrain.y * delta)
		velocity.x += terrain.z * delta
		if wall_sliding:
			velocity.y = maxf(velocity.y, -wall_slide_speed)
		if jump_buffer > 0.0 and wall_grace > 0.0 and coyote <= 0.0 and contact_recoil <= 0.0:
			velocity = Vector3(-wall_side * wall_kick_speed, wall_kick_height, 0.0)
			facing = -wall_side
			wall_launch_lock = 0.095
			wall_sliding = false
			wall_grace = 0.0
			jump_buffer = 0.0
		if jump_buffer > 0.0 and coyote > 0.0 and not low_profile and contact_recoil <= 0.0:
			velocity.y = jump_velocity
			jump_buffer = 0.0
			coyote = 0.0
		elif jump_buffer > 0.0 and terrain.w > 0.0 and contact_recoil <= 0.0:
			velocity.y = 8.4
			jump_buffer = 0.0
		if jungle_release_left <= 0.0 and action_released("jump") and not action_held("jump") and velocity.y > 0.0:
			velocity.y *= 0.45
	velocity.z = -global_position.z * 18.0
	for current in get_tree().get_nodes_in_group(&"abyssal_current"):
		current.apply_to(self,delta)
	update_one_way_collisions()
	var was_airborne := not grounded()
	var incoming_velocity := velocity
	var previous_position := global_position
	var previous_hatch := hatch_floor
	hatch_floor = null
	move_and_slide()
	catch_hatch_landing(previous_position, incoming_velocity, previous_hatch)
	apply_ceiling_rebound(incoming_velocity)
	var landing_speed := incoming_velocity.y
	if was_airborne and grounded() and landing_speed < -4.0:
		landing_left = 0.13 if absf(axis) < 0.17 and absf(velocity.x) < 3.0 else 0.065
	for index in range(get_slide_collision_count()):
		var collider := get_slide_collision(index).get_collider()
		if not local_prediction and is_instance_valid(collider) and collider.has_method("damage_on_contact"):
			collider.damage_on_contact(self)
	update_character_visuals(axis, delta)
	if not local_prediction and global_position.y < pit_floor_y:
		die_in_pit()

func update_jungle_traverse(delta: float) -> bool:
	jungle_grab_lock = maxf(0.0, jungle_grab_lock - delta)
	jungle_release_left = maxf(0.0, jungle_release_left - delta)
	if controls_suspended:
		jungle_vine = null
		return false
	if is_instance_valid(jungle_vine):
		var at: Vector3 = jungle_vine.hang_at(jungle_swing_time)
		if global_position.distance_to(at) > 1.45 or shock_stun > 0.0 or contact_recoil > 0.0:
			jungle_vine = null
			return false
		if action_pressed("jump"):
			var angle: float = jungle_vine.angle_at(jungle_swing_time)
			var momentum := smoothstep(-0.35, 0.72, angle)
			velocity = Vector3(lerpf(7.5, 14.0, momentum), lerpf(6.5, 10.75, momentum), 0.0)
			jungle_vine = null
			jungle_grab_lock = 0.28
			jungle_release_left = 0.42
			wall_launch_lock = 0.22
			jump_buffer = 0.0
			coyote = 0.0
			air_dash_available = true
			RiftAudio.play_effect(&"dash")
			# Start the launch this tick without also processing a wall jump.
			update_one_way_collisions()
			move_and_slide()
			update_character_visuals(1.0, delta)
			return true
		jungle_swing_time += delta
		jungle_grab_blend = minf(1.0, jungle_grab_blend + delta / .115)
		var destination := jungle_grab_origin.lerp(jungle_vine.hang_at(jungle_swing_time), ease(jungle_grab_blend, .60))
		var hit := move_and_collide(destination - global_position)
		present_vine_hold(jungle_vine.angle_at(jungle_swing_time), delta)
		if hit:
			jungle_vine = null
			jungle_grab_lock = 0.26
		return true
	if grounded():
		for route in get_tree().get_nodes_in_group(&"jungle_canopy_route"):
			var offset: Vector3 = global_position - route.global_position
			if absf(offset.x) < 0.93 and absf(offset.y - standing_capsule.height * 0.5) < 0.30:
				velocity.y = 19.2
				jungle_release_left = 0.42
				dash_left = 0.0
				jump_buffer = 0.0
				coyote = 0.0
				air_dash_available = true
				route.launch_rider(self)
				update_one_way_collisions()
				move_and_slide()
				update_character_visuals(0.0, delta)
				return true
		return false
	if jungle_grab_lock > 0.0 or shock_stun > 0.0 or movement_axis("climb_down", "climb_up") < 0.4:
		return false
	for vine in get_tree().get_nodes_in_group(&"jungle_swing"):
		var handle: Vector3 = vine.hang_at(0.0)
		if absf(global_position.x - handle.x) > 1.05 or absf(global_position.y - handle.y) > 1.05:
			continue
		var motion := handle - global_position
		if test_move(global_transform, motion):
			continue
		jungle_vine = vine
		jungle_swing_time = 0.0
		jungle_grab_blend = 0.0
		jungle_grab_origin = global_position
		vine.capture(self)
		velocity = Vector3.ZERO
		dash_left = 0.0
		melee_lock = 0.0
		combo_queued = 0
		combo_grace = 0.0
		facing = 1.0
		model_root.rotation.y = PI * 0.5
		cancel_charge()
		cancel_saber_charge()
		play_character_animation("idle", true)
		return true
	return false

func present_vine_hold(angle: float, delta: float) -> void:
	if climb_pose:
		climb_pose.vine_swing = true
		climb_pose.vine_angle = angle
		climb_pose.influence = move_toward(climb_pose.influence, 1.0, delta * 17.0)

func die_in_pit() -> void:
	if health <= 0.0:
		return
	health = 0.0
	cancel_saber_charge()
	clear_boss_debuff()
	cancel_charge()
	health_changed.emit(health, max_health)
	set_physics_process(false)
	set_deferred("collision_layer", 0)
	hide()
	fell_into_pit.emit()

func apply_ceiling_rebound(incoming: Vector3) -> void:
	if incoming.y <= 0.0:
		return
	if not is_on_ceiling():
		var hit_underside := false
		for index in range(get_slide_collision_count()):
			var normal := get_slide_collision(index).get_normal()
			if normal.y < -0.25 and incoming.dot(normal) < 0.0:
				hit_underside = true
				break
		if not hit_underside:
			return
	velocity.y = minf(velocity.y, -2.8)
	jump_buffer = 0.0
	coyote = 0.0

func update_dash(delta: float, axis: float) -> void:
	dash_elapsed += delta
	var blocked := is_on_wall() and get_wall_normal().x * dash_facing < -0.60
	var under_cover := ground_dash and low_profile and standing_blocked()
	var reversing := not under_cover and axis * dash_facing < -0.27
	var released := not under_cover and not action_held("dash") and dash_elapsed >= 0.065
	var at_edge := ground_dash and is_on_floor() and (under_cover or absf(axis) < 0.17) and not has_dash_floor(delta)
	if reversing or released or at_edge or blocked:
		dash_left = 0.0
		velocity.x = 0.0 if at_edge or reversing or blocked else clampf(velocity.x * 0.45, -move_speed, move_speed)
		if reversing:
			facing = signf(axis)
		return
	var steering := lerpf(0.78, 1.0, absf(axis)) if absf(axis) >= 0.17 else 1.0
	var speed := dash_speed * 1.5 if under_cover else lerpf(move_speed, dash_speed, clampf(dash_left / 0.045, 0.0, 1.0))
	velocity = Vector3(dash_facing * speed * steering, 0.0, 0.0)
	dash_left = maxf(delta if under_cover else 0.0, dash_left - delta)
	if dash_left == 0.0:
		velocity.x = clampf(velocity.x, -move_speed, move_speed)

func has_dash_floor(delta: float) -> bool:
	var ahead := global_position + Vector3(dash_facing * (standing_capsule.radius * 0.50 + absf(velocity.x) * delta), -standing_capsule.height * 0.5 + 0.30, 0)
	var ray := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 0.74, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y > 0.5

func swim_volume() -> Node3D:
	for water in get_tree().get_nodes_in_group(&"abyssal_water"):
		if water.contains(global_position): return water
	return null

func environment_control() -> Vector4:
	# Ground grip, gravity, lateral flow, and buoyant jump.
	var result := Vector4(1, 1, 0, 0)
	if is_on_floor():
		for index in get_slide_collision_count():
			var contact := get_slide_collision(index)
			var surface := contact.get_collider() as Node
			if surface and contact.get_normal().y > 0.55 and surface.is_in_group(&"ice_deck"):
				result.x = 0.19
				break
	for zone in get_tree().get_nodes_in_group("terrain_modifier"):
		if not zone.get_overlapping_bodies().has(self):
			continue
		match int(zone.kind):
			0: result.x = minf(result.x, 0.24 / zone.terrain_strength)
			1:
				result.y = 0.46
				result.w = 1.0
				result.z += zone.direction * 13.0 * zone.terrain_strength
			2: result.z += zone.direction * 27.0 * zone.terrain_strength
			3: result.y = 0.47 / zone.terrain_strength
	return result

func grounded() -> bool:
	return is_on_floor() or is_instance_valid(hatch_floor)

func catch_hatch_landing(previous: Vector3, incoming: Vector3, previous_hatch: StaticBody3D) -> void:
	if incoming.y > 0.0 or is_on_floor():
		return
	var half := standing_capsule.height * 0.5
	for deck in get_tree().get_nodes_in_group(&"factory_one_way"):
		if drop_through.has(deck) or not deck.is_visible_in_tree() or not deck.has_meta("hatch_walk_support"):
			continue
		var shape := deck.get_node_or_null("Collider") as CollisionShape3D
		if not shape or shape.disabled:
			continue
		var box := shape.shape as BoxShape3D
		var position_on_hatch := shape.to_local(global_position - Vector3.UP * half)
		var previous_on_hatch := shape.to_local(previous - Vector3.UP * half)
		var top := box.size.y * 0.5
		var half_width := box.size.x * 0.5 + standing_capsule.radius * 0.45
		if absf(position_on_hatch.x) > half_width and deck == previous_hatch:
			var sample := global_position - Vector3.UP * half + Vector3.UP * 0.15
			var query := PhysicsRayQueryParameters3D.create(sample, sample - Vector3.UP * 0.31, collision_mask, [get_rid(), deck.get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty() and hit.normal.dot(Vector3.UP) >= cos(floor_max_angle):
				global_position.y = hit.position.y + half + 0.04
				velocity.y = 0.0
				apply_floor_snap()
				return
		if absf(position_on_hatch.x) > half_width or absf(position_on_hatch.z) > box.size.z * 0.5:
			continue
		if previous_on_hatch.y < top - 0.035 or position_on_hatch.y > top + 0.055:
			continue
		global_position = shape.to_global(Vector3(position_on_hatch.x, top + 0.005, position_on_hatch.z)) + Vector3.UP * half
		velocity.y = 0.0
		hatch_floor = deck
		apply_floor_snap()
		return

func update_one_way_collisions() -> void:
	# Restore the slab once the entire body is clear, including thick catwalks.
	var head_y := global_position.y + standing_capsule.height * 0.5
	for deck in drop_through.keys():
		if not is_instance_valid(deck):
			drop_through.erase(deck)
		elif head_y <= drop_through[deck]:
			remove_collision_exception_with(deck)
			drop_through.erase(deck)
	var exceptions := get_collision_exceptions()
	for deck in get_tree().get_nodes_in_group(&"factory_one_way"):
		var platform := deck as StaticBody3D
		if platform == null:
			continue
		var surface_y := platform.global_position.y
		var slope_allowance := 0.0
		var side_contact := false
		var platform_shape := platform.get_node_or_null("Collider") as CollisionShape3D
		if platform_shape and platform_shape.shape:
			var half_size := one_way_half_size(platform_shape)
			if half_size != Vector3.ZERO:
				var basis := platform_shape.global_basis
				var top := platform_shape.to_global(Vector3(0, half_size.y, 0))
				var normal := basis.z.cross(basis.x).normalized()
				if normal.y < cos(floor_max_angle):
					if exceptions.has(platform):
						remove_collision_exception_with(platform)
					continue
				var relative := global_position - top
				surface_y = top.y - (normal.x * relative.x + normal.z * relative.z) / normal.y
				slope_allowance = standing_capsule.radius * Vector2(normal.x, normal.z).length() / normal.y
				side_contact = not platform.has_meta("hatch_walk_support") and outside_one_way_edge(platform_shape, half_size)
		var soles := global_position.y - standing_capsule.height * 0.5
		var climbing_through := is_instance_valid(ladder) and velocity.y > 0.0 and absf(global_position.x - ladder.global_position.x) < 0.48
		var ascending := velocity.y > 0.0 and soles < surface_y - 0.04 - slope_allowance
		var below := not is_on_floor() and soles < surface_y - 0.20 - slope_allowance
		var hatch := platform.has_meta("hatch_walk_support")
		var pass_below_hatch := hatch and soles < surface_y - 0.18
		var ignore := drop_through.has(platform) or platform == ladder_support_exception or pass_below_hatch or (not hatch and (ascending or below) and (not side_contact or climbing_through))
		if ignore and not exceptions.has(platform):
			add_collision_exception_with(platform)
		elif not ignore and exceptions.has(platform):
			remove_collision_exception_with(platform)

func one_way_half_size(collider: CollisionShape3D) -> Vector3:
	var box := collider.shape as BoxShape3D
	if box:
		return box.size * 0.5
	var perch := collider.shape as CylinderShape3D
	if perch:
		var local_z := collider.to_local(global_position).z
		var edge_x := sqrt(maxf(0.0, perch.radius * perch.radius - local_z * local_z))
		return Vector3(edge_x, perch.height * 0.5, perch.radius)
	return Vector3.ZERO

func outside_one_way_edge(collider: CollisionShape3D, half_size: Vector3) -> bool:
	# Keep the end face solid while the capsule is next to it. The underside
	# still lets the player jump through the middle or climb through a ladder.
	var local := collider.to_local(global_position)
	var box_scale := collider.global_basis.get_scale().abs()
	var radius := standing_capsule.radius
	var side_reach := (radius + 0.25) / box_scale.x
	var body_side := (standing_capsule.height * 0.5 - radius) / box_scale.y
	return (
		absf(local.x) >= half_size.x and absf(local.x) <= half_size.x + side_reach
		and absf(local.y) < half_size.y + body_side and absf(local.z) < half_size.z
	)

func update_wall_contact(delta: float, axis: float) -> void:
	wall_launch_lock = maxf(0.0, wall_launch_lock - delta)
	wall_grace = maxf(0.0, wall_grace - delta)
	wall_sliding = false
	if grounded() or dash_left > 0.0 or wall_launch_lock > 0.0 or contact_recoil > 0.0:
		wall_grace = 0.0
		return
	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var barrier := collision.get_collider() as Node3D
		var normal := collision.get_normal()
		if not (barrier is StaticBody3D or barrier is CSGShape3D) or absf(normal.x) < 0.77 or absf(normal.y) > 0.53:
			continue
		if barrier.name in ["Blocker", "ExitBarrier"]:
			continue
		if barrier.is_in_group(&"no_wall_kick") and not (barrier.is_in_group(&"cave_grip_lip") and barrier.to_local(collision.get_position()).y >= -3.0):
			continue
		var side := -signf(normal.x)
		if absf(axis) > 0.14 and axis * side < 0.0:
			continue
		wall_side = side
		wall_grace = 0.11
		wall_sliding = velocity.y <= 0.0
		return

func allows_platform_drop(body: Node3D) -> bool:
	return is_instance_valid(body) and (body.is_in_group(&"factory_one_way") or body.is_in_group(&"factory_drop_through"))

func start_platform_drop() -> bool:
	if is_instance_valid(hatch_floor):
		add_drop_exception(hatch_floor, global_position.y - standing_capsule.height * .5)
	else:
		for index in range(get_slide_collision_count()):
			var hit := get_slide_collision(index)
			var deck := hit.get_collider() as StaticBody3D
			if allows_platform_drop(deck) and hit.get_normal().dot(Vector3.UP) >= cos(floor_max_angle):
				add_drop_exception(deck, hit.get_position().y)
		# A seam can support both feet. Drop through any adjacent marked deck
		# at the same surface height so its edge does not catch the capsule.
		var sole := global_position - Vector3.UP * standing_capsule.height * 0.5
		for offset in [-standing_capsule.radius * 0.95, 0.0, standing_capsule.radius * 0.95]:
			var contact := sole + Vector3(offset, 0.12, 0.0)
			var probe := PhysicsRayQueryParameters3D.create(contact, contact + Vector3.DOWN * 0.35, collision_mask, [get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(probe)
			if not hit.is_empty():
				var deck := hit.collider as StaticBody3D
				if allows_platform_drop(deck):
					add_drop_exception(deck, hit.position.y)
	if drop_through.is_empty():
		return false
	hatch_floor = null
	velocity.y = -4.5
	jump_buffer = 0.0
	ladder_lock = 0.32
	return true

func add_drop_exception(deck: StaticBody3D, top: float) -> void:
	var clear_below := top - .025
	for id in deck.get_shape_owners():
		var collider := deck.shape_owner_get_owner(id) as CollisionShape3D
		if not collider or deck.is_shape_owner_disabled(id):
			continue
		var half := one_way_half_size(collider)
		if half != Vector3.ZERO:
			var vertical := absf(collider.global_basis.y.y)
			clear_below = minf(clear_below, top - 2.0 * half.y / maxf(vertical, .5) + .02)
	drop_through[deck] = clear_below
	add_collision_exception_with(deck)

func climb_rise(climb: Node3D) -> float:
	return (climb.global_basis.y * float(climb.rise)).y

func update_ladder(delta: float, axis: float) -> bool:
	if shock_stun > 0.0 and is_instance_valid(ladder):
		velocity = Vector3.ZERO
		return true
	if shock_stun > 0.0:
		return false
	var vertical := movement_axis("climb_down", "climb_up")
	if not is_instance_valid(ladder):
		var dash_grab := dash_left > 0.0
		var wall_intent := wall_grace > 0.0 and (axis * wall_side > 0.14 or action_pressed("jump"))
		var aerial := not grounded()
		if not dash_grab and (action_pressed("jump") or wall_launch_lock > 0.0 or (wall_intent and absf(vertical) < 0.70)):
			return false
		var climb_threshold := 0.30 if dash_grab or aerial else 0.35
		if absf(vertical) < climb_threshold or ladder_lock > 0.0 or contact_recoil > 0.0:
			return false
		for candidate in get_tree().get_nodes_in_group(&"factory_ladder"):
			if not candidate.is_visible_in_tree():
				continue
			var offset: Vector3 = global_position - candidate.global_position
			var minimum := 0.32 if vertical > 0.0 else 0.96
			var rise: float = climb_rise(candidate)
			var has_hatch: bool = candidate.has_meta("hatch_support")
			var hatch_descent := has_hatch and vertical < 0.0
			var reach := 0.90 if aerial or dash_grab else 0.63
			if hatch_descent:
				var near_top := absf(offset.y - rise - standing_capsule.height * 0.5) < 0.16
				if not near_top or not action_pressed("climb_down") or absf(axis) > 0.35:
					continue
				reach = climb_opening_half_width(candidate) + standing_capsule.radius + 0.19
			elif has_hatch:
				reach = maxf(reach, climb_opening_half_width(candidate))
			var next_offset_x := offset.x + velocity.x * minf(delta + 0.04, 0.075)
			var crosses_ladder := not hatch_descent and (dash_grab or aerial) and minf(offset.x, next_offset_x) < reach and maxf(offset.x, next_offset_x) > -reach
			if (absf(offset.x) < reach or crosses_ladder) and offset.y > minimum and offset.y < rise + (1.05 if hatch_descent else (0.93 if vertical < 0.0 else 0.82)):
				ladder = candidate
				dash_left = 0.0
				wall_grace = 0.0
				wall_launch_lock = 0.0
				wall_sliding = false
				jump_buffer = 0.0
				cancel_charge()
				break
		if not is_instance_valid(ladder):
			return false
	if action_pressed("jump"):
		clear_ladder_support()
		ladder = null
		ladder_lock = 0.24
		velocity = Vector3(axis * move_speed * 0.52, jump_velocity * 0.78, 0.0)
		return false
	var bottom: float = ladder.global_position.y + standing_capsule.height * 0.5
	var top := bottom + climb_rise(ladder)
	var climb_speed := vertical * 2.85
	var target_x := ladder.global_position.x
	var proposed := global_position.y + climb_speed * delta
	var finished := (vertical > 0.0 and proposed >= top) or (vertical < 0.0 and proposed <= bottom)
	if ladder.has_meta("hatch_support"):
		ladder_support_exception = ladder.get_meta("hatch_support") as StaticBody3D
		var top_clearance := top + 0.075
		var side_clearance := maxf(0.06, climb_opening_half_width(ladder) - standing_capsule.radius - 0.04)
		if vertical > 0.0 and proposed >= top:
			# Restore the walk support once the capsule clears the rim. No sideways step is needed.
			climb_speed = (top_clearance - global_position.y) / delta
			finished = true
		elif vertical < 0.0 and global_position.y >= top - 0.14 and absf(target_x - global_position.x) > side_clearance:
			climb_speed = 0.0
	else:
		if finished:
			var endpoint := top + 0.025 if vertical > 0.0 else bottom + 0.02
			climb_speed = (endpoint - global_position.y) / delta
	set_crouch(false)
	velocity = Vector3(clampf((target_x - global_position.x) * 17.0, -5.2, 5.2), climb_speed, -global_position.z * 18.0)
	update_one_way_collisions()
	var incoming := velocity
	move_and_slide()
	apply_ceiling_rebound(incoming)
	var hit_ceiling := incoming.y > 0.0 and velocity.y < 0.0
	if hit_ceiling:
		finish_climb(false, axis)
		return true
	if finished and (vertical > 0.0 and global_position.y >= top + 0.015 or vertical < 0.0 and global_position.y <= bottom + 0.08):
		finish_climb(true, axis)
		return true
	play_character_animation("idle")
	if model_root:
		# The rungs sit along the ladder's local -Z; RX-07's front is local +Z.
		var toward_rungs := -ladder.global_basis.z
		var local_forward := global_basis.inverse() * toward_rungs
		var climb_yaw := atan2(local_forward.x, local_forward.z)
		model_root.rotation.y = lerp_angle(model_root.rotation.y, climb_yaw, 1.0 - exp(-27.0 * delta))
		model_root.rotation.x = lerpf(model_root.rotation.x, 0.0, 0.4)
	if absf(axis) > 0.30:
		facing = signf(axis)
	if buster_pose:
		present_buster_pitch(0.0, facing)
		buster_pose.ladder_direction = facing
		buster_pose.crouched = false
		var aiming := absf(axis) > 0.30 or charge_held or fire_lock > 0.0
		buster_pose.influence = move_toward(buster_pose.influence, 1.0 if aiming else 0.0, 0.30)
	if not local_prediction:
		update_charge(delta)
	if is_instance_valid(charge_orb):
		charge_orb.global_position = cannon_muzzle(facing)
	if climb_pose:
		climb_pose.vine_swing = false
		climb_pose.influence = move_toward(climb_pose.influence, 1.0, delta * 17.0)
		climb_pose.cycle = fposmod(climb_pose.cycle + vertical * delta * 16.4, TAU)
	return true

func climb_opening_half_width(climb: Node3D) -> float:
	return float(climb.get_meta("hatch_half_width")) * climb.global_basis.x.length()

func finish_climb(completed: bool, axis: float) -> void:
	clear_ladder_support()
	ladder = null
	ladder_lock = 0.17
	if climb_pose:
		climb_pose.influence = minf(climb_pose.influence, 0.40)
	if completed:
		velocity = Vector3(axis * move_speed * 0.36, 0.0, 0.0)
		if absf(axis) > 0.10:
			facing = signf(axis)
		play_character_animation("walk" if absf(axis) > 0.1 else "idle", true)

func clear_ladder_support() -> void:
	if is_instance_valid(ladder_support_exception):
		remove_collision_exception_with(ladder_support_exception)
	ladder_support_exception = null

func reset_predicted_position(at: Vector3, motion: Vector3, direction: float) -> void:
	clear_ladder_support()
	for deck in drop_through:
		if is_instance_valid(deck):
			remove_collision_exception_with(deck)
	drop_through.clear()
	hatch_floor = null
	ladder = null
	jungle_vine = null
	jungle_grab_blend = 1.0
	wall_grace = 0.0
	wall_side = 0.0
	wall_sliding = false
	wall_launch_lock = 0.0
	jump_buffer = 0.0
	coyote = 0.0
	dash_left = 0.0
	contact_recoil = 0.0
	global_position = at
	reset_physics_interpolation()
	velocity = motion
	facing = direction

static func experience_threshold(level: int) -> int:
	var steps := maxi(level - 1, 0)
	return 60 * steps + 20 * steps * steps

static func level_for_experience(total: float) -> int:
	return 1 + floori((sqrt(3600.0 + 80.0 * maxf(total, 0.0)) - 60.0) / 40.0)

func gain_experience(amount: int, earned := true) -> void:
	var previous_level := level_for_experience(experience)
	experience += amount
	var gained_levels := level_for_experience(experience) - previous_level
	if gained_levels > 0:
		var previous_max := max_health
		var health_per_level := HEALTH_GAIN_PER_LEVEL * max_health_multiplier
		max_health += gained_levels * health_per_level
		max_energy += gained_levels * ENERGY_GAIN_PER_LEVEL * max_energy_multiplier
		if earned and health > 0.0:
			# Each level heals half of the maximum HP at that level.
			var average_max := previous_max + health_per_level * (gained_levels + 1) * 0.5
			health = minf(max_health, health + average_max * gained_levels * LEVEL_HEAL_FRACTION)
			play_level_up_feedback.call_deferred()
		health_changed.emit(health, max_health)
		energy_changed.emit(energy, max_energy)
	experience_changed.emit(experience)
	if earned and amount > 0:
		experience_earned.emit(amount)

func collect_salvage(drop: Dictionary) -> void:
	for id in drop:
		salvage[id] = int(salvage.get(id, 0)) + int(drop[id])
	salvage_collected.emit(drop)

func add_life() -> void:
	if lives >= 5:
		return
	lives += 1
	lives_changed.emit(lives)
	life_picked_up.emit()

func restore_health(amount: float, feedback := false, display_amount := true) -> void:
	var previous := health
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)
	if feedback:
		report_recovery(health - previous, 0.0, display_amount)

func restore_energy(amount: float, feedback := false, display_amount := true) -> void:
	var previous := energy
	energy = clampf(energy + amount, 0.0, max_energy)
	energy_changed.emit(energy, max_energy)
	if feedback:
		report_recovery(0.0, energy - previous, display_amount)

func report_recovery(hp: float, eng: float, display_amount := true) -> void:
	if hp <= 0.0 and eng <= 0.0:
		return
	play_restore_feedback.call_deferred(hp, eng, display_amount)
	recovered_resources.emit(hp, eng, display_amount)

func play_restore_feedback(hp: float, eng: float, display_amount := true) -> void:
	var scene := get_tree().current_scene if is_inside_tree() else null
	if not scene or health <= 0.0:
		return
	if display_amount and hp > 0.0:
		show_restore_number(scene, hp, true, -.18 if eng > 0.0 else 0.0, HEAL_TINT)
	if display_amount and eng > 0.0:
		show_restore_number(scene, eng, false, .23 if hp > 0.0 else 0.0, ENERGY_TINT)
	var tint := HEAL_TINT if hp > 0.0 else ENERGY_TINT
	if hp > 0.0 and eng > 0.0:
		tint = HEAL_TINT.lerp(ENERGY_TINT, .5)
	play_recovery_glow(tint)

func play_level_up_feedback() -> void:
	if is_inside_tree() and visible and health > 0.0:
		play_recovery_glow(LEVEL_UP_TINT, true)

func play_recovery_glow(tint: Color, level_up := false) -> void:
	if restore_glow and restore_glow.is_valid():
		restore_glow.kill()
	if not restore_shell:
		restore_shell = ShaderMaterial.new()
		restore_shell.shader = CHARGE_SHELL
	restore_shell.set_shader_parameter("charge_color", tint)
	restore_shell.set_shader_parameter("intensity", 3.2 if level_up else 1.6)
	refresh_suit_overlay()
	if is_instance_valid(restore_aura):
		restore_aura.queue_free()
	restore_aura = preload("res://scripts/combat_vfx.gd").recovery(self, tint, level_up)
	restore_glow = create_tween()
	restore_glow.tween_interval(.52 if level_up else .36)
	restore_glow.tween_property(restore_shell, "shader_parameter/intensity", 0.0, 1.10 if level_up else .87)
	restore_glow.tween_callback(func():
		restore_shell = null
		refresh_suit_overlay()
	)

func show_restore_number(scene: Node, amount: float, hp: bool, offset: float, tint: Color) -> void:
	var counter := DAMAGE_NUMBER.new()
	scene.add_child(counter)
	counter.global_position = global_position + Vector3(offset, 1.22 + (0.22 if not hp and offset != 0.0 else 0.0), .32)
	counter.animate_restoration(amount, hp, tint)

var hurt_shell: ShaderMaterial
var hurt_flash: Tween
func refresh_suit_overlay() -> void:
	var material := reward_coating
	if full_charge_visual:
		material = charge_shell
	if saber_glowing:
		material = saber_shell
	if restore_shell:
		material = restore_shell
	if hurt_shell:
		material = hurt_shell
	for mesh in base_suit_meshes:
		mesh.material_overlay = material
	for mesh in reward_suit_meshes.values():
		mesh.material_overlay = material

func set_crouch(enabled: bool) -> void:
	crouching = enabled
	var slide := dash_left > 0.0
	var should_lower := enabled or slide
	var collider := $CollisionShape3D as CollisionShape3D
	if not should_lower and low_profile:
		should_lower = standing_blocked()
	if should_lower == low_profile:
		return
	low_profile = should_lower
	var capsule := collider.shape as CapsuleShape3D
	capsule.height = 1.05 if low_profile else standing_capsule.height
	collider.position.y = -(standing_capsule.height - capsule.height) * 0.5

func standing_blocked() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = standing_capsule
	query.transform = global_transform.translated(Vector3.UP * 0.04)
	query.collision_mask = 1
	query.exclude = [get_rid()] + get_collision_exceptions().map(func(body): return body.get_rid())
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func cancel_charge() -> void:
	if not charge_held and not is_instance_valid(charge_orb) and not full_charge_visual:
		return
	charge_held = false
	charge_elapsed = 0.0
	if not remote_input:
		RiftAudio.stop_effect(&"buster_charge")
	present_charge(0.0, false)

func switch_combat_mode() -> void:
	cancel_charge()
	shot_buffer_left = 0.0
	queued_suit_shot = false
	combo_queued = 0
	combo_grace = 0.0
	melee_lock = 0.0
	guarding = false
	saber_equipped = not saber_equipped
	cancel_saber_charge()

func update_charge(delta: float) -> void:
	if saber_equipped:
		return
	if wall_sliding:
		shot_buffer_left = 0.0
		cancel_charge()
		return
	if shot_buffer_left > 0.0:
		shot_buffer_left = maxf(0.0, shot_buffer_left - delta)
		if fire_lock <= 0.0 and melee_lock <= 0.0:
			shot_buffer_left = 0.0
			shoot(queued_charged, queued_pose, queued_suit_shot, queued_buster_pitch)
	if not equipped_suit().is_empty():
		cancel_charge()
		if action_pressed("suit_fire"):
			queue_buster_shot(false, false, energy >= suit_shot_cost())
		elif action_pressed("shoot"):
			queue_buster_shot(false, false)
		return
	if action_pressed("shoot"):
		charge_held = true
		charge_elapsed = 0.0
	if not charge_held:
		return
	if not action_held("shoot"):
		var full := boss_debuff != 5 and charge_elapsed >= charge_time * charge_time_scale and energy >= charged_shot_cost()
		var pose_held := is_instance_valid(charge_orb)
		cancel_charge()
		queue_buster_shot(full, pose_held)
		return
	charge_elapsed += delta
	if buster_pose and fire_lock <= 0.0:
		present_buster_pitch(requested_buster_pitch(), facing)
	present_charge(charge_elapsed, boss_debuff != 5 and energy >= charged_shot_cost())

func queue_buster_shot(charged: bool, pose_held: bool, suit_shot := false) -> void:
	if saber_equipped or melee_lock > 0.0:
		return
	var shot_pitch := requested_buster_pitch()
	if fire_lock <= 0.0:
		shoot(charged, pose_held, suit_shot, shot_pitch)
	else:
		shot_buffer_left = 0.12
		queued_charged = charged
		queued_pose = pose_held
		queued_suit_shot = suit_shot
		queued_buster_pitch = shot_pitch

static func local_buster_axis() -> Vector2:
	return Input.get_vector("move_left", "move_right", "climb_down", "climb_up", 0.18)

func requested_buster_pitch() -> float:
	if controls_suspended:
		return 0.0
	var axis := local_buster_axis()
	if remote_input:
		axis = remote_buster_axis if remote_buster_axis.is_finite() else remote_axis
	if absf(axis.y) < .45 or absf(axis.y) <= absf(axis.x):
		return 0.0
	return allowed_buster_pitch(signf(axis.y) * PI * .5)

func allowed_buster_pitch(pitch: float) -> float:
	if low_profile or is_instance_valid(ladder) or is_instance_valid(rocket_course) or swim_volume():
		return 0.0
	var free_falling := velocity.y < -0.05 and not grounded() and not wall_sliding and dash_left <= 0.0 and not is_instance_valid(jungle_vine)
	return clampf(pitch, -PI * 0.5 if free_falling else 0.0, PI * 0.5)

func buster_direction(pitch: float, side: float) -> Vector3:
	if is_zero_approx(pitch):
		return Vector3.RIGHT * side
	return Vector3.UP if pitch > 0.0 else Vector3.DOWN

func present_buster_pitch(pitch: float, side: float) -> void:
	buster_pitch = clampf(pitch, -PI * 0.5, PI * 0.5)
	if buster_pose:
		buster_pose.direction_override = Vector3.ZERO if is_zero_approx(buster_pitch) else buster_direction(buster_pitch, side)

func show_charge_sparks(amount: float, tint: Color, blade: Node3D, muzzle: Vector3) -> void:
	if not charge_sparks:
		charge_sparks = preload("res://scripts/operator_charge_sparks.gd").new()
		add_child(charge_sparks)
	charge_sparks.energize(amount, tint, blade, muzzle)

func present_charge(held_time: float, has_energy: bool) -> void:
	var required_time := charge_time * charge_time_scale
	var primed := held_time >= required_time and has_energy
	if full_charge_visual != primed:
		full_charge_visual = primed
		if primed and charge_shell == null:
			charge_shell = ShaderMaterial.new()
			charge_shell.shader = CHARGE_SHELL
			charge_shell.set_shader_parameter("charge_color", RiftProjectile.BUSTER_CHARGED_COLOR)
		refresh_suit_overlay()
	if held_time < .18:
		if charge_sparks and not saber_glowing:
			charge_sparks.stop()
		if is_instance_valid(charge_orb):
			charge_orb.queue_free()
			charge_orb = null
		return
	if not is_instance_valid(charge_orb):
		charge_orb = ChargingOrb.new()
		add_child(charge_orb)
		if not remote_input and not local_prediction:
			RiftAudio.play_effect(&"buster_charge")
	var tint := RiftProjectile.BUSTER_CHARGED_COLOR if primed else Color("4cdeff")
	if magma_active:
		tint = Color("ff8026")
	elif not special_weapon.is_empty():
		tint = Color(Catalog.weapon(special_weapon).color)
	elif thorn_active:
		tint = Color("a8ff64")
	show_charge_sparks(clampf(held_time / required_time, 0.0, 1.0), tint, null, cannon_muzzle(facing))
	charge_orb.charge(clampf(held_time / required_time, 0.0, 1.0), tint, primed)
	charge_orb.global_position = cannon_muzzle(facing)

func cannon_muzzle(aim: float) -> Vector3:
	if is_instance_valid(buster_pose) and buster_pose.influence > 0.0 and buster_pose.muzzle_local != Vector3.ZERO:
		return muzzle_skeleton.to_global(buster_pose.muzzle_local)
	if is_instance_valid(muzzle_skeleton):
		return muzzle_skeleton.to_global(muzzle_skeleton.get_bone_global_pose(muzzle_bone) * muzzle_offset)
	return global_position + Vector3(aim * 0.85, 0.08 if low_profile else 0.42, 0.0)

func level_damage_scale() -> float:
	var levels := level_for_experience(experience) - 1
	# Earlier levels give a larger boost and later gains stay close to the campaign's previous curve.
	return 1.0 + mini(levels, 9) * damage_gain_per_level + maxi(levels - 9, 0) * minf(damage_gain_per_level, 0.06)

func buster_power() -> float:
	return base_buster_damage * level_damage_scale() * buster_damage_multiplier * (1.0 + supply_bonus("attack"))

func charged_shot_cost() -> float:
	return 0.0

func suit_shot_cost() -> float:
	return (8.0 if magma_active else 7.0) * charge_cost_multiplier * (0.75 if run_module == "conduit" else 1.0)

func shoot(charged := false, pose_held := false, suit_shot := false, shot_pitch := 0.0) -> void:
	var showcase := is_instance_valid(showcase_projectiles)
	if saber_equipped and not showcase:
		return
	var suit := equipped_suit()
	var uses_suit := suit_shot and not suit.is_empty() and (showcase or (boss_debuff != 10 and energy >= suit_shot_cost()))
	var magma := uses_suit and magma_active
	var thorn := uses_suit and thorn_active
	var special := special_weapon if uses_suit else ""
	# The reveal previews the suit's charged VFX without changing live controls.
	charged = charged and (suit.is_empty() or (showcase and uses_suit))
	fire_lock = fire_interval
	if uses_suit and not showcase:
		restore_energy(-suit_shot_cost())
	var aim := facing
	present_buster_pitch(allowed_buster_pitch(shot_pitch), aim)
	var direction := buster_direction(buster_pitch, aim)
	if buster_pose:
		var climbing := is_instance_valid(ladder)
		buster_pose.ladder_direction = aim if climbing or is_instance_valid(rocket_course) else 0.0
		buster_pose.crouched = low_profile and not climbing
		buster_pose.influence = 1.0 if pose_held else 0.7
	if health <= 0.0:
		return
	if buster_pose:
		buster_pose.recoil_time = buster_pose.recoil_duration
		buster_pose.influence = 1.0
		await buster_pose.modification_processed
		if health <= 0.0 or wall_sliding:
			return
	var muzzle := cannon_muzzle(aim)
	if is_instance_valid(rocket_course):
		# Match the shallow combat lane while the board turns the model across the track.
		muzzle = Vector3(global_position.x + aim * .74, minf(muzzle.y, global_position.y + .09), global_position.z)
	if not special.is_empty():
		launch_reward_weapon(muzzle, direction, charged, special)
	elif magma and charged:
		for angle in [-.19, 0.0, .19]:
			launch_buster(muzzle,direction.rotated(Vector3.BACK, angle * aim),true,true,34.0*level_damage_scale(),Color.TRANSPARENT,"magma_breaker")
	elif thorn:
		var spread := [-.16, 0.0, .16] if charged else [-.09, .09]
		for angle in spread:
			launch_buster(muzzle, direction.rotated(Vector3.BACK, angle * aim), charged, false, 16.0 * level_damage_scale(), Color("a8ff64"), "thorn_swarm")
	else:
		var power := (34.0 * level_damage_scale()) if magma else (buster_power() * (4.0 if charged else 1.0))
		launch_buster(muzzle, direction, charged, magma, power, Color.TRANSPARENT, "magma_breaker" if magma else "")
	if not uses_suit and buster_pose:
		buster_pose.recoil(charged)
	if uses_suit:
		RiftProjectile.suit_flash(showcase_projectiles if showcase else get_parent(), muzzle, Color(Catalog.weapon(suit).color), charged)
	play_weapon_sound(&"buster_charged" if charged else &"buster", muzzle)

func play_weapon_sound(cue: StringName, at: Vector3) -> void:
	if remote_input:
		RiftAudio.play_operator_sound(cue, at)
	else:
		RiftAudio.play_effect(cue)
	weapon_sound.emit(cue, at)

func buster_range(muzzle: Vector3, direction: Vector3) -> float:
	if absf(direction.y) > 0.70:
		return 20.0
	# The authority has one camera. Use the normal camera footprint around a
	# remote shooter instead of using the host's distance from that operator.
	var camera := get_viewport().get_camera_3d()
	if remote_input or camera == null or absf(camera.global_position.x - muzzle.x) > 9.0:
		return 30.0
	var rect := get_viewport().get_visible_rect()
	var pixel := Vector2(rect.end.x if direction.x >= 0.0 else rect.position.x, rect.get_center().y)
	var origin := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	if absf(ray.z) < .001:
		return 30.0
	var boundary := origin.x + ray.x * ((muzzle.z - origin.z) / ray.z)
	var visible_range := clampf((boundary - muzzle.x) * signf(direction.x) + 3.2, 5.0, 20.0)
	return maxf(25.0, visible_range * 2.0)

func launch_buster(muzzle: Vector3, direction: Vector3, charged: bool, magma: bool, power: float, tint := Color.TRANSPARENT, weapon_id := "", echo := false) -> void:
	var projectile := RiftProjectile.new()
	projectile.collision_mask = 3 | 16 | (8 if magma else 0)
	var showcase := is_instance_valid(showcase_projectiles)
	if showcase:
		projectile.collision_layer = 0
		projectile.collision_mask = 0
		projectile.monitoring = false
		projectile.monitorable = false
	var container := showcase_projectiles if showcase else get_parent()
	container.add_child(projectile)
	projectile.global_position = muzzle
	projectile.damage = power * (buster_damage_multiplier * (1.0 + supply_bonus("attack")) if magma or not weapon_id.is_empty() else 1.0)
	projectile.source_operator = get_instance_id()
	if charged:
		projectile.damage *= charged_damage_multiplier
		projectile.splits_on_impact = run_module == "prism" and not magma and weapon_id.is_empty()
	projectile.weapon_id = weapon_id
	projectile.range_remaining = buster_range(muzzle, direction)
	if charged:
		projectile.speed = 29.0
	if magma:
		projectile.speed = 24.0 if charged else 25.0
		projectile.burn_power = (8.0 if charged else 4.5) * level_damage_scale() * burn_damage_multiplier
		if echo:
			projectile.burn_power *= echo_power
	elif weapon_id.is_empty():
		projectile.speed *= standard_shot_speed
	match weapon_id:
		"frost_lance":
			projectile.speed = 36.0
			projectile.pierces = 3 if charged else 1
		"data_lance":
			projectile.speed = 42.0
			projectile.pierces = 4 if charged else 1
		"gale_edge":
			projectile.speed = 32.0
		"singularity_shot":
			projectile.speed = 17.0
		"scrap_reaver":
			projectile.speed = 20.0
		"core_override":
			projectile.pierces = 3 if charged else 1
	projectile.lifetime = projectile.range_remaining / projectile.speed + 0.15
	var shot_color := RiftProjectile.BUSTER_CHARGED_COLOR if charged else Color.CYAN
	if magma:
		shot_color = Color("ffae35") if charged else Color("ff681c")
	if tint.a > 0.0:
		shot_color = tint
	projectile.setup(direction, faction, shot_color, false, charged, magma)
	if showcase:
		projectile.remove_from_group(&"rift_projectile")
		projectile.speed *= 0.57
		projectile.lifetime = 0.65
		projectile.range_remaining = 9.0
		return
	shot_fired.emit(projectile)
	if charged and not echo and echo_power > 0.0:
		await get_tree().create_timer(0.11, false).timeout
		if is_inside_tree() and not is_queued_for_deletion() and health > 0.0:
			launch_buster(cannon_muzzle(direction.x), direction, true, magma, power * echo_power, shot_color.lerp(Color("cf9bff"), 0.6), weapon_id, true)

func launch_reward_weapon(muzzle: Vector3, direction: Vector3, charged: bool, id: String) -> void:
	var info := Catalog.weapon(id)
	var count := 1
	var power := 35.0 if not charged else 111.0
	match id:
		"tidal_arc":
			power = 31.0 if not charged else 94.0
		"singularity_shot":
			power = 27.0 if not charged else 79.0
		"data_lance":
			power = 30.0 if not charged else 102.0
		"gale_edge":
			count = 5 if charged else 3
			power = 38.0 if charged else 15.0
		"chimera_burst":
			count = 5 if charged else 3
			power = 46.0 if charged else 19.0
		"scrap_reaver":
			power = 136.0 if charged else 47.0
		"core_override":
			count = 1 if charged else 3
			power = 154.0 if charged else 23.0
	for i in count:
		var spread := (i - (count - 1) * 0.5) * (0.18 if charged else 0.13)
		launch_buster(muzzle, direction.rotated(Vector3.BACK, spread * facing), charged, false, power * level_damage_scale(), Color(info.color), id)

func equipped_suit() -> String:
	return "magma_breaker" if magma_active else ("thorn_swarm" if thorn_active else special_weapon)

func cycle_weapon(step := 1) -> void:
	var equipped := equipped_suit()
	var choices: Array[String] = [""]
	for entry in Catalog.SECTORS:
		var id: String = entry.reward
		if id in run_weapon_ids or (id == "magma_breaker" and magma_unlocked) or (id == "thorn_swarm" and thorn_unlocked):
			choices.append(id)
	if choices.size() > 1:
		equip_sector_weapon(choices[posmod(choices.find(equipped) + step, choices.size())])

func unlock_sector_weapon(id: String, equip := true) -> void:
	if id not in run_weapon_ids:
		run_weapon_ids.append(id)
	if id == "magma_breaker":
		magma_unlocked = true
	elif id == "thorn_swarm":
		thorn_unlocked = true
	if equip:
		equip_sector_weapon(id)

func set_armor_finish(id: String) -> void:
	if id == armor_finish:
		return
	armor_finish = id
	for mesh in armor_materials:
		if is_instance_valid(mesh):
			for surface in armor_materials[mesh]:
				mesh.set_surface_override_material(surface, armor_materials[mesh][surface])
	armor_materials.clear()
	var colors := SkinKit.palette(id)
	if colors.is_empty():
		return
	for mesh in base_suit_meshes:
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(surface) as StandardMaterial3D
			if not original or not original.albedo_texture:
				continue
			if not armor_materials.has(mesh):
				armor_materials[mesh] = {}
			armor_materials[mesh][surface] = mesh.get_surface_override_material(surface)
			var material := ShaderMaterial.new()
			material.shader = Paint
			material.set_shader_parameter("artwork", original.albedo_texture)
			material.set_shader_parameter("armor", Color(colors[1]))
			material.set_shader_parameter("trim", Color(colors[2]))
			material.set_shader_parameter("light_color", Color(colors[3]))
			if original.normal_enabled and original.normal_texture:
				material.set_shader_parameter("has_normal", true)
				material.set_shader_parameter("detail_normal", original.normal_texture)
				material.set_shader_parameter("detail_strength", original.normal_scale)
			if original.roughness_texture:
				var channels := [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0),
					Vector4(0, 0, 0, 1), Vector4(0.333, 0.333, 0.333, 0)]
				material.set_shader_parameter("has_surface_detail", true)
				material.set_shader_parameter("surface_detail", original.roughness_texture)
				material.set_shader_parameter("roughness_channels", channels[original.roughness_texture_channel])
			mesh.set_surface_override_material(surface, material)

func set_operator_appearance(frame: String, finish: String) -> void:
	if frame != operator_frame and not Frames.available(frame):
		frame = ""
	if frame != operator_frame and is_instance_valid(muzzle_skeleton):
		var model := Frames.load_model(frame)
		var replacement := attach_suit_mesh(muzzle_skeleton, model) if model else null
		if not frame.is_empty() and not is_instance_valid(replacement):
			frame = ""
		set_armor_finish("")
		for mesh in base_suit_meshes:
			mesh.hide()
		if is_instance_valid(alternate_frame_mesh):
			alternate_frame_mesh.queue_free()
		alternate_frame_mesh = replacement
		operator_frame = frame
		base_suit_meshes = standard_frame_meshes.duplicate()
		if is_instance_valid(replacement):
			base_suit_meshes.assign([replacement])
		refresh_suit_meshes(reward_suit_meshes.get(equipped_suit()) as MeshInstance3D)
	set_armor_finish(finish)

func refresh_suit_meshes(selected: MeshInstance3D) -> void:
	for mesh in base_suit_meshes:
		mesh.visible = selected == null
	for mesh in reward_suit_meshes.values():
		if is_instance_valid(mesh):
			mesh.visible = mesh == selected
	refresh_suit_overlay()

func equip_sector_weapon(id: String) -> void:
	if not id.is_empty() and id not in run_weapon_ids:
		if not (id == "magma_breaker" and magma_unlocked or id == "thorn_swarm" and thorn_unlocked):
			return
	cancel_charge()
	magma_active = id == "magma_breaker"
	thorn_active = id == "thorn_swarm"
	special_weapon = "" if magma_active or thorn_active else id
	if SUIT_ASSETS.has(id) and not reward_suit_meshes.has(id) and is_instance_valid(muzzle_skeleton):
		var packed := SUIT_ASSETS[id] as PackedScene
		var armor := attach_suit_mesh(muzzle_skeleton, packed)
		if is_instance_valid(armor):
			reward_suit_meshes[id] = armor
	var selected := reward_suit_meshes.get(id) as MeshInstance3D
	var info := Catalog.weapon(id)
	var tint := Color(info.get("color", "3ddcff"))
	reward_coating = null
	if not id.is_empty() and selected == null:
		reward_coating = ShaderMaterial.new()
		reward_coating.shader = preload("res://assets/ui/reward_armor.gdshader")
		reward_coating.set_shader_parameter("suit_color", tint)
	refresh_suit_meshes(selected)
	if is_instance_valid(muzzle_skeleton):
		var rim: Vector3 = SUIT_MUZZLES.get(id, STANDARD_MUZZLE)
		muzzle_offset = muzzle_skeleton.get_bone_global_rest(muzzle_bone).affine_inverse() * rim
		if buster_pose:
			buster_pose.muzzle_offset = muzzle_offset
			buster_pose.muzzle_local = Vector3.ZERO
	var blade := find_child("EnergyBlade", true, false) as MeshInstance3D
	if blade:
		blade.material_override = RiftProjectile.light_paint(tint.lerp(Color.WHITE, .64), 2.5) if not id.is_empty() else null
	var halo := find_child("BladeHalo", true, false) as MeshInstance3D
	if halo:
		var aura := halo.mesh.surface_get_material(0).duplicate() as ShaderMaterial
		aura.set_shader_parameter("saber_color", tint)
		halo.material_override = aura
	var light := get_node_or_null("CoreLight") as OmniLight3D
	if light:
		light.light_color = tint
	weapon_changed.emit(String(info.get("reward_name", "Buster Cannon")).to_upper())

func build_combat_clips() -> void:
	if not animation_player.has_animation_library(&""):
		return
	var library := animation_player.get_animation_library(&"")
	if library.has_animation(SWING_CLIPS[0]):
		return
	for clip in SWING_CLIPS:
		library.add_animation(clip, SABER_CLIPS.get_animation(clip))
	var crouch := library.get_animation(&"crouch")
	if crouch:
		var slide := sample_combat_pose(crouch, [0.0, 0.16, 0.67, 1.0], [0.64, 0.82, 0.85, 0.80], true)
		slide.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(&"slide", slide)

func build_wall_slide_clip() -> void:
	var library := animation_player.get_animation_library(&"")
	if library == null or library.has_animation(&"wall_slide") or not library.has_animation(&"idle"):
		return
	var brace := sample_combat_pose(library.get_animation(&"idle"), [0.0, 1.0], [0.0, 0.0])
	brace.loop_mode = Animation.LOOP_LINEAR
	library.add_animation(&"wall_slide", brace)

func sample_combat_pose(source: Animation, stops: Array, poses: Array, slide := false) -> Animation:
	var clip := source.duplicate() as Animation
	clip.loop_mode = Animation.LOOP_NONE
	for track in clip.get_track_count():
		var kind := clip.track_get_type(track)
		if kind not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var path := String(clip.track_get_path(track))
		while clip.track_get_key_count(track) > 0:
			clip.track_remove_key(track, 0)
		for sample in stops.size():
			var at: float = source.length * poses[sample]
			var key_time: float = clip.length * stops[sample]
			match kind:
				Animation.TYPE_ROTATION_3D:
					var pose := source.rotation_track_interpolate(track, at)
					var offset := 0.0
					if slide:
						if path.ends_with("_Spine") or path.ends_with("_Spine1"):
							offset = -0.15
						elif path.ends_with("_LeftUpLeg"):
							offset = 0.20
						elif path.ends_with("_RightUpLeg"):
							offset = -0.17
						pose = pose * Quaternion(Vector3.RIGHT, offset)
					clip.rotation_track_insert_key(track, key_time, pose.normalized())
				Animation.TYPE_POSITION_3D:
					clip.position_track_insert_key(track, key_time, source.position_track_interpolate(track, at))
				Animation.TYPE_SCALE_3D:
					clip.scale_track_insert_key(track, key_time, source.scale_track_interpolate(track, at))
	return clip

func cancel_saber_charge() -> void:
	saber_hold = -1.0
	saber_primed = false
	present_saber_charge(-1.0, melee_lock > 0.0)

func update_melee(delta: float) -> void:
	if not saber_equipped:
		return
	var released_tap := false
	var can_use_saber := not guarding and contact_recoil <= 0.0 and dash_left <= 0.0 and not wall_sliding and not low_profile
	if not can_use_saber:
		cancel_saber_charge()
	elif action_pressed("shoot"):
		saber_hold = 0.0
	if saber_hold >= 0.0:
		if action_held("shoot") and not action_released("shoot"):
			saber_hold += delta
			if saber_hold >= SABER_CHARGE_TIME * charge_time_scale and not saber_primed:
				saber_primed = true

		else:
			released_tap = not saber_primed
			if saber_primed:
				combo_queued = 0
				perform_melee(3, true)
			cancel_saber_charge()
	if melee_lock > 0.0:
		if released_tap:
			combo_queued = 1
		# Track the stick through contact, commit the short follow-through, then allow a recovery turn.
		if not combo_hit or combo_time >= combo_duration * SWEEP_END:
			combo_facing = facing
		combo_time += delta
		if not combo_trail and combo_time >= combo_duration * SWEEP_START[combo_step - 1]:
			combo_trail = true
			emit_saber_trail(combo_duration * SWEEP_END - combo_time, combo_step == 3)
		if not combo_hit and combo_time >= combo_hit_at:
			combo_hit = true
			if combo_wave:
				launch_saber_wave()
			else:
				strike_melee()
		melee_lock = maxf(0.0, combo_duration - combo_time)
		if melee_lock <= 0.0:
			if combo_queued > 0:
				combo_queued = 0
				perform_melee(combo_step % SWING_CLIPS.size() + 1)
			else:
				combo_grace = 0.19 if combo_step < 3 else 0.0
	elif released_tap:
		perform_melee(combo_step + 1 if combo_grace > 0.0 and combo_step < 3 else 1)
	else:
		combo_grace = maxf(0.0, combo_grace - delta)
	present_saber_charge(saber_hold, melee_lock > 0.0)

func perform_melee(step := 1, charged := false) -> void:
	combo_step = step
	combo_duration = SWING_DURATIONS[step - 1]
	combo_time = 0.0
	combo_hit_at = combo_duration * SWING_IMPACT[step - 1]
	combo_hit = false
	combo_trail = false
	combo_wave = charged
	combo_facing = facing
	combo_hot = magma_active
	melee_lock = combo_duration
	cancel_charge()
	if buster_pose:
		buster_pose.recoil_time = buster_pose.recoil_duration
		buster_pose.influence = 0.0
	var clip: StringName = SWING_CLIPS[step - 1]
	if animation_player and animation_player.has_animation(clip):
		play_character_animation(String(clip), true)
	if not is_instance_valid(sword_pivot):
		sword_pivot = find_child("SwordPivot", true, false) as Node3D
	if sword_pivot:
		sword_pivot.show()
		if not sword_follows_hand:
			sword_pivot.rotation_degrees.z = -72.0 * facing if step != 2 else 65.0 * facing
			var slash := create_tween().set_trans(Tween.TRANS_SINE)
			slash.tween_property(sword_pivot, "rotation_degrees:z", 62.0 * facing if step != 2 else -71.0 * facing, combo_duration)

func clear_trail_on_turn(heading: float) -> void:
	if not saber_equipped or not sword_pivot or cos(model_root.rotation.y - heading) >= 0.0:
		return
	for child in sword_pivot.get_children():
		if child is EdgefluxWeaponTrail3D:
			child.clear()

func emit_saber_trail(duration: float, finisher: bool) -> void:
	if sword_pivot:
		PACK_VFX.blade_trail(sword_pivot, duration, saber_tint(), finisher)
	if not combo_wave:
		play_weapon_sound(&"saber_swing", global_position)

func present_saber_charge(held_time: float, swinging: bool) -> void:
	var charge_duration := SABER_CHARGE_TIME * charge_time_scale
	var was_glowing := saber_glowing
	saber_glowing = not swinging and held_time >= .075 and is_instance_valid(sword_pivot) and health > 0.0
	if saber_glowing:
		var tint := saber_tint()
		var ratio := clampf(held_time / charge_duration, 0.0, 1.0)
		if not saber_shell:
			saber_shell = ShaderMaterial.new()
			saber_shell.shader = CHARGE_SHELL
		saber_shell.set_shader_parameter("charge_color", tint)
		saber_shell.set_shader_parameter("intensity", lerpf(.3, 1.25, ratio) if ratio < 1.0 else 1.85)
		show_charge_sparks(ratio, tint, sword_pivot, Vector3.ZERO)
		if held_time >= charge_duration and displayed_saber_charge < charge_duration:
			preload("res://scripts/attack_fx.gd").charge(sword_pivot, sword_pivot.to_global(Vector3(.62, 0, 0)), tint, .20)
	elif was_glowing and charge_sparks:
		charge_sparks.stop()
	if was_glowing != saber_glowing:
		refresh_suit_overlay()
	displayed_saber_charge = held_time
	if slide_pose:
		var amount := smoothstep(0.07, SABER_CHARGE_TIME * charge_time_scale * 0.86, held_time) if not swinging else 0.0
		slide_pose.set("windup_target", amount)
		if amount > 0.0:
			slide_pose.influence = 1.0
	if sword_pivot:
		sword_pivot.visible = health > 0.0 and (saber_equipped or swinging or held_time >= 0.0)

func reflect_saber_pose(clip: String, held_time: float) -> void:
	var step := SWING_CLIPS.find(StringName(clip))
	if not is_instance_valid(sword_pivot):
		sword_pivot = find_child("SwordPivot", true, false) as Node3D
	if sword_pivot:
		present_saber_charge(held_time, step >= 0)
		if step >= 0 and clip != current_animation:
			combo_hot = magma_active
			await get_tree().create_timer(SWING_DURATIONS[step] * SWEEP_START[step], false).timeout
			if current_animation == clip and is_instance_valid(sword_pivot) and sword_pivot.visible:
				PACK_VFX.blade_trail(sword_pivot, SWING_DURATIONS[step] * (SWEEP_END - SWEEP_START[step]), saber_tint(), step == 2)

func launch_saber_wave() -> void:
	var aim := combo_facing
	var hot := combo_hot
	var tint := saber_tint()
	var power := buster_power() * melee_multiplier * 1.8 * charged_damage_multiplier
	spawn_saber_wave(aim, hot, tint, power, 1.0)
	play_weapon_sound(&"saber_charge_release", global_position)
	melee_performed.emit()
	if echo_power > 0.0:
		await get_tree().create_timer(0.13, false).timeout
		if is_inside_tree() and not is_queued_for_deletion() and health > 0.0:
			spawn_saber_wave(aim, hot, tint.lerp(Color("cf9bff"), 0.6), power * echo_power, echo_power)

func spawn_saber_wave(aim: float, hot: bool, tint: Color, power: float, burn_scale: float) -> void:
	var wave := RiftProjectile.new()
	wave.collision_mask = 3 | 16
	wave.range_remaining = buster_range(global_position, Vector3.RIGHT * aim)
	wave.speed = 22.0
	wave.lifetime = wave.range_remaining / wave.speed + 0.15
	wave.damage = power
	wave.source_operator = get_instance_id()
	wave.pierces = 2 + extra_saber_targets
	wave.burn_power = 3.8 * level_damage_scale() * burn_damage_multiplier * burn_scale if hot else 0.0
	get_parent().add_child(wave)
	wave.global_position = global_position + Vector3(aim * .72, .26, 0)
	wave.setup(Vector3.RIGHT * aim, "player", tint, false, true, hot, 0, 0, true)
	shot_fired.emit(wave)

func saber_tint() -> Color:
	return Color(Catalog.weapon(equipped_suit()).get("color", "35beff"))

func strike_melee() -> void:
	if run_module == "deflector":
		deflect_projectile()
	var reach := melee_range + (0.25 if combo_step == 3 else 0.0)
	var power := buster_power() * melee_multiplier * (1.22 if combo_step == 3 else 1.0)
	for candidate in get_tree().get_nodes_in_group("damageable_enemies"):
		if not is_instance_valid(candidate):
			continue
		var offset: Vector3 = candidate.global_position - global_position
		if absf(offset.z) < 1.4 and absf(offset.y) < 1.7 and absf(offset.x) <= reach and offset.x * combo_facing > -0.05:
			var before: float = candidate.health
			if candidate is Combatant:
				candidate.damage_operator_id = get_instance_id()
			if combo_hot and candidate.has_method("take_fire_damage"):
				candidate.take_fire_damage(power, global_position)
			else:
				candidate.take_damage(power, global_position)
			if candidate is Combatant:
				candidate.damage_operator_id = 0
			if candidate.health < before:
				RiftAudio.play_effect(&"saber_impact")
				PACK_VFX.saber_hit.call_deferred(get_parent(), candidate.global_position + Vector3(0, 0.34, 0.3), combo_facing, saber_tint())
				if combo_hot and candidate.has_method("ignite"):
					candidate.ignite(3.8 * level_damage_scale() * burn_damage_multiplier, 2.5, get_instance_id())
	melee_performed.emit()

func deflect_projectile() -> void:
	for shot in get_tree().get_nodes_in_group(&"rift_projectile"):
		if not shot is RiftProjectile or shot.owner_faction != "enemy" or shot.spent or shot.is_queued_for_deletion():
			continue
		var offset: Vector3 = shot.global_position - global_position
		if offset.x * combo_facing < 0.0 or absf(offset.x) > melee_range or absf(offset.y) > 1.1 or absf(offset.z) > 0.75:
			continue
		shot.spent = true
		projectile_deflected.emit(shot.get_instance_id())
		shot.queue_free()
		restore_energy(5.0, true)
		launch_buster(global_position + Vector3(combo_facing * 0.8, 0.3, 0.0), Vector3.RIGHT * combo_facing, false, false, buster_power() * 1.35, Color("75ffd2"))
		RiftAudio.play_effect(&"saber_impact")
		return

static func locomotion_speed(axis: float, top_speed: float) -> float:
	var tilt := absf(axis)
	var fraction := WALK_SPEED_FRACTION * tilt / RUN_THRESHOLD
	if tilt > RUN_THRESHOLD:
		fraction = lerpf(WALK_SPEED_FRACTION, 1.0, inverse_lerp(RUN_THRESHOLD, 1.0, tilt))
	return signf(axis) * top_speed * fraction

func play_ground_locomotion(axis: float, speed: float, top_speed: float) -> void:
	var threshold := RUN_RELEASE_THRESHOLD if current_animation == "run" else RUN_THRESHOLD
	if absf(speed) <= 0.18:
		play_character_animation("idle")
	elif absf(axis) >= threshold:
		play_character_animation("run")
	else:
		play_character_animation("walk")
	update_stride_speed(speed, top_speed)

func update_stride_speed(speed: float, top_speed: float) -> void:
	if not animation_player:
		return
	match current_animation:
		"run":
			animation_player.speed_scale = clampf(absf(speed) / (top_speed * 0.72), 0.68, 1.4)
		"walk":
			animation_player.speed_scale = clampf(absf(speed) / (top_speed * 0.32), 0.45, 1.6)

func update_character_visuals(axis: float, delta := 1.0 / 60.0) -> void:
	if is_instance_valid(rocket_course):
		if buster_pose:
			present_buster_pitch(0.0, facing)
			buster_pose.ladder_direction = facing
			buster_pose.crouched = low_profile
			buster_pose.influence = 1.0 if fire_lock > 0.0 or charge_held else 0.0
		play_character_animation("crouch" if low_profile else "idle")
		return
	var bracing := wall_sliding and not grounded() and dash_left <= 0.0 and melee_lock <= 0.0
	var in_water:=swim_volume()!=null
	if model_root:
		var visual_facing := signf(velocity.x) if absf(axis) <= 0.10 and absf(velocity.x) > 0.65 and fire_lock <= 0.0 and melee_lock <= 0.0 and not guarding else facing
		if bracing:
			visual_facing = -wall_side
		elif is_instance_valid(charge_orb):
			visual_facing = facing
		var swing_side := facing if local_prediction else combo_facing
		var heading := (PI * 0.5 - 0.22) * swing_side if melee_lock > 0.0 else PI * 0.5 * visual_facing
		clear_trail_on_turn(heading)
		var committed_pose := bracing or melee_lock > 0.0 or dash_left > 0.0 or fire_lock > 0.0 or charge_held or guarding
		if committed_pose and not in_water:
			model_root.rotation.y = heading
		elif in_water:
			model_root.rotation.y = lerp_angle(model_root.rotation.y, heading, 1.0 - exp(-12.0 * delta))
		else:
			# Both side-on headings sit around zero. Turning through the front keeps
			# reversals short and avoids choosing a different 180-degree arc per tick.
			model_root.rotation.y = lerpf(model_root.rotation.y, heading, 1.0 - exp(-36.0 * delta))
		var pitch:=0.0
		if in_water and Vector2(velocity.x,velocity.y).length()>.55:
			pitch=clampf(atan2(absf(velocity.x),velocity.y+.65),.12,PI-.12)
		elif in_water:
			pitch=.12
		var blend := 1.0 - exp(-9.0 * delta)
		model_root.rotation.x=lerpf(model_root.rotation.x,pitch,blend)
		# Rotate around the torso, rather than swinging the entire mesh off its feet.
		var pivot:=Vector3(0,standing_capsule.height*.5,0)
		model_root.position=-(model_root.basis*pivot)
	var swinging := melee_lock > 0.0
	if buster_pose:
		buster_pose.ladder_direction = 0.0
		buster_pose.water_direction=Vector3.RIGHT*facing if in_water else Vector3.ZERO
		if in_water or (not local_prediction and not charge_held and fire_lock <= 0.0):
			present_buster_pitch(0.0, facing)
		buster_pose.crouched = low_profile
		var aiming: bool = not saber_equipped and not bracing and not swinging and displayed_saber_charge < 0.10 and not (ground_dash and dash_left > 0.0) and (charge_held or is_instance_valid(charge_orb) or fire_lock > 0.0 or buster_pose.has_recoil())
		buster_pose.influence = 0.0 if bracing else move_toward(buster_pose.influence, 1.0 if aiming else 0.0, 0.30)
	if is_instance_valid(charge_orb):
		charge_orb.global_position = cannon_muzzle(facing)
	if swinging and dash_left <= 0.0:
		return
	if in_water:
		play_character_animation("idle")
		return
	if dash_left > 0.0:
		play_character_animation("slide" if ground_dash else "dash")
	elif bracing:
		play_character_animation("wall_slide")
	elif not is_on_floor():
		play_character_animation("fall" if velocity.y < -0.6 else "jump")
	elif low_profile:
		play_character_animation("slide" if absf(velocity.x) > 0.75 else "crouch")
	elif landing_left > 0.0:
		play_character_animation("land")
	else:
		play_ground_locomotion(axis, velocity.x, move_speed)

func play_character_animation(animation_name: String, force := false) -> void:
	if not animation_player or not animation_player.has_animation(animation_name):
		return
	if not force and current_animation == animation_name:
		return
	var stride_phase := -1.0
	if current_animation in ["walk", "run"] and animation_name in ["walk", "run"] and animation_player.is_playing():
		stride_phase = fposmod(animation_player.current_animation_position / animation_player.current_animation_length, 1.0)
	if slide_pose:
		slide_pose.set("mode", animation_name)
		slide_pose.influence = 1.0
	current_animation = animation_name
	animation_player.speed_scale = 1.0
	var speed_scale := 1.0
	var duration := animation_player.get_animation(animation_name).length
	match animation_name:
		"jump": speed_scale = duration / (jump_velocity / gravity)
		"land": speed_scale = duration / 0.21
		"dash": speed_scale = duration / dash_duration
		"shoot": speed_scale = duration / 0.15
		"crouch_shoot": speed_scale = duration / 0.15
		"saber_cut", "saber_return", "slash_finisher":
			speed_scale = duration / SWING_DURATIONS[SWING_CLIPS.find(StringName(animation_name))]
	var blend_time := 0.10
	if force or animation_name in ["dash", "slide", "wall_slide"]:
		blend_time = 0.035
	elif animation_name in ["jump", "fall", "land"]:
		blend_time = 0.055
	animation_player.play(animation_name, blend_time, speed_scale)
	if stride_phase >= 0.0:
		animation_player.seek(stride_phase * duration)

static func defense_for_experience(total: int) -> float:
	# Level-based resistance stacks with equipment and buffs, with smaller gains at high levels.
	var levels := level_for_experience(total) - 1
	return 0.45 * (1.0 - pow(0.88, levels))

func mitigate_damage(amount: float) -> float:
	return amount * damage_taken_scale * (1.0 - defense_rating())

func defense_rating() -> float:
	var last_stand := low_health_resistance if health < max_health * 0.30 else 0.0
	return 1.0 - (1.0 - defense_for_experience(experience)) * (1.0 - armor_resistance) * (1.0 - supply_bonus("defense")) * (1.0 - last_stand)

func update_guard(delta: float, requested: bool) -> void:
	if guard_cooldown > 0.0:
		guard_cooldown = maxf(0.0, guard_cooldown - delta)
		if guard_cooldown <= 0.00001:
			guard_cooldown = 0.0
			guard_hits = 0
	if requested and guard_cooldown <= 0.0:
		show_guard(guard_hits)
	else:
		guarding = false

func show_guard(stage: int) -> void:
	if not is_instance_valid(guard_bubble):
		guard_bubble = MeshInstance3D.new()
		guard_bubble.name = "SaberShield"
		var sphere := SphereMesh.new()
		sphere.radius = 1.08
		sphere.height = 2.30
		guard_bubble.mesh = sphere
		guard_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shell := ShaderMaterial.new()
		shell.shader = preload("res://assets/vfx/saber_guard.gdshader")
		guard_bubble.material_override = shell
		add_child(guard_bubble)
	if not guarding or guard_stage != stage:
		guard_bubble.material_override.set_shader_parameter("shield_tint", GUARD_COLORS[stage])
	guard_stage = stage
	guarding = true
	guard_bubble.show()

func blocks_hit(source: Vector3) -> bool:
	if not saber_equipped or not guarding or not source.is_finite() or health <= 0.0 or (source.x - global_position.x) * facing <= .01:
		return false
	if sword_pivot:
		PACK_VFX.saber_hit(get_parent(), sword_pivot.to_global(Vector3(.75, 0, 0)), facing, saber_tint())
	guard_hits += 1
	if guard_hits >= GUARD_HITS:
		guard_cooldown = GUARD_RECOVERY
		guarding = false
	else:
		show_guard(guard_hits)
	return true

func take_damage(amount: float, source_position := Vector3.INF) -> void:
	if amount > 0.0 and blocks_hit(source_position):
		return
	if not source_position.is_finite():
		source_position = Vector3.ZERO
	# A patrol hit costs health without changing a mounted rider's jump timing.
	if receive_hit(amount, source_position) and not is_instance_valid(rocket_course):
		var away := signf(global_position.x - source_position.x)
		velocity.x = (away if away != 0.0 else -facing) * 5.4 * contact_recoil_scale
		velocity.y = 2.9 * contact_recoil_scale
		contact_recoil = 0.115
		dash_left = 0.0
		clear_ladder_support()
		ladder = null
		ladder_lock = 0.24

func take_projectile_damage(amount: float, source := Vector3.INF) -> void:
	if amount > 0.0 and blocks_hit(source):
		return
	if run_module == "slipstream" and not dash_evade_used and health > 0.0 and dash_left > 0.0 and dash_elapsed < 0.09:
		dash_evade_used = true
		restore_energy(4.0, true)
		return
	receive_hit(amount, Vector3.ZERO)

func take_boss_hit(amount: float, source: Vector3, sector: int, recoil := false) -> void:
	var previous := health
	if recoil:
		take_damage(amount, source)
	else:
		take_projectile_damage(amount, source)
	if health <= 0.0 or health >= previous or sector < 1 or sector >= BOSS_DEBUFFS.size():
		return
	if boss_debuff != sector:
		debuff_tick = 2.0 if sector == 4 else 1.0
	boss_debuff = sector
	debuff_left = 6.0 if sector == 4 else (4.0 if sector in [2, 7] else 3.0)

func clear_boss_debuff() -> void:
	boss_debuff = 0
	debuff_left = 0.0
	debuff_tick = 0.0
	shock_stun = 0.0

func update_boss_debuff(delta: float) -> void:
	shock_stun = maxf(0.0, shock_stun - delta)
	if boss_debuff == 0 or health <= 0.0:
		return
	debuff_left -= delta
	debuff_tick -= delta
	if debuff_tick <= .001 and boss_debuff in [1, 2, 4, 7]:
		var shock := boss_debuff == 4
		debuff_tick += 2.0 if shock else 1.0
		if shock:
			shock_stun = .26
			dash_left = 0.0
		if not local_prediction:
			var damage := max_health * (.022 if shock else .033)
			health = maxf(0.0, health - damage)
			show_damage.call_deferred(damage, boss_debuff == 1)
			health_changed.emit(health, max_health)
			if health <= 0.0:
				clear_boss_debuff()
				died.emit()
	if debuff_left <= .001:
		boss_debuff = 0
		debuff_left = 0.0

func receive_hit(amount: float, source_position: Vector3) -> bool:
	if dash_left > 0.0 and dash_elapsed < dash_guard_time:
		return false
	var damage := mitigate_damage(amount)
	if phoenix_recovery > 0.0 and not phoenix_spent and invulnerable_time <= 0.0 and health > 0.0 and damage >= health:
		phoenix_spent = true
		invulnerable_time = 1.3
		restore_health(maxf(0.0, max_health * phoenix_recovery - health), true)
		return false
	var before := health
	super.take_damage(damage, source_position)
	return react_to_hit(before)

func react_to_hit(previous_health: float) -> bool:
	if health >= previous_health:
		return false
	play_hurt_feedback(not remote_input)
	hurt.emit()
	if health <= 0.0:
		return false
	invulnerable_time = 0.65 + extra_hit_immunity
	if impact_energy_fraction > 0.0:
		restore_energy(max_energy * impact_energy_fraction, true)
	return true

func play_hurt_feedback(local_feedback: bool) -> void:
	if local_feedback:
		RiftAudio.play_effect(&"armor_hit")
		RiftSettings.rumble()
	if not visible or health <= 0.0:
		return
	if hurt_flash and hurt_flash.is_valid():
		hurt_flash.kill()
	if not hurt_shell:
		hurt_shell = ShaderMaterial.new()
		hurt_shell.shader = CHARGE_SHELL
		hurt_shell.set_shader_parameter("charge_color", Color("ff445c"))
	hurt_shell.set_shader_parameter("intensity", 1.9)
	refresh_suit_overlay()
	hurt_flash = create_tween()
	hurt_flash.tween_property(hurt_shell, "shader_parameter/intensity", 0.0, 0.28)
	hurt_flash.tween_callback(func():
		hurt_shell = null
		refresh_suit_overlay()
	)
