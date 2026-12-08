extends Node3D

const AnimalArt := preload("res://city/civic/animal_art.gd")
const BIRD_FRAMES := preload("res://city/retro_textures/birds_painted.png")
var random := RandomNumberGenerator.new()
var next_flock := 0.0
var flock: Array[Sprite3D] = []
var headings: Array[Vector3] = []
var elapsed := 0.0

func _ready() -> void:
	random.randomize()
	next_flock = random.randf_range(18.0, 42.0)

func _process(delta: float) -> void:
	if flock.is_empty():
		next_flock -= delta
		if next_flock <= 0.0:
			_start_flock()
		return
	elapsed += delta
	for i in flock.size():
		var bird := flock[i]
		bird.position += headings[i] * delta
		bird.position.y += sin(elapsed * 1.4 + float(i)) * .37 * delta
		bird.frame = posmod(int(elapsed * 8.0 + float(i) * 1.7), 4)
		bird.rotation.z = sin(elapsed * .56 + float(i)) * .12
	if elapsed > 18.0:
		for bird in flock:
			bird.queue_free()
		flock.clear()
		headings.clear()
		next_flock = random.randf_range(36.0, 104.0)

func _start_flock() -> void:
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		next_flock = 5.0
		return
	elapsed = 0.0
	var forward := -camera.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < .04:
		forward = Vector3.FORWARD
	forward = forward.normalized().rotated(Vector3.UP, random.randf_range(-.35, .35))
	var lateral := forward.cross(Vector3.UP).normalized()
	var direction := 1.0 if random.randf() < .5 else -1.0
	var place := camera.global_position + forward * random.randf_range(90.0, 165.0)
	place += lateral * direction * -70.0 + Vector3.UP * random.randf_range(25.0, 49.0)
	for i in random.randi_range(1, 4):
		var bird := Sprite3D.new()
		bird.texture = BIRD_FRAMES
		bird.hframes = 4
		bird.pixel_size = random.randf_range(.0078, .0124)
		bird.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bird.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		bird.shaded = false
		bird.flip_h = direction < 0.0
		AnimalArt.apply(bird, 2)
		add_child(bird)
		bird.global_position = place + lateral * random.randf_range(-7.0, 7.0)
		bird.global_position += Vector3.UP * random.randf_range(-3.0, 3.5)
		flock.append(bird)
		headings.append(lateral * direction * random.randf_range(7.5, 11.5) + forward * 2.4)
