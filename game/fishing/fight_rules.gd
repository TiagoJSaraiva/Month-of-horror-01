class_name FightRules
extends RefCounted
## Regras puras da dificuldade da puxada: do nível do peixe e do poder de pesca à quantidade de
## QTEs, à velocidade do marcador, ao tamanho da zona e à espera entre um QTE e outro.

## QTEs de um peixe de nível 1; cada nível a mais acrescenta um.
const BASE_QTE_COUNT: int = 2
## Zona de acerto, em voltas, no nível 1 (antes do poder de pesca) e quanto ela encolhe por nível.
const BASE_ZONE_SIZE: float = 0.2
const ZONE_SHRINK_PER_LEVEL: float = 0.025
const MIN_BASE_ZONE_SIZE: float = 0.08
## Velocidade do marcador, em voltas por segundo, no nível 1 e quanto ela cresce por nível.
const BASE_MARKER_SPEED: float = 0.7
const MARKER_SPEED_PER_LEVEL: float = 0.12
## Espera entre QTEs, em segundos: o mínimo é fixo, o máximo cai por nível até um piso.
const MIN_WAIT_SECONDS: float = 1.2
const BASE_MAX_WAIT_SECONDS: float = 3.5
const MAX_WAIT_DROP_PER_LEVEL: float = 0.25
const MAX_WAIT_FLOOR_SECONDS: float = 2.0


## Quantos QTEs o peixe do nível pede.
static func qte_count(level: int) -> int:
	return BASE_QTE_COUNT + maxi(level, 1)


## Tamanho da zona de acerto, em voltas: encolhe com o nível e cresce com o poder de pesca.
static func zone_size(level: int, fishing_power: float) -> float:
	var base: float = clampf(
		BASE_ZONE_SIZE - ZONE_SHRINK_PER_LEVEL * (maxi(level, 1) - 1),
		MIN_BASE_ZONE_SIZE,
		BASE_ZONE_SIZE
	)
	return clampf(
		base * maxf(fishing_power, 0.0), SkillCheck.MIN_ZONE_SIZE, SkillCheck.MAX_ZONE_SIZE
	)


## Velocidade do marcador, em voltas por segundo.
static func marker_speed(level: int) -> float:
	return BASE_MARKER_SPEED + MARKER_SPEED_PER_LEVEL * (maxi(level, 1) - 1)


## Intervalo, em segundos, em que sorteia a espera até o próximo QTE: x é o mínimo e y o máximo.
static func wait_range(level: int) -> Vector2:
	var max_wait: float = maxf(
		BASE_MAX_WAIT_SECONDS - MAX_WAIT_DROP_PER_LEVEL * (maxi(level, 1) - 1),
		MAX_WAIT_FLOOR_SECONDS
	)
	return Vector2(MIN_WAIT_SECONDS, max_wait)
