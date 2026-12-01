class_name SkillCheck
extends RefCounted
## Um QTE de roda (regras puras): um marcador gira uma volta e o jogador clica quando ele está sobre
## a zona de acerto. Fora da zona ou sem clicar até o fim da volta, é erro.
## Posições são em voltas: 0 é o topo da roda e o marcador gira para a direita até 1.

enum State { RUNNING, HIT, MISSED }

## Onde a zona pode começar, em voltas: nunca nos primeiros 30% (tempo de reação) nem colada no
## fim da volta.
const MIN_ZONE_START: float = 0.3
const END_MARGIN: float = 0.05
## Limites do tamanho da zona, em voltas.
const MIN_ZONE_SIZE: float = 0.02
const MAX_ZONE_SIZE: float = 0.6

var state: State = State.RUNNING
## Posição do marcador, de 0 a 1.
var marker: float = 0.0
var zone_start: float
var zone_size: float
## Voltas por segundo.
var speed: float

var _travelled: float = 0.0


## Cria a roda com a zona sorteada. [param marker_speed] é em voltas por segundo e
## [param size_in_turns] o tamanho da zona de acerto, em voltas.
func _init(rng: RandomNumberGenerator, marker_speed: float, size_in_turns: float) -> void:
	speed = marker_speed
	zone_size = clampf(size_in_turns, MIN_ZONE_SIZE, MAX_ZONE_SIZE)
	zone_start = rng.randf_range(MIN_ZONE_START, 1.0 - END_MARGIN - zone_size)


## Diz se o marcador está sobre a zona de acerto, com as bordas incluídas.
func is_marker_in_zone() -> bool:
	return marker >= zone_start and marker <= zone_start + zone_size


## Gira o marcador. Ao completar a volta sem clique, é erro.
func update(delta: float) -> void:
	if state != State.RUNNING:
		return
	_travelled += speed * delta
	marker = minf(_travelled, 1.0)
	if _travelled >= 1.0:
		state = State.MISSED


## Clique do jogador: acerta se o marcador está na zona, senão erra. Depois do fim, não faz nada.
func press() -> void:
	if state != State.RUNNING:
		return
	state = State.HIT if is_marker_in_zone() else State.MISSED
