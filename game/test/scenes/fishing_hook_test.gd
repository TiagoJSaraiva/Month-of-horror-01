extends GdUnitTestSuite
## Comportamento principal do anzol físico: voa em arco com arrasto, pousa na água e boia; bater no
## barco não encerra o voo, só parar nele.

const HOOK_SCENE: PackedScene = preload("res://fishing/fishing_hook.tscn")
const WORLD_LAYER: int = 1
const WATER_LAYER: int = 8
## Origem do voo, alto sobre a água, como a ponta da vara.
const ORIGIN: Vector3 = Vector3(0.0, 2.5, 0.0)
const FLIGHT_VELOCITY: Vector3 = Vector3(0.0, 6.0, -10.0)
## Altura do convés de teste.
const DECK_Y: float = 1.0


func test_hook_lands_on_the_water_and_floats_there() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	var landings: Array[Vector3] = []
	hook.landed.connect(func(position: Vector3) -> void: landings.append(position))

	hook.launch(ORIGIN, FLIGHT_VELOCITY)
	await await_millis(3500)

	assert_int(landings.size()).is_equal(1)
	# Voo de uns 2 s a 10 m/s, caindo de 2,5 m: pousa bem longe da vara.
	assert_float(Vector2(landings[0].x, landings[0].z).length()).is_between(8.0, 30.0)
	assert_int(hook.state).is_equal(FishingHook.State.FLOATING)
	# A superfície do mar do teste fica em y = -0,6; o centro da boia assenta uns centímetros acima
	# dela (a boia flutua com pouco mais de um terço submerso).
	assert_float(hook.global_position.y).is_between(-0.65, -0.45)
	assert_float(hook.linear_velocity.length()).is_less(0.5)


func test_a_fast_hook_slows_down_in_the_water_instead_of_stopping_dead_or_diving() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	var speeds: Array[float] = []
	hook.landed.connect(
		func(_position: Vector3) -> void: speeds.append(hook.linear_velocity.length())
	)

	hook.launch(ORIGIN, Vector3(0.0, 3.0, -20.0))
	for _frame: int in 400:
		await get_tree().physics_frame
		if not speeds.is_empty():
			break
	await get_tree().physics_frame
	var after_one_frame: float = hook.linear_velocity.length()
	await await_millis(1500)

	assert_int(speeds.size()).is_equal(1)
	assert_float(after_one_frame).is_less(speeds[0])
	assert_float(after_one_frame).is_greater(0.0)
	assert_float(hook.linear_velocity.length()).is_less(0.5)
	# Chega a mais de 1 m de profundidade? Não: a boia volta e assenta na superfície.
	assert_float(hook.global_position.y).is_between(-0.65, -0.4)


func test_cast_can_go_beyond_thirty_two_meters_with_full_power() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	var landings: Array[Vector3] = []
	hook.landed.connect(func(position: Vector3) -> void: landings.append(position))
	var velocity: Vector3 = CastRules.launch_velocity(Vector3.FORWARD, 1.0, 6.0, 30.0, 30.0)

	hook.launch(ORIGIN, velocity)
	await await_millis(5000)

	assert_int(landings.size()).is_equal(1)
	# Sem arrasto iria a 80 m; com o do ar, uns 37 m.
	assert_float(Vector2(landings[0].x, landings[0].z).length()).is_between(33.0, 45.0)


func test_bite_sinks_the_float_deeper() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	hook.launch(ORIGIN, FLIGHT_VELOCITY)
	await await_millis(3500)
	var resting_y: float = hook.global_position.y

	hook.set_biting(true)
	await await_millis(1500)

	assert_float(hook.global_position.y).is_less(resting_y - 0.05)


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


func test_hitting_a_wall_does_not_end_the_cast_if_the_hook_still_falls_in_the_water() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	var counts: Array[int] = [0, 0]
	hook.landed.connect(func(_position: Vector3) -> void: counts[0] += 1)
	hook.landed_on_boat.connect(func() -> void: counts[1] += 1)

	hook.launch(ORIGIN, Vector3(0.0, 1.0, 12.0))
	await await_millis(3500)

	assert_int(counts[0]).is_equal(1)
	assert_int(counts[1]).is_equal(0)
	assert_int(hook.state).is_equal(FishingHook.State.FLOATING)


func test_hook_resting_on_the_boat_ends_the_cast() -> void:
	var world: Node3D = auto_free(_create_world(true))
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	var counts: Array[int] = [0, 0]
	hook.landed.connect(func(_position: Vector3) -> void: counts[0] += 1)
	hook.landed_on_boat.connect(func() -> void: counts[1] += 1)

	hook.launch(ORIGIN, Vector3(0.0, 1.0, -3.0))
	await await_millis(300)
	assert_int(counts[1]).is_equal(0)
	await await_millis(2500)

	assert_int(counts[1]).is_greater_equal(1)
	assert_int(counts[0]).is_equal(0)


func test_stow_hides_and_stops_the_hook() -> void:
	var world: Node3D = auto_free(_create_world())
	add_child(world)
	var hook: FishingHook = world.get_node("FishingHook") as FishingHook
	hook.launch(ORIGIN, FLIGHT_VELOCITY)
	await await_millis(200)

	hook.stow()

	assert_bool(hook.is_deployed()).is_false()
	assert_bool(hook.visible).is_false()


## Mar plano em y = -0,6, uma parede a 8 m (que desce até abaixo do mar) e o anzol com a âncora na
## origem. Com [param with_deck], um convés sólido a 1 m sob a origem.
func _create_world(with_deck: bool = false) -> Node3D:
	var world: Node3D = Node3D.new()
	world.add_child(_box_body(Vector3(400.0, 0.2, 400.0), Vector3(0.0, -0.7, 0.0), WATER_LAYER))
	world.add_child(_box_body(Vector3(20.0, 10.0, 0.5), Vector3(0.0, 3.0, 8.0), WORLD_LAYER))
	if with_deck:
		world.add_child(
			_box_body(Vector3(20.0, 0.5, 20.0), Vector3(0.0, DECK_Y - 0.25, 0.0), WORLD_LAYER)
		)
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
