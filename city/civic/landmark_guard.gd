extends Node3D

const ART := preload("res://city/civic/landmark_guard.png")
const SPEED := 1.45
const FIRST_PAUSE := 1.2
const TURN_PAUSE := .93
const SIGHT := 8.8

var player: CharacterBody3D
var sprite := Sprite3D.new()
var path := PackedVector3Array()
var step := 1
var direction := 1
var pause := FIRST_PAUSE
var suspicion := 0.0
var clock := 0.0
var facing := Vector3.FORWARD


func _ready() -> void:
	sprite.texture = ART
	sprite.hframes = 4
	sprite.vframes = 3
	sprite.pixel_size = .016
	sprite.position.y = .96
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	add_child(sprite)


func patrol(delta: float) -> void:
	var walking := false
	if pause > 0.0:
		pause = maxf(0.0,pause-delta)
	else:
		var goal := path[step]
		var movement := goal-global_position
		if movement.length_squared() < .006:
			if step+direction < 0 or step+direction >= path.size():
				direction *= -1
				pause = TURN_PAUSE
			step += direction
		else:
			facing = Vector3(movement.x,0,movement.z).normalized()
			global_position = global_position.move_toward(goal,SPEED*delta)
			clock += delta
			walking = true
	var relative := player.global_position-global_position
	relative.y = 0
	var view := relative.normalized()
	var face := facing.dot(view)
	var row := 1 if face > .61 else (2 if face < -.61 else 0)
	sprite.frame = row*4 + (int(clock*7.8)%4 if walking else 1)
	sprite.flip_h = row == 0 and facing.cross(view).y < 0


func sees_player() -> bool:
	var eyes := global_position+Vector3.UP*1.62
	var target := player.global_position+Vector3.UP*(.97 if player.sneaking else 1.53)
	var offset := target-eyes
	var distance := offset.length()
	var reach := 5.1 if player.sneaking else SIGHT
	if distance > reach or absf(offset.y) > 2.65:
		return false
	var plane := Vector3(offset.x,0,offset.z)
	if distance > 1.12 and facing.dot(plane.normalized()) < .63:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eyes,target,1,[player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func make_path(marker: Node3D, player_body: CharacterBody3D) -> PackedVector3Array:
	var space := marker.get_world_3d().direct_space_state
	for width: float in [4.8,3.5,2.25]:
		for turn: int in 8:
			var angle := turn*TAU/8
			var axis := marker.global_basis.x.rotated(Vector3.UP,angle)
			var outward := marker.global_basis.z.rotated(Vector3.UP,angle)
			var center := marker.global_position+outward*2.8
			var route := PackedVector3Array()
			for i in 7:
				var at := center+axis*lerpf(-width,width,float(i)/6)
				var ground_ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.45,at-Vector3.UP*2.2,
					3,[player_body.get_rid()])
				var hit := space.intersect_ray(ground_ray)
				if hit.is_empty() or hit.normal.y < .68 or (hit.collider.collision_layer & 10) != 0:
					break
				var point: Vector3 = hit.position+Vector3.UP*.035
				if not route.is_empty():
					var ray := PhysicsRayQueryParameters3D.create(route[-1]+Vector3.UP*1.03,
						point+Vector3.UP*1.03,1,[player_body.get_rid()])
					if not space.intersect_ray(ray).is_empty():
						break
				route.append(point)
			if route.size() == 7:
				return route
	return PackedVector3Array()
