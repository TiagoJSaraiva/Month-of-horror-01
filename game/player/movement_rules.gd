class_name MovementRules
extends RefCounted
## Regras puras do movimento em primeira pessoa, no modelo do motor Source (Half-Life 2): atrito
## no chão, aceleração proporcional à velocidade desejada e quase nenhum controle no ar
## (decisão 0028). A componente vertical (gravidade) fica com quem chama.

## Velocidade, em m/s, abaixo da qual a direção é tratada como parada.
const STOPPED_SPEED: float = 0.0001


## Velocidade horizontal do próximo quadro no chão: aplica o atrito e depois acelera na direção do
## input até [param max_speed]. [param wish_direction] é a direção do input no mundo; o comprimento
## é limitado a 1.
static func ground_velocity(
	current: Vector3,
	wish_direction: Vector3,
	max_speed: float,
	acceleration: float,
	friction: float,
	stop_speed: float,
	delta: float,
) -> Vector3:
	var slowed: Vector3 = apply_friction(current, friction, stop_speed, delta)
	return accelerate(slowed, wish_direction, max_speed, acceleration, delta)


## Velocidade horizontal do próximo quadro no ar: sem atrito, e o input só leva a velocidade na
## própria direção até [param speed_cap]. Freia o embalo contrário, mas não ganha velocidade nova.
static func air_velocity(
	current: Vector3,
	wish_direction: Vector3,
	max_speed: float,
	acceleration: float,
	speed_cap: float,
	delta: float,
) -> Vector3:
	return accelerate(current, wish_direction, max_speed, acceleration, delta, speed_cap)


## Freia a velocidade horizontal pelo atrito: perde [param friction] × a velocidade por segundo,
## mas nunca menos que [param friction] × [param stop_speed], então o fim da frenagem é linear e
## o jogador para de vez em vez de deslizar para sempre.
static func apply_friction(
	current: Vector3, friction: float, stop_speed: float, delta: float
) -> Vector3:
	var flat: Vector3 = Vector3(current.x, 0.0, current.z)
	var speed: float = flat.length()
	if speed < STOPPED_SPEED:
		return Vector3.ZERO
	var drop: float = maxf(speed, stop_speed) * friction * delta
	return flat * (maxf(speed - drop, 0.0) / speed)


## Acelera a velocidade horizontal na direção do input: soma até [param acceleration] ×
## a velocidade desejada por segundo, sem passar da velocidade desejada nessa direção. A velocidade
## desejada é [param max_speed] × o comprimento do input, limitada a [param speed_cap] só no quanto
## falta somar (a regra do ar do Source).
static func accelerate(
	current: Vector3,
	wish_direction: Vector3,
	max_speed: float,
	acceleration: float,
	delta: float,
	speed_cap: float = INF,
) -> Vector3:
	var flat: Vector3 = Vector3(current.x, 0.0, current.z)
	var flat_wish: Vector3 = Vector3(wish_direction.x, 0.0, wish_direction.z).limit_length(1.0)
	if flat_wish.length() < STOPPED_SPEED:
		return flat
	var direction: Vector3 = flat_wish.normalized()
	var wish_speed: float = max_speed * flat_wish.length()
	var missing: float = minf(wish_speed, speed_cap) - flat.dot(direction)
	if missing <= 0.0:
		return flat
	return flat + direction * minf(acceleration * wish_speed * delta, missing)


## Velocidade vertical de saída do pulo para subir [param height] metros com a [param gravity].
static func jump_speed(gravity: float, height: float) -> float:
	return sqrt(2.0 * maxf(gravity, 0.0) * maxf(height, 0.0))
