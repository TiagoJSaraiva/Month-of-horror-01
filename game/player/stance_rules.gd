class_name StanceRules
extends RefCounted
## Regras puras da postura do jogador: andar, correr ou agachado.

enum Stance { STANDING, SPRINTING, CROUCHING }


## Decide a postura do quadro. No ar, a postura não muda; no chão, agachar vence a corrida,
## agachado só levanta com espaço livre acima, e correr exige estar em pé e andando para frente.
static func resolve(
	current: Stance,
	wants_sprint: bool,
	wants_crouch: bool,
	moving_forward: bool,
	can_stand: bool,
	on_floor: bool = true,
) -> Stance:
	# Agachar no ar encolhe a cápsula de cima para baixo e a câmera despenca, como se o jogador
	# caísse. Quem segura o agachar no ar agacha ao pousar.
	if not on_floor:
		return current
	if wants_crouch:
		return Stance.CROUCHING
	if current == Stance.CROUCHING and not can_stand:
		return Stance.CROUCHING
	if wants_sprint and moving_forward:
		return Stance.SPRINTING
	return Stance.STANDING


## Multiplicador da velocidade de caminhada na postura.
static func speed_multiplier(
	stance: Stance, sprint_multiplier: float, crouch_multiplier: float
) -> float:
	match stance:
		Stance.SPRINTING:
			return sprint_multiplier
		Stance.CROUCHING:
			return crouch_multiplier
	return 1.0


## Altura da cápsula que a postura pede.
static func target_height(stance: Stance, stand_height: float, crouch_height: float) -> float:
	return crouch_height if stance == Stance.CROUCHING else stand_height


## Aproxima a altura atual da altura pedida, sem passar dela.
static func next_height(current: float, target: float, speed: float, delta: float) -> float:
	return move_toward(current, target, speed * delta)
