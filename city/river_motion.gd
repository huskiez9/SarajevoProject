extends RefCounted

const WATER_LAYER := 2
var flow_cells: Dictionary
var tile_size: float

func _init(sections: Dictionary, district_tile_size: float = 1024.0) -> void:
	flow_cells = sections
	tile_size = district_tile_size

func sample(body: CharacterBody3D) -> Dictionary:
	var feet := body.global_position
	var origin := feet + Vector3.UP * 2.1
	var query := PhysicsRayQueryParameters3D.create(origin, feet - Vector3.UP * .06, WATER_LAYER)
	query.hit_back_faces = true
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var depth := float(hit.position.y) - feet.y
	if depth <= .14:
		return {}
	var tile := Vector2i(floori(feet.x / tile_size), floori(feet.z / tile_size))
	var records: Array = flow_cells.get("%s_%s" % [tile.x, tile.y], [])
	var nearest := 53.0 * 53.0
	var current := Vector3.ZERO
	for row: Array in records:
		var distance := Vector2(feet.x - float(row[0]), feet.z - float(row[1])).length_squared()
		if distance < nearest:
			nearest = distance
			var speed := .72 if row[4] == "Miljacka" else .50
			current = Vector3(float(row[2]), 0, float(row[3])) * speed
	return {"depth": depth, "current": current, "height": hit.position.y}

func advance(body: CharacterBody3D, state: Dictionary, direction: Vector3, delta: float, paddle: bool) -> void:
	var depth: float = state.depth
	var current: Vector3 = state.current
	var afloat := depth > .65 or (not body.is_on_floor() and depth > .45)
	var target := current * .42 + direction * 2.0
	if afloat:
		target = current + direction * 2.75
	body.velocity.x = move_toward(body.velocity.x, target.x, 9.0 * delta)
	body.velocity.z = move_toward(body.velocity.z, target.z, 9.0 * delta)
	if afloat:
		var rest_depth := .40 if paddle else .92
		var buoyancy := (depth - rest_depth) * 11.0 - body.velocity.y * 4.8
		body.velocity.y = clampf(body.velocity.y + buoyancy * delta, -2.5, 3.1)
	else:
		body.velocity.y -= 6.0 * delta
	body.move_and_slide()
