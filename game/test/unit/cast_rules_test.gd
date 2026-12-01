extends GdUnitTestSuite
## Regras do lançamento: velocidade pela força e espera pela mordida pela distância.

const MIN_SPEED: float = 6.0
const MAX_SPEED: float = 20.0
const ANGLE_DEGREES: float = 30.0
const TOLERANCE: float = 0.001


func test_launch_speed_goes_from_min_to_max() -> void:
	assert_float(CastRules.launch_speed(0.0, MIN_SPEED, MAX_SPEED)).is_equal(MIN_SPEED)
	assert_float(CastRules.launch_speed(1.0, MIN_SPEED, MAX_SPEED)).is_equal(MAX_SPEED)
	assert_float(CastRules.launch_speed(0.5, MIN_SPEED, MAX_SPEED)).is_between(
		13.0 - TOLERANCE, 13.0 + TOLERANCE
	)


func test_launch_speed_clamps_the_power() -> void:
	assert_float(CastRules.launch_speed(-1.0, MIN_SPEED, MAX_SPEED)).is_equal(MIN_SPEED)
	assert_float(CastRules.launch_speed(3.0, MIN_SPEED, MAX_SPEED)).is_equal(MAX_SPEED)


func test_velocity_points_forward_and_up_at_the_given_angle() -> void:
	var velocity: Vector3 = CastRules.launch_velocity(
		Vector3.FORWARD, 1.0, MIN_SPEED, MAX_SPEED, ANGLE_DEGREES
	)

	assert_float(velocity.length()).is_between(MAX_SPEED - TOLERANCE, MAX_SPEED + TOLERANCE)
	assert_float(velocity.y).is_between(
		MAX_SPEED * sin(deg_to_rad(ANGLE_DEGREES)) - TOLERANCE,
		MAX_SPEED * sin(deg_to_rad(ANGLE_DEGREES)) + TOLERANCE
	)
	assert_float(velocity.z).is_less(0.0)
	assert_float(absf(velocity.x)).is_less(TOLERANCE)


func test_velocity_ignores_the_vertical_part_of_the_look() -> void:
	var level: Vector3 = CastRules.launch_velocity(
		Vector3(1.0, 0.0, -1.0), 0.7, MIN_SPEED, MAX_SPEED, ANGLE_DEGREES
	)
	var looking_down: Vector3 = CastRules.launch_velocity(
		Vector3(1.0, -2.0, -1.0), 0.7, MIN_SPEED, MAX_SPEED, ANGLE_DEGREES
	)

	assert_vector(looking_down).is_equal_approx(level, Vector3.ONE * TOLERANCE)


func test_velocity_looking_straight_down_still_has_a_direction() -> void:
	var velocity: Vector3 = CastRules.launch_velocity(
		Vector3.DOWN, 1.0, MIN_SPEED, MAX_SPEED, ANGLE_DEGREES
	)

	assert_float(velocity.length()).is_between(MAX_SPEED - TOLERANCE, MAX_SPEED + TOLERANCE)


func test_distance_ratio_is_clamped() -> void:
	assert_float(CastRules.distance_ratio(15.0, 30.0)).is_equal(0.5)
	assert_float(CastRules.distance_ratio(50.0, 30.0)).is_equal(1.0)
	assert_float(CastRules.distance_ratio(-4.0, 30.0)).is_equal(0.0)
	assert_float(CastRules.distance_ratio(5.0, 0.0)).is_equal(0.0)


func test_farther_casts_bite_sooner() -> void:
	var near: float = CastRules.bite_delay_multiplier(0.0, 0.3)
	var middle: float = CastRules.bite_delay_multiplier(0.5, 0.3)
	var far: float = CastRules.bite_delay_multiplier(1.0, 0.3)

	assert_float(near).is_equal(1.0)
	assert_float(far).is_between(0.3 - TOLERANCE, 0.3 + TOLERANCE)
	assert_float(middle).is_between(far + TOLERANCE, near - TOLERANCE)
