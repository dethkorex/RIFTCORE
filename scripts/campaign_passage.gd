@tool
extends Node3D

const Envelope := preload("res://scripts/cavern_envelope.gd")
const Zone := preload("res://scripts/biome_zone.gd")
const DeckArt := preload("res://scripts/sector_deck_art.gd")
const Surface := preload("res://assets/campaign/sector_surface.gdshader")
const Chamfer := preload("res://scripts/factory_chamfer.gd")

## Coordinates share the gameplay plane. Each span stores left X, right X and
## the two tread heights. Space between spans is an intentional jump.
@export_range(1, 10) var sector := 1
@export var spans: Array[Vector4] = []
@export var ceiling := PackedVector2Array()
@export var entry := Vector2.ZERO
@export var rejoin := Vector2.ZERO
@export var entry_walk_off := 0.0
## X, top tread, bottom tread. Zero means the route rejoins without a hatch.
@export var ascent := Vector3.ZERO
@export var hatch_width := 2.35
@export var reward := Vector2.ZERO
## X, underside and width of a low slide baffle.
@export var baffle := Vector3.ZERO
@export var seal := Vector2.ZERO
@export var field := Vector4.ZERO
@export var exploration_branch := false

var palette: Array
var surface: Texture2D
var finish: Material

func _ready() -> void:
	if spans.is_empty():
		return
	palette = DeckArt.PALETTES[sector - 1]
	surface = load(kit_path() + "surfaces/sector_wall.jpg")
	var tread := ShaderMaterial.new()
	tread.shader = Surface
	tread.set_shader_parameter("terrain_albedo", surface)
	tread.set_shader_parameter("surface_tint", Color(palette[1]).lightened(.25))
	tread.set_shader_parameter("roughness", .76)
	tread.set_shader_parameter("texture_scale", .42)
	finish = tread
	add_to_group(&"exploration_branch" if exploration_branch else &"campaign_passage")
	for span in spans:
		build_span(span)
	if ceiling.size() > 1:
		var shell := Envelope.new()
		shell.ceiling = ceiling
		shell.roof_thickness = .54
		shell.lower_edge = minf(spans.front().z, spans.back().w) - 2.0
		shell.rock = surface
		shell.stone_tint = Color(palette[1]).lightened(.20)
		add_child(shell)
	if ascent != Vector3.ZERO:
		var hatch := (load(kit_path() + "terrain/climb_platform_center.tscn") as PackedScene).instantiate()
		hatch.name = "ReturnHatch"
		hatch.position = Vector3(ascent.x, ascent.y, 0)
		hatch.deck_width = hatch_width
		hatch.climb_height = ascent.y - ascent.z
		add_child(hatch)
	if baffle.z > 0:
		var rib := StaticBody3D.new()
		rib.name = "SlideBaffle"
		rib.position = Vector3(baffle.x, baffle.y + .53, -.35)
		rib.add_to_group(&"no_wall_kick")
		add_child(rib)
		box(rib, Vector3(baffle.z, 1.06, 3.8), Vector3.ZERO, finish, true)
		box(rib, Vector3(baffle.z, .06, .035), Vector3(0, -.49, 1.915), guide_material(), false)
	if seal != Vector2.ZERO:
		var barricade := preload("res://scripts/breakable_barricade.gd").new()
		barricade.name = "FracturedSeal"
		barricade.accent = Color(palette[2])
		barricade.position = Vector3(seal.x, seal.y, 0)
		add_child(barricade)
	if field != Vector4.ZERO:
		var zone := Zone.new()
		zone.name = "PassageField"
		zone.kind = int(field.x) as Zone.Kind
		zone.position = Vector3(field.y, field.z, 0)
		zone.dimensions = Vector3(field.w, 2.6, 2.9)
		zone.tint = Color(palette[2])
		add_child(zone)
	build_guides()
	if exploration_branch:
		finish_return_shutter()

func kit_path() -> String:
	return "res://assets/campaign/%s/" % preload("res://scripts/sector_catalog.gd").info(sector).id

func build_span(span: Vector4) -> void:
	var delta := Vector2(span.y - span.x, span.w - span.z)
	var deck := StaticBody3D.new()
	deck.position = Vector3((span.x + span.y) * .5, (span.z + span.w) * .5, 0)
	deck.rotation.z = delta.angle()
	deck.add_to_group(&"no_wall_kick")
	add_child(deck)
	if sector == 3:
		deck.add_to_group(&"ice_deck")
	if exploration_branch:
		# Use the sector's real tread and fascia on the exposed spans. The rear
		# brackets stay out of the movement lane.
		var tread := (load(kit_path() + "surfaces/deck.tscn") as PackedScene).instantiate() as Node3D
		tread.scale = Vector3(delta.length() / 6.0, .76 / .84, .73)
		deck.add_child(tread)
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(delta.length() + .014, .76, 3.5)
		collider.shape = shape
		collider.position.y = -.38
		deck.add_child(collider)
		for edge in [-1.0, 1.0]:
			box(deck, Vector3(.29, 1.3, .42), Vector3(edge * delta.length() * .31, -.8, -1.46), finish, false)
		return
	box(deck, Vector3(delta.length() + .014, .76, 3.5), Vector3.DOWN * .38, finish, true)
	box(deck, Vector3(delta.length(), .14, .035), Vector3(0, -.51, 1.76), guide_material(.20), false)

func box(parent: Node3D, size: Vector3, at: Vector3, material: Material, solid: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.position = at
	visual.mesh = Chamfer.from_box(mesh, .045) if solid else mesh
	visual.material_override = material
	parent.add_child(visual)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = at
		parent.add_child(collider)

func guide_material(energy := .7) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(palette[2])
	material.emission = material.albedo_color
	material.emission_enabled = true
	material.emission_energy_multiplier = energy
	return material

func build_guides() -> void:
	var light := OmniLight3D.new()
	light.position = Vector3(reward.x, reward.y + 1.45, .45)
	light.light_color = Color(palette[2])
	light.light_energy = .8
	light.omni_range = 6.5
	add_child(light)
	# Pair of small recessed markers on the entrance rim. No floating text.
	var guide := guide_material()
	var lip_x := entry.x + entry_walk_off
	for side in [-1.0, 1.0]:
		var marker := Vector3(lip_x + side * .40, entry.y - .12, 1.66)
		if exploration_branch:
			marker = Vector3(lip_x + side * .40, entry.y + .025, 1.10)
		box(self, Vector3(.14, .08, .065), marker, guide, false)

func finish_return_shutter() -> void:
	var shutter := get_node_or_null("ReturnShutter") as AnimatableBody3D
	if not shutter:
		return
	var panel := shutter.get_node("Panel") as MeshInstance3D
	panel.material_override = finish
	var trim := RiftProjectile.light_paint(Color(palette[0]), 0.0)
	for y in [-1.30, 0.0, 1.30]:
		box(shutter, Vector3(.32, .12, 3.55), Vector3(0, y, 0), trim, false)
	for y in [-.8, -.4, 0.0, .4, .8]:
		box(shutter, Vector3(.31, .065, .035), Vector3(0, y, 1.73), guide_material(.56), false)
