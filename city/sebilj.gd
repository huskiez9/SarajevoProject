extends Node3D

const Art := preload("res://city/art.gd")

var display_materials: Dictionary[String, Material] = {}

func _ready() -> void:
	scale.y = 1.34
	var stone := _material("Trim")
	var wood := _material("DarkWood")
	var copper := _material("Copper")
	var bronze := _material("Metal")
	var fountain := _material("Water")
	_ring(3.16, 3.20, .52, Vector3(0, -.11, 0), stone, 8, true)
	_ring(2.79, 2.83, .18, Vector3(0, .24, 0), stone)
	_ring(1.82, 1.86, .59, Vector3(0, .62, 0), stone, 8, true)
	_ring(.84, .94, 1.40, Vector3(0, 1.36, 0), wood, 8, true)
	for index in 8:
		var angle := TAU * index / 8.0
		var next_angle := TAU * (index + 1) / 8.0
		var corner := Vector3(cos(angle), 0, sin(angle))
		var other := Vector3(cos(next_angle), 0, sin(next_angle))
		_ring(.092, .126, 2.19, corner * 1.23 + Vector3.UP * 1.51, wood, 8, true)
		_ring(.148, .151, .19, corner * 1.23 + Vector3.UP * 2.53, wood)
		_ring(.138, .143, .12, corner * 1.23 + Vector3.UP * .62, bronze)
		var a := corner * 1.21
		var b := other * 1.21
		_beam(a + Vector3.UP * 1.68, b + Vector3.UP * 1.68, .055, wood)
		_beam(a + Vector3.UP * 2.37, b + Vector3.UP * 2.37, .063, wood)
		for i in 4:
			var p := a.lerp(b, i / 4.0)
			var q := a.lerp(b, (i + 1.0) / 4.0)
			_beam(p + Vector3.UP * 1.73, q + Vector3.UP * 2.32, .019, wood)
			_beam(p + Vector3.UP * 2.32, q + Vector3.UP * 1.73, .019, wood)
		if index in [1, 5]:
			var direction := (corner + other).normalized()
			var bowl := direction * 1.09
			_ring(.46, .37, .17, bowl + Vector3.UP * .93, stone, 12, true)
			_ring(.39, .39, .018, bowl + Vector3.UP * 1.024, fountain, 12)
			_beam(direction*.73 + Vector3.UP*1.37, direction*1.09 + Vector3.UP*1.37, .034, bronze)
	_ring(1.67, 1.50, .29, Vector3(0, 2.64, 0), wood)
	_ring(1.80, 1.82, .12, Vector3(0, 2.84, 0), copper)
	_ring(1.43, 1.80, .31, Vector3(0, 3.05, 0), copper)
	_ring(1.00, 1.43, .35, Vector3(0, 3.38, 0), copper)
	_ring(.64, 1.00, .30, Vector3(0, 3.70, 0), copper)
	_ring(.25, .64, .20, Vector3(0, 3.95, 0), copper)
	_ring(.024, .25, .34, Vector3(0, 4.22, 0), copper)
	_ring(.09, .075, .14, Vector3(0, 4.45, 0), bronze)

func _material(name: String) -> Material:
	if display_materials.has(name):
		return display_materials[name]
	return Art.paint(name)


func _beam(start: Vector3, end: Vector3, thickness: float, material: Material) -> void:
	var part := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(thickness, thickness, start.distance_to(end))
	shape.material = material
	part.mesh = shape
	add_child(part)
	part.position = (start + end) * .5
	part.look_at(to_global(end), Vector3.UP)

func _ring(top: float, bottom: float, height: float, at: Vector3,
		material: Material, sides := 8, solid := false) -> void:
	var part := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 0
	shape.material = material
	part.mesh = shape
	part.position = at
	add_child(part)
	if solid and display_materials.is_empty():
		part.create_convex_collision()
