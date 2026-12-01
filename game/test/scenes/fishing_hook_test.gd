extends GdUnitTestSuite
## Comportamento principal do anzol físico: voa em arco, pousa na água e boia; bater no barco
## encerra o voo.

const HOOK_SCENE: PackedScene = preload("res://fishing/fishing_hook.tscn")
const WORLD_LAYER: int = 1
const WATER_LAYER: int = 8
## Origem do voo, alto sobre a água, como a ponta da vara.
const ORIGIN: Vector3 = Vector3(0.0, 2.5, 0.0)
const FLIGHT_VELOCITY: Vector3 = Vector3(0.0, 6.0, -10.0)


func test_hook_lands_on_the_water_and_floats_there() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	var landings: Array[float] = []
	hook.landed.connect(func(distance: float) -> void: landings.append(distance))

	hook.launch(ORIGIN, FLIGHT_VELOCITY)
	await await_millis(3500)

	assert_int(landings.size()).is_equal(1)
	# Voo de uns 2 s a 10 m/s, caindo de 2,5 m: pousa bem longe da vara.
	assert_float(landings[0]).is_between(8.0, 30.0)
	assert_int(hook.state).is_equal(FishingHook.State.FLOATING)
	# A superfície do mar do teste fica em y = -0,6; a boia assenta uns centímetros abaixo.
	assert_float(hook.global_position.y).is_between(-0.75, -0.55)
	assert_float(hook.linear_velocity.length()).is_less(0.5)


func test_bite_sinks_the_float_deeper() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	hook.launch(ORIGIN, FLIGHT_VELOCITY)
	await await_millis(3500)
	var resting_y: float = hook.global_position.y

	hook.set_biting(true)
	await await_millis(1500)

	assert_float(hook.global_position.y).is_less(resting_y - 0.06)


func test_taut_line_holds_the_hook_back() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	hook.launch(ORIGIN, FLIGHT_VELOCITY)
	await await_millis(3500)

	hook.reel_to(4.0)
	await await_millis(4000)

	var offset: Vector3 = hook.global_position - ORIGIN
	# A boia chega perto do comprimento pedido, e não o ultrapassa por muito.
	assert_float(offset.length()).is_between(2.5, 6.0)


func test_hitting_a_wall_ends_the_flight() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	var hits: Array[int] = [0]
	hook.hit_obstacle.connect(func() -> void: hits[0] += 1)

	hook.launch(ORIGIN, Vector3(0.0, 1.0, 12.0))
	await await_millis(1500)

	assert_int(hits[0]).is_greater_equal(1)


func test_stow_hides_and_stops_the_hook() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	hook.launch(ORIGIN, FLIGHT_VELOCITY)
	await await_millis(200)

	hook.stow()

	assert_bool(hook.is_deployed()).is_false()
	assert_bool(hook.visible).is_false()


## Mar plano em y = -0,6, uma parede atrás da origem e o anzol com a âncora na origem.
func _create_world() -> Node3D:
	var world: Node3D = Node3D.new()
	world.add_child(_box_body(Vector3(400.0, 0.2, 400.0), Vector3(0.0, -0.7, 0.0), WATER_LAYER))
	world.add_child(_box_body(Vector3(20.0, 10.0, 0.5), Vector3(0.0, 3.0, 8.0), WORLD_LAYER))
	var anchor: Marker3D = Marker3D.new()
	anchor.position = ORIGIN
	world.add_child(anchor)
	var hook: FishingHook = HOOK_SCENE.instantiate() as FishingHook
	hook.name = "FishingHook"
	hook.line_anchor = anchor
	world.add_child(hook)
	return world


func _box_body(size: Vector3, at: Vector3, layer: int) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body
