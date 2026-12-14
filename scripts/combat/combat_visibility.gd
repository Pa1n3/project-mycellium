extends RefCounted

const SIGHT_MASK := 1
const ATTACK_MASK := 1 | 16
const LIGHT_THRESHOLD := 0.025

var _player: CharacterBody2D
var _lights: Array[Node] = []
var _images: Dictionary = {}


func configure(player: CharacterBody2D, root: Node) -> void:
	_player = player
	_lights = root.find_children("*", "PointLight2D", true, false)


func clear_attack(point: Vector2) -> bool:
	return _clear_ray(_player.global_position, point, ATTACK_MASK)


func can_see(point: Vector2, reveal_override: bool) -> bool:
	if not _clear_ray(_player.global_position, point, SIGHT_MASK):
		return false
	if reveal_override:
		return true
	return light_level(point) >= LIGHT_THRESHOLD


## Strongest light reaching `point` (texture falloff times energy), counting only lights with a clear line to it
## when they cast shadows. Includes the player's flashlight. 0 in darkness.
func light_level(point: Vector2) -> float:
	var level := 0.0
	for source in _lights:
		if not is_instance_valid(source):
			continue
		var light := source as PointLight2D
		if not light.enabled or not light.is_visible_in_tree() or light.texture == null:
			continue
		var sample := _sample_light(light, point) * light.energy
		if sample < LIGHT_THRESHOLD or sample <= level:
			continue
		if not light.shadow_enabled or _clear_ray(light.global_position, point, SIGHT_MASK):
			level = sample
	return level


func _clear_ray(from: Vector2, to: Vector2, mask: int) -> bool:
	if from.is_equal_approx(to):
		return true
	var query := PhysicsRayQueryParameters2D.create(from, to, mask)
	query.hit_from_inside = true
	return _player.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _sample_light(light: PointLight2D, point: Vector2) -> float:
	var local := light.to_local(point)
	if light == _player.flashlight:
		return _player.flashlight_alpha(local)
	var size: Vector2 = light.texture.get_size()
	if size.x <= 0.0 or size.y <= 0.0 or light.texture_scale <= 0.0:
		return 0.0
	var uv: Vector2 = (local / light.texture_scale - light.offset) / size + Vector2(0.5, 0.5)
	if uv.x < 0.0 or uv.y < 0.0 or uv.x >= 1.0 or uv.y >= 1.0:
		return 0.0
	if light.texture is GradientTexture2D:
		var texture := light.texture as GradientTexture2D
		var axis := texture.fill_to - texture.fill_from
		if axis.length_squared() < 0.0001 or texture.gradient == null:
			return 0.0
		var relative: Vector2 = uv - texture.fill_from
		var fraction: float = relative.length() / axis.length() if texture.fill == GradientTexture2D.FILL_RADIAL \
			else relative.dot(axis) / axis.length_squared()
		return texture.gradient.sample(clampf(fraction, 0.0, 1.0)).a
	if not _images.has(light.texture):
		_images[light.texture] = light.texture.get_image()
	var image: Image = _images[light.texture]
	if image == null or image.is_empty():
		return 0.0
	return image.get_pixel(int(uv.x * image.get_width()), int(uv.y * image.get_height())).a
