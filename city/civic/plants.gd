extends RefCounted

const FOLIAGE := preload("res://city/civic/foliage.gdshader")
const TREE_SPRITES := [preload("res://city/civic/linden_tree.png"), preload("res://city/civic/poplar_painted.png"),
	preload("res://city/civic/fir_painted.png")]
const GROUND_SPRITES := [preload("res://city/civic/grass_painted.png"), preload("res://city/civic/shrub_painted.png"),
	preload("res://city/civic/lilies_painted.png"), preload("res://city/civic/poppies_painted.png")]
const BLOOM_PATCHES := [Vector2(-1730,-2052), Vector2(137,-91), Vector2(449,345),
	Vector2(-3415,1034), Vector2(451,-95), Vector2(-965,113)]

static var _cards: Dictionary[Texture2D, QuadMesh] = {}

static func trees(parent: Node3D, positions: Array, form: int) -> void:
	var transforms: Array[Transform3D] = []
	var widths := [.86, .45, .62]
	for tree: Array in positions:
		var height := clampf(tree[3], 2.5, 22.0)
		var size := Vector2(widths[form] * height, height)
		var root := Vector3(tree[0], tree[1] - .10, tree[2])
		transforms.append(Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1.0)), root))
	_batch(parent, transforms, TREE_SPRITES[form], .055, Vector2(2300.0, 3100.0), true)

static func understory(parent: Node3D, plants: Array) -> void:
	var groups: Array[Array] = [[], [], [], []]
	var district_plants := parent.name == "Understory"
	for plant: Array in plants:
		var kind := int(plant[3])
		var height := float(plant[4])
		var width := height * (1.55 if kind == 1 else .92)
		var root := Vector3(plant[0], plant[1] - .035, plant[2])
		groups[kind].append(Transform3D(Basis.from_scale(Vector3(width, height, 1.0)), root))
		if district_plants and kind != 1:
			_add_field_blooms(groups, root, kind)
	for kind in groups.size():
		var transforms: Array[Transform3D] = []
		transforms.assign(groups[kind])
		var range_m := Vector2(70.0, 104.0) if kind >= 2 else Vector2(52.0, 78.0)
		if kind == 1:
			range_m = Vector2(135.0, 205.0)
		_batch(parent, transforms, GROUND_SPRITES[kind], .17 if kind != 1 else .11, range_m, false)

static func _add_field_blooms(groups: Array[Array], root: Vector3, kind: int) -> void:
	var seed := posmod(hash(Vector2(root.x,root.z)), 1009)
	var in_patch := false
	for center: Vector2 in BLOOM_PATCHES:
		if center.distance_squared_to(Vector2(root.x,root.z)) < 20.0 * 20.0:
			in_patch = true
			break
	if not in_patch and (kind != 2 or seed % 4 != 0):
		return
	var count := 7 if in_patch else 2
	for i in count:
		var angle := i * 2.39996 + float(seed) * .29
		var radius := .13 + float(i) * .075
		var at := root + Vector3(cos(angle)*radius, -.014, sin(angle)*radius)
		var height := .32 + float(posmod(seed+i*13,19)) * .016
		var species := 2 if in_patch and (seed+i) % 4 == 0 else 3
		groups[species].append(Transform3D(Basis.from_scale(Vector3(height*.87,height,1.0)), at))


static func _batch(parent: Node3D, transforms: Array[Transform3D], sprite: Texture2D,
		sway: float, range_m: Vector2, shadows: bool) -> void:
	if transforms.is_empty():
		return
	var card: QuadMesh = _cards.get(sprite)
	if card == null:
		card = _make_card(sprite, sway, range_m, shadows)
		_cards[sprite] = card

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = card
	batch.instance_count = transforms.size()
	for index in transforms.size():
		var pose := transforms[index]
		var shade := .85 + float(posmod(hash(pose.origin), 1024)) / 1024.0 * .21
		batch.set_instance_transform(index, pose)
		batch.set_instance_color(index, Color(shade, shade, shade * .94))

	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.extra_cull_margin = 12.0
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

static func _make_card(sprite: Texture2D, sway: float, range_m: Vector2, shadows: bool) -> QuadMesh:
	var card := QuadMesh.new()
	card.center_offset = Vector3(0.0, .5, 0.0)
	card.subdivide_depth = 4 if shadows else 1
	var material := ShaderMaterial.new()
	material.shader = FOLIAGE
	material.set_shader_parameter("sprite", sprite)
	material.set_shader_parameter("sway", sway)
	material.set_shader_parameter("painted_grid", Vector2(116,148) if shadows else Vector2(64,82))
	if sprite == GROUND_SPRITES[2] or sprite == GROUND_SPRITES[3]:
		material.set_shader_parameter("petal_bounce", .24)
	material.set_shader_parameter("bend_base", .23 if shadows else .0)
	material.set_shader_parameter("fade_start", range_m.x)
	material.set_shader_parameter("fade_end", range_m.y)
	card.material = material
	return card
