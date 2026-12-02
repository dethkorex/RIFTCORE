extends Node3D
@export var dimensions := Vector3(3,10,3.2)
@export var speed := 9.0
@export var direction := Vector3.UP
@export var bypass_control: NodePath
@onready var control := get_node_or_null(bypass_control) if not bypass_control.is_empty() else null
var bypass_effect: Node3D

func _ready() -> void:
	add_to_group(&"abyssal_current")
	if is_instance_valid(control):
		bypass_effect = preload("res://scripts/abyssal_fx.gd").new()
		bypass_effect.dimensions = Vector3(dimensions.y, dimensions.x, dimensions.z)
		bypass_effect.direction = direction
		bypass_effect.active = false
		add_child(bypass_effect)
	set_process(is_instance_valid(bypass_effect))

func _process(_delta: float) -> void:
	bypass_effect.active = control.shown_power == 1

func contains(at: Vector3) -> bool:
	var p := to_local(at)
	return absf(p.x)<dimensions.x*.5 and absf(p.y)<dimensions.y*.5 and absf(p.z)<dimensions.z*.5
func apply_to(actor: RiftPlayer, delta: float) -> void:
	if contains(actor.global_position) and not actor.controls_suspended and actor.health>0 and actor.contact_recoil<=0:
		if is_instance_valid(control) and control.shown_power != 1:
			return
		if absf(direction.x)>.5:
			actor.velocity.x=move_toward(actor.velocity.x,speed*direction.x,85.0*delta)
		else:
			actor.velocity.y=move_toward(actor.velocity.y,speed*direction.y,85.0*delta)
		actor.air_dash_available=true
