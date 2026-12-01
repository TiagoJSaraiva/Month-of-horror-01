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


## Distância percorrida, de 0 a 1, em relação ao alcance máximo.
static func distance_ratio(distance: float, max_distance: float) -> float:
	if max_distance <= 0.0:
		return 0.0
	return clampf(distance / max_distance, 0.0, 1.0)


## Multiplicador da espera pela mordida: 1 com o anzol aos pés e [param farthest_multiplier] no
## alcance máximo. Quanto mais longe, mais rápido o peixe morde.
static func bite_delay_multiplier(ratio: float, farthest_multiplier: float) -> float:
	return lerpf(1.0, farthest_multiplier, clampf(ratio, 0.0, 1.0))
