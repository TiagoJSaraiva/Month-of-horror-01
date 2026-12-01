class_name CastRules
extends RefCounted
## Regras puras do lançamento: da força do jogador à velocidade do anzol e, depois, da distância
## alcançada à espera pela mordida.


## Velocidade inicial do anzol: vai de [param min_speed] (força 0) a [param max_speed] (força 1).
static func launch_speed(power: float, min_speed: float, max_speed: float) -> float:
	return lerpf(min_speed, max_speed, clampf(power, 0.0, 1.0))


## Velocidade inicial do anzol. A direção é a horizontal de [param facing] erguida em
## [param angle_degrees]; o olhar para cima ou para baixo não muda o arco, só a força.
static func launch_velocity(
	facing: Vector3, power: float, min_speed: float, max_speed: float, angle_degrees: float
) -> Vector3:
	var flat: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if flat.is_zero_approx():
		flat = Vector3.FORWARD
	flat = flat.normalized()
	var axis: Vector3 = flat.cross(Vector3.UP).normalized()
	var direction: Vector3 = flat.rotated(axis, deg_to_rad(angle_degrees))
	return direction * launch_speed(power, min_speed, max_speed)


## Multiplicador da espera pela mordida, 1 / (1 + d / d½): 1 com o anzol aos pés e metade na
## distância [param half_distance]. Não há alcance máximo; quanto mais longe a água onde o anzol
## cai, mais rápido o peixe morde, até o piso [param minimum] (a mordida nunca é instantânea).
static func bite_delay_multiplier(distance: float, half_distance: float, minimum: float) -> float:
	if half_distance <= 0.0:
		return clampf(minimum, 0.0, 1.0)
	return maxf(1.0 / (1.0 + maxf(distance, 0.0) / half_distance), minimum)
