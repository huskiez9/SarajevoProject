extends Node3D

const AnimalArt := preload("res://city/civic/animal_art.gd")
const CATS := preload("res://city/civic/cats_painted.png")
const PIGEONS := preload("res://city/civic/pigeons_painted.png")
const SEBILJ := Vector2(143.43, -164.18)
const CELL_SIZE := 58.0

class Animal extends Node3D:
	var sprite := Sprite3D.new()
	var cat := false
	var roof_allowed := false
	var state := 0 # resting, walking, hopping, flying
	var rest := 0.0
	var elapsed := 0.0
	var duration := 1.0
	var start := Vector3.ZERO
	var target := Vector3.ZERO
	var home := Vector3.ZERO
	var motion := Vector3.RIGHT
	var coat := 0

var player: CharacterBody3D
var neighborhoods: Dictionary = {}
var flock: Array[Animal] = []
var rng := RandomNumberGenerator.new()
var refresh := 0.0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	refresh -= delta
	if refresh <= 0.0:
		refresh = 1.25
		_populate()
	for group: Array in neighborhoods.values():
		for animal: Animal in group:
			_move_animal(animal, delta)
	for animal in flock:
		_move_animal(animal, delta)

func _populate() -> void:
	var at := player.global_position
	var center := Vector2i(floori(at.x/CELL_SIZE), floori(at.z/CELL_SIZE))
	for cell: Vector2i in neighborhoods.keys():
		if absi(cell.x-center.x)>1 or absi(cell.y-center.y)>1:
			for animal: Animal in neighborhoods[cell]:
				animal.queue_free()
			neighborhoods.erase(cell)
	for x in range(center.x-1,center.x+2):
		for z in range(center.y-1,center.y+2):
			var cell := Vector2i(x,z)
			if neighborhoods.has(cell):
				continue
			var group: Array[Animal] = []
			var local_rng := RandomNumberGenerator.new()
			local_rng.seed = hash(cell)
			for attempt in 12:
				var point := Vector3((x+local_rng.randf_range(.14,.86))*CELL_SIZE,at.y,
					(z+local_rng.randf_range(.14,.86))*CELL_SIZE)
				if point.distance_squared_to(at)<49.0:
					continue
				var hit := _surface(point,6.0,13.0)
				if _dry(hit):
					var near_fountain := Vector2(point.x,point.z).distance_to(SEBILJ)<38.0
					var cat := not near_fountain and (group.is_empty() or posmod(hash(cell),3) == 1)
					group.append(_spawn(hit.position,cat,false,local_rng.randi_range(0,3)))
					if group.size() == 2:
						break
			if not group.is_empty():
				neighborhoods[cell] = group
	var close := Vector2(at.x, at.z).distance_to(SEBILJ)<125.0
	if close and flock.is_empty():
		for index in 14:
			var angle := index * 2.39996
			var point := SEBILJ + Vector2.from_angle(angle) * (4.8+index*.60)
			var hit := _surface(Vector3(point.x, 49.6, point.y), 2.0, 4.5)
			if _dry(hit):
				flock.append(_spawn(hit.position,false,true,0))
	elif not close and not flock.is_empty():
		for animal in flock:
			animal.queue_free()
		flock.clear()

func _spawn(point: Vector3, cat: bool, roof_allowed: bool, coat: int) -> Animal:
	var animal := Animal.new()
	animal.cat = cat
	animal.coat = coat
	animal.roof_allowed = roof_allowed
	animal.sprite.texture = CATS if cat else PIGEONS
	animal.sprite.hframes = 4 if cat else 6
	animal.sprite.vframes = 4 if cat else 1
	animal.sprite.pixel_size = .005 if cat else .004
	animal.sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	animal.sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	animal.sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	animal.sprite.position.y = .30 if cat else .22
	animal.sprite.frame = coat * 4 if cat else 0
	AnimalArt.apply(animal.sprite, 0 if cat else 1)
	animal.add_child(animal.sprite)
	animal.position = point
	animal.home = point
	animal.rest = rng.randf_range(.3,2.4)
	add_child(animal)
	return animal

