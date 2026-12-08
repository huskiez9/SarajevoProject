extends RefCounted

const BUILDING_LAYER := 8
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
]


static func place_nearby(parent: Node3D, player_position: Vector3, placed: Dictionary) -> void:
	for i in SITES.size():
		var site: Array = SITES[i]
		var anchor: Vector3 = site[0]
		if placed.has(i) or Vector2(anchor.x-player_position.x,anchor.z-player_position.z).length_squared() > 100.0*100.0:
			continue
		var wall := _find_wall(parent.get_world_3d().direct_space_state, anchor, site[2])
		if not wall.is_empty():
			placed[i] = _paint(parent, wall.position, wall.normal, site[2], PAINTS[site[1]])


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
					return {"position": anchor, "normal": normal}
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
	pigment.emission_energy_multiplier = .09
	pigment.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
