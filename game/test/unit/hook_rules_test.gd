extends GdUnitTestSuite
## Física pura do anzol: flutuação e limite da linha.

const GRAVITY: float = 9.8
const STIFFNESS: float = 60.0
const FLOAT_DEPTH: float = 0.03
const DRAG: float = 3.5
const VERTICAL_DRAG: float = 9.0
const DELTA: float = 1.0 / 120.0
const TOLERANCE: float = 0.001


func test_no_water_force_above_the_surface() -> void:
	var accel: Vector3 = HookRules.water_acceleration(
		-0.2, Vector3(1.0, -3.0, 0.0), GRAVITY, STIFFNESS, FLOAT_DEPTH, DRAG, VERTICAL_DRAG
	)

	assert_vector(accel).is_equal(Vector3.ZERO)


func test_floating_depth_cancels_gravity() -> void:
	var accel: Vector3 = HookRules.water_acceleration(
		FLOAT_DEPTH, Vector3.ZERO, GRAVITY, STIFFNESS, FLOAT_DEPTH, DRAG, VERTICAL_DRAG
	)

	# A gravidade do motor puxa -9,8; a aceleração extra precisa dar +9,8 para sobrar zero.
	assert_float(accel.y).is_between(GRAVITY - TOLERANCE, GRAVITY + TOLERANCE)


func test_deeper_than_float_depth_pushes_up_and_shallower_lets_it_sink() -> void:
	var deep: Vector3 = HookRules.water_acceleration(
		0.3, Vector3.ZERO, GRAVITY, STIFFNESS, FLOAT_DEPTH, DRAG, VERTICAL_DRAG
	)
	var shallow: Vector3 = HookRules.water_acceleration(
		0.0001, Vector3.ZERO, GRAVITY, STIFFNESS, FLOAT_DEPTH, DRAG, VERTICAL_DRAG
	)

	assert_float(deep.y).is_greater(GRAVITY)
	assert_float(shallow.y).is_less(GRAVITY)


func test_drag_opposes_the_velocity() -> void:
	var accel: Vector3 = HookRules.water_acceleration(
		FLOAT_DEPTH, Vector3(4.0, 0.0, -2.0), GRAVITY, STIFFNESS, FLOAT_DEPTH, DRAG, VERTICAL_DRAG
	)

	assert_float(accel.x).is_less(0.0)
	assert_float(accel.z).is_greater(0.0)


func test_a_hook_dropped_in_the_water_settles_at_the_float_depth() -> void:
	# Integra só a altura: gravidade do motor mais a aceleração da água, de 0,5 m de altura.
	var height: float = 0.5
	var velocity: float = 0.0
	for _step: int in 1200:
		velocity -= GRAVITY * DELTA
		var depth: float = -height
		velocity += (
			(
				HookRules
				. water_acceleration(
					depth,
					Vector3(0.0, velocity, 0.0),
					GRAVITY,
					STIFFNESS,
					FLOAT_DEPTH,
					DRAG,
					VERTICAL_DRAG
				)
				. y
			)
			* DELTA
		)
		height += velocity * DELTA

	# O arrasto lido no meio do passo desloca o repouso por um ou dois centímetros.
	assert_float(-height).is_between(FLOAT_DEPTH - 0.02, FLOAT_DEPTH + 0.02)
	assert_float(absf(velocity)).is_less(0.05)


func test_velocity_unchanged_inside_the_line_length() -> void:
	var velocity: Vector3 = HookRules.limit_velocity(
		Vector3(0.0, 0.0, -5.0), Vector3(0.0, 0.0, -3.0), Vector3.ZERO, 8.0
	)

	assert_vector(velocity).is_equal(Vector3(0.0, 0.0, -3.0))


func test_taut_line_removes_only_the_outward_velocity() -> void:
	var velocity: Vector3 = HookRules.limit_velocity(
		Vector3(0.0, 0.0, -8.0), Vector3(2.0, 0.0, -3.0), Vector3.ZERO, 8.0
	)

	assert_vector(velocity).is_equal_approx(Vector3(2.0, 0.0, 0.0), Vector3.ONE * TOLERANCE)


func test_taut_line_keeps_velocity_toward_the_rod() -> void:
	var velocity: Vector3 = HookRules.limit_velocity(
		Vector3(0.0, 0.0, -8.0), Vector3(0.0, 0.0, 3.0), Vector3.ZERO, 8.0
	)

	assert_vector(velocity).is_equal(Vector3(0.0, 0.0, 3.0))


func test_pull_is_zero_with_slack_and_points_to_the_rod_when_stretched() -> void:
	var slack: Vector3 = HookRules.pull_acceleration(
		Vector3(0.0, 0.0, -5.0), Vector3.ZERO, 8.0, 40.0
	)
	var stretched: Vector3 = HookRules.pull_acceleration(
		Vector3(0.0, 0.0, -9.0), Vector3.ZERO, 8.0, 40.0
	)

	assert_vector(slack).is_equal(Vector3.ZERO)
	assert_float(stretched.z).is_between(40.0 - TOLERANCE, 40.0 + TOLERANCE)
	assert_float(stretched.x).is_equal(0.0)
