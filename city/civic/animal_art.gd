extends RefCounted

const SHADER := preload("res://city/civic/animal_sprite.gdshader")

static var materials: Dictionary[Texture2D, ShaderMaterial] = {}

static func apply(sprite: Sprite3D, animal: int) -> void:
	var artwork := sprite.texture
	if not materials.has(artwork):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("artwork", artwork)
		material.set_shader_parameter("atlas_grid", Vector2(sprite.hframes, sprite.vframes))
		material.set_shader_parameter("animal", animal)
		materials[artwork] = material
	sprite.material_override = materials[artwork]