func _surface(point: Vector3, up: float, down: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(point+Vector3.UP*up,point-Vector3.UP*down,
		3, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)

func _dry(hit: Dictionary) -> bool:
	return not hit.is_empty() and hit.normal.y > .72 and (hit.collider.collision_layer & 2) == 0

func _clear(a: Vector3, b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a,b,1,[player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _move_animal(animal: Animal, delta: float) -> void:
	var at := animal.position
	if animal.state == 0:
		animal.rest -= delta
		if animal.rest <= 0.0:
			_choose_move(animal)
		return
	animal.elapsed += delta
	var t := clampf(animal.elapsed/animal.duration,0.0,1.0)
	var next := animal.start.lerp(animal.target,t)
	match animal.state:
		1:
			var contact := _surface(Vector3(next.x,at.y,next.z),.38,.40)
			if not _dry(contact):
				_rest(animal)
				return
			next.y = contact.position.y
			if not _clear(at+Vector3.UP*.22,next+Vector3.UP*.22):
				_rest(animal)
				return
			animal.sprite.frame = animal.coat*4+int(animal.elapsed*9.0)%4
		2:
			var contact := _surface(next, .34, .40)
			if not _dry(contact):
				animal.position = animal.start
				_rest(animal)
				return
			next.y = contact.position.y + sin(t*PI)*.14
			animal.sprite.frame = int(animal.elapsed*12.0)%2
		3:
			next.y += sin(t*PI)*2.5
			if not _clear(at+Vector3.UP*.22,next+Vector3.UP*.22):
				animal.position = animal.start
				_rest(animal)
				return
			animal.sprite.frame = 2+int(animal.elapsed*13.0)%4
	animal.position = next
	var camera := get_viewport().get_camera_3d()
	if camera:
		animal.sprite.flip_h = animal.motion.dot(camera.global_basis.x) < 0.0
	if t >= 1.0:
		_rest(animal)

func _rest(animal: Animal) -> void:
	animal.state = 0
	animal.rest = rng.randf_range(.3,1.45) if not animal.cat else rng.randf_range(.65,3.2)
	animal.sprite.frame = animal.coat*4 if animal.cat else 0

func _choose_move(animal: Animal) -> void:
	var at := animal.position
	var angle := rng.randf_range(0.0,TAU)
	var direction := Vector3(cos(angle),0,sin(angle))
	var nearby := at.distance_squared_to(player.global_position)<7.0
	var fly := not animal.cat and (nearby or rng.randf()<.20 or at.y>animal.home.y+1.0)
	var anchor := animal.home if fly else at
	var length := rng.randf_range(5.0,14.0) if fly else (rng.randf_range(1.2,4.6) if animal.cat else rng.randf_range(.35,1.15))
	var point := anchor+direction*length
	if point.distance_squared_to(animal.home)>100.0 and not fly:
		point = animal.home+direction*2.0
	var high := fly and animal.roof_allowed and at.y<animal.home.y+1.0 and rng.randf()<.62
	var hit := _surface(point, 17.0 if high else (.95 if fly else .46), 4.0 if fly else .65)
	if not _dry(hit):
		_rest(animal)
		return
	var target: Vector3 = hit.position
	if fly:
		var crest := (at+target)*.5
		crest.y = maxf(at.y,target.y)+1.6
		if not _clear(at+Vector3.UP*.28,crest) or not _clear(crest,target+Vector3.UP*.28):
			_rest(animal)
			return
	elif not _clear(at+Vector3.UP*.24,target+Vector3.UP*.24):
		_rest(animal)
		return
	animal.start = at
	animal.target = target
	animal.motion = target-at
	animal.elapsed = 0.0
	animal.duration = maxf(.25,animal.motion.length()/(5.0 if fly else (1.22 if animal.cat else 2.25)))
	animal.state = 3 if fly else (1 if animal.cat else 2)
