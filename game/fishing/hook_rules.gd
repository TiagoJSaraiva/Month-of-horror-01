class_name HookRules
extends RefCounted
## Regras puras da física do anzol: flutuação na água e limite da linha. Quem aplica o resultado
## ao corpo é o FishingHook.

## Profundidade máxima considerada no empuxo, em metros, para um anzol que afunda não ser jogado
## para cima com força absurda.
const MAX_DEPTH: float = 1.0


## Aceleração extra de um anzol na água, somada à gravidade do motor. [param depth] é quanto ele
## está abaixo da superfície (0 ou menos: fora d'água, sem efeito). Vira uma mola que o leva a
## [param float_depth], com o arrasto [param drag] na horizontal e [param vertical_drag] na
## vertical (maior, para a boia assentar sem quicar para fora d'água).
static func water_acceleration(
	depth: float,
	velocity: Vector3,
	gravity: float,
	stiffness: float,
	float_depth: float,
	drag: float,
	vertical_drag: float,
) -> Vector3:
	if depth <= 0.0:
		return Vector3.ZERO
	var spring: float = stiffness * (minf(depth, MAX_DEPTH) - float_depth)
	# A gravidade somada aqui cancela a do motor: sobra só a mola e o arrasto.
	return Vector3(
		-drag * velocity.x, gravity + spring - vertical_drag * velocity.y, -drag * velocity.z
	)


## Velocidade do anzol com a linha no limite: tira a parte que o afasta da vara. Dentro do limite,
## não muda nada.
static func limit_velocity(
	position: Vector3, velocity: Vector3, anchor: Vector3, max_length: float
) -> Vector3:
	var offset: Vector3 = position - anchor
	var distance: float = offset.length()
	if distance < max_length or distance <= 0.0001:
		return velocity
	var outward: Vector3 = offset / distance
	var radial: float = velocity.dot(outward)
	if radial <= 0.0:
		return velocity
	return velocity - outward * radial


## Aceleração que a linha esticada além de [param max_length] puxa o anzol em direção à vara,
## como uma mola. Com folga, é zero.
static func pull_acceleration(
	position: Vector3, anchor: Vector3, max_length: float, stiffness: float
) -> Vector3:
	var offset: Vector3 = anchor - position
	var distance: float = offset.length()
	var excess: float = distance - max_length
	if excess <= 0.0 or distance <= 0.0001:
		return Vector3.ZERO
	return offset / distance * stiffness * excess
