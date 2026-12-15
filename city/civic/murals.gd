extends RefCounted

const BUILDING_LAYER := 8
const HANGING_SPACING := 110.0
const WALL_RETRY_MS := 3000
const HANGING := preload("res://city/civic/wall_hanging.gdshader")
const PRINTS := [
	preload("res://city/civic/print_river_painted.png"),
	preload("res://city/civic/print_roofs_painted.png"),
	preload("res://city/civic/print_dusk_painted.png"),
]
const CLOTH := preload("res://city/civic/republic_flag_painted.png")
const PAINTS := [
	preload("res://city/civic/mural_miljacka.png"),
	preload("res://city/civic/mural_mahala.png"),
	preload("res://city/civic/mural_flowers.png"),
]
const SITES := [
	[Vector3(126,48.69,-155), 1, Vector2(3.55,1.72)],
	[Vector3(-408,49,1), 0, Vector2(4.1,1.97)],
	[Vector3(-2485,36,744), 0, Vector2(3.9,1.87)],
	[Vector3(-1458,59.8,-1078), 2, Vector2(3.7,1.78)],
	[Vector3(419,79.3,354), 1, Vector2(3.8,1.82)],
	[Vector3(-1721,43.9,176), 0, Vector2(3.0,1.64)],
	[Vector3(-5124,15.2,850), 2, Vector2(3.1,1.72)],
	[Vector3(-9780,-1.8,2734), 2, Vector2(3.15,1.62)],
]


static func place_nearby(parent: Node3D, player_position: Vector3, placed: Dictionary, retries: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	for i in SITES.size():
		var site: Array = SITES[i]
		var anchor: Vector3 = site[0]
		if placed.has(i) or now < int(retries.get(i, 0)) \
				or Vector2(anchor.x-player_position.x,anchor.z-player_position.z).length_squared() > 100.0*100.0:
			continue
		var wall := _find_wall(parent.get_world_3d().direct_space_state, anchor, site[2])
		if wall.is_empty():
			retries[i] = now + WALL_RETRY_MS
			continue
		retries.erase(i)
		placed[i] = _paint(parent, wall.position, wall.normal, site[2], PAINTS[site[1]])
		_add_hanging(parent, wall, site[2], i < 5 and i % 2 == 0, PRINTS[site[1]])


static func _find_wall(space: PhysicsDirectSpaceState3D, at: Vector3, size: Vector2) -> Dictionary:
	var height := at + Vector3.UP * 2.68
	for offset: Vector3 in [Vector3.ZERO, Vector3(4,0,0), Vector3(-4,0,0),
			Vector3(0,0,4), Vector3(0,0,-4)]:
		var start := height + offset
		for i in 16:
			var angle := TAU * float(i) / 16.0
			var along := Vector3(cos(angle),0,sin(angle))
			var hit := _ray(space, start, start + along*28.0)
			if hit.is_empty() or absf(hit.normal.y) > .10 or hit.normal.dot(along) > -.65:
				continue
			var normal: Vector3 = hit.normal
			var right := Vector3.UP.cross(normal).normalized()
			for slide: float in [0.0, -1.2, 1.2]:
				var anchor: Vector3 = hit.position + right*slide
				if _fits_wall(space, anchor, normal, right, size, hit.collider):
					return {"position": anchor, "normal": normal, "collider": hit.collider}
	return {}


static func _fits_wall(space: PhysicsDirectSpaceState3D, at: Vector3, normal: Vector3,
		right: Vector3, size: Vector2, collider: Object) -> bool:
	for x in [-.51, 0.0, .51]:
		for y in [-.51, 0.0, .51]:
			var corner: Vector3 = at + right * (size.x*x) + Vector3.UP * (size.y*y)
			var hit := _ray(space, corner + normal*.13, corner - normal*.13)
			if hit.is_empty() or hit.collider != collider or hit.normal.dot(normal) < .97:
				return false
	return true


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to,BUILDING_LAYER)
	query.hit_back_faces = false
	return space.intersect_ray(query)


static func _paint(parent: Node3D, at: Vector3, normal: Vector3, size: Vector2, art: Texture2D) -> MeshInstance3D:
	var mural := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	var pigment := StandardMaterial3D.new()
	pigment.albedo_texture = art
	pigment.roughness = 1.0
	pigment.emission_enabled = true
	pigment.emission_texture = art
	pigment.emission_energy_multiplier = .035
	pigment.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	pigment.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	pigment.alpha_scissor_threshold = .42
	pigment.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = pigment
	mural.mesh = quad
	mural.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mural)
	mural.global_position = at + normal*.025
	mural.look_at(mural.global_position+normal,Vector3.UP,true)
	return mural


static func _add_hanging(parent: Node3D, wall: Dictionary, mural_size: Vector2, cloth: bool, artwork: Texture2D) -> void:
	var position: Vector3 = wall.position
	for existing in parent.get_tree().get_nodes_in_group("animated_wall_hangings"):
		if existing.get_parent() == parent and existing.global_position.distance_squared_to(position) < HANGING_SPACING ** 2:
			return
	var normal: Vector3 = wall.normal
	var right := Vector3.UP.cross(normal).normalized()
	var size := Vector2(.92, .46) if cloth else Vector2(.72, .55)
	var space := parent.get_world_3d().direct_space_state
	var horizontal := right * (mural_size.x * .5 + size.x * .5 + .22)
	var above := Vector3.UP * (mural_size.y * .5 + size.y * .5 + .18)
	for offset in [horizontal, -horizontal, above]:
		var at: Vector3 = wall.position + offset
		if not _fits_wall(space, at, normal, right, size, wall.collider):
			continue
		var quad := QuadMesh.new()
		quad.size = size
		quad.subdivide_width = 9
		quad.subdivide_depth = 7
		var material := ShaderMaterial.new()
		material.shader = HANGING
		material.set_shader_parameter("design", CLOTH if cloth else artwork)
		material.set_shader_parameter("motion", .043 if cloth else .018)
		material.set_shader_parameter("hanging_size", size)
		material.set_shader_parameter("wind_phase", float(posmod(hash(Vector2(at.x, at.z)), 1000)) * TAU / 1000.0)
		material.set_shader_parameter("loose_corner", .0 if cloth else 1.0)
		quad.material = material
		var hanging := MeshInstance3D.new()
		hanging.name = "WallCloth" if cloth else "PinnedPrint"
		hanging.mesh = quad
		hanging.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(hanging)
		hanging.add_to_group("animated_wall_hangings")
		hanging.global_position = at + normal * .032
		hanging.look_at(hanging.global_position + normal, Vector3.UP, true)
		return
