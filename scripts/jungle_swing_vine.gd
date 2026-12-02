extends Node3D

const JADE := preload("res://assets/machine_jungle/jade.tres")
const BARK := preload("res://assets/machine_jungle/tread.tres")
const FERN := preload("res://assets/machine_jungle/fern.tres")
const VINE_GLOW := Color("c3ff6f")
const LINK_COUNT := 8

@export var length := 4.4
var links: Array[Node3D] = []
var grip_root: Node3D
var display_angle := 0.0
var bend := 0.0
var leader: WeakRef
var remote_angle := INF

func _ready() -> void:
	add_to_group(&"jungle_swing")
	var crown := SphereMesh.new()
	crown.radius = 0.5
	crown.height = 1.0
	RiftProjectile.part(self, crown, BARK, Vector3(0, 0, -0.8), Vector3(2.8, 0.65, 2.0))
	var leaf := SphereMesh.new()
	leaf.radius = 0.5
	leaf.height = 1.0
	for index in LINK_COUNT:
		var link := Node3D.new()
		add_child(link)
		links.append(link)
		var section := CylinderMesh.new()
		section.radial_segments = 8
		section.top_radius = lerpf(0.15, 0.065, float(index) / LINK_COUNT)
		section.bottom_radius = lerpf(0.15, 0.065, float(index + 1) / LINK_COUNT)
		section.height = length / LINK_COUNT + 0.08
		RiftProjectile.part(link, section, BARK, Vector3.ZERO, Vector3.ONE)
		if index % 2 == 1:
			var side := -1.0 if index % 4 == 1 else 1.0
			var sprout := RiftProjectile.part(link, leaf, FERN, Vector3(side * 0.19, 0.12, 0.04), Vector3(0.55, 0.12, 0.24))
			sprout.rotation.z = side * 0.58
	grip_root = Node3D.new()
	add_child(grip_root)
	var loop := TorusMesh.new()
	loop.inner_radius = 0.14
	loop.outer_radius = 0.24
	var grip := RiftProjectile.part(grip_root, loop, JADE, Vector3.ZERO, Vector3.ONE)
	grip.rotation.x = PI * 0.5
	var marker := RiftProjectile.part(grip_root, leaf, RiftProjectile.light_paint(VINE_GLOW, 1.75), Vector3(0.0, 0.20, 0.045), Vector3(.18, .13, .16))
	marker.name = "GripMarker"
	display_angle = angle_at(0.0)
	pose_vine()

func angle_at(elapsed: float) -> float:
	return -0.82 * cos(elapsed * 2.85)

func hang_at(elapsed: float) -> Vector3:
	var angle := angle_at(elapsed)
	return global_position + Vector3(sin(angle) * length, -cos(angle) * length - 0.58, 0.0)

func capture(rider: Node3D) -> void:
	leader = weakref(rider)

func current_angle() -> float:
	var rider: Node3D = leader.get_ref() if leader else null
	if is_instance_valid(rider) and rider.jungle_vine == self and rider.visible:
		return angle_at(rider.jungle_swing_time)
	return angle_at(0.0)

func _process(delta: float) -> void:
	var rider: Node3D = leader.get_ref() if leader else null
	var attached: bool = is_instance_valid(rider) and rider.jungle_vine == self and rider.visible
	var predicting: bool = attached and rider.local_prediction
	var angle := remote_angle if is_finite(remote_angle) and not predicting else current_angle()
	var previous := display_angle
	display_angle = angle if attached and (predicting or not is_finite(remote_angle)) else lerpf(display_angle, angle, 1.0 - exp(-delta * 18.0))
	var motion := (display_angle - previous) / maxf(delta, 0.001)
	bend = lerpf(bend, clampf(-motion * length * .048, -.55, .55), 1.0 - exp(-delta * 12.0))
	if not is_equal_approx(display_angle, previous) or absf(bend) > .0002:
		pose_vine()

func pose_vine() -> void:
	var reach := Vector3(sin(display_angle), -cos(display_angle), 0) * length
	var across := Vector3(cos(display_angle), sin(display_angle), 0)
	var previous := Vector3.ZERO
	for index in links.size():
		var along := float(index + 1) / LINK_COUNT
		var end := reach * along + across * (sin(PI * along) * bend)
		var span := end - previous
		var link := links[index]
		link.position = (end + previous) * .5
		link.rotation.z = atan2(span.x, -span.y)
		link.scale.y = span.length() * LINK_COUNT / length
		previous = end
	grip_root.position = reach
	grip_root.rotation.z = links.back().rotation.z
