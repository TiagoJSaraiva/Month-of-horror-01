class_name FishingAttempt
extends RefCounted
## Uma tentativa de pesca, do medidor de força ao fim (regras puras): o jogador trava a força do
## lançamento, o anzol voa, a espera pela mordida depende da distância alcançada, há uma janela
## curta para fisgar e, fisgado o peixe, roda a puxada com QTEs.

signal state_changed(state: State)

enum State { CHARGING, CASTING, WAITING, BITING, REELING, CAUGHT, ESCAPED, CANCELLED }

## Tempo para fisgar depois da mordida, em segundos.
const HOOK_WINDOW_SECONDS: float = 1.2

var state: State = State.CHARGING
var fish: FishData
## Medidor de força; só existe para o HUD e para a vara enquanto a tentativa está em CHARGING.
var cast_meter: CastMeter
## Força travada no segundo clique, de 0 a 1.
var cast_power: float = 0.0
## A puxada com QTEs; existe só a partir da fisgada.
var fight: FishingFight

var _fishing_power: float
var _rng: RandomNumberGenerator
var _bite_half_distance: float
var _min_bite_multiplier: float
var _time_left: float = 0.0


## Cria a tentativa com o medidor em movimento. A espera pela mordida cai pela metade a
## [param bite_half_distance] metros e nunca passa do piso [param min_bite_multiplier].
func _init(
	target_fish: FishData,
	fishing_power: float,
	rng: RandomNumberGenerator,
	meter_speed: float,
	bite_half_distance: float,
	min_bite_multiplier: float,
) -> void:
	fish = target_fish
	_fishing_power = fishing_power
	_rng = rng
	_bite_half_distance = bite_half_distance
	_min_bite_multiplier = min_bite_multiplier
	cast_meter = CastMeter.new(meter_speed)


## A tentativa acabou: o peixe foi pescado, escapou ou o jogador desistiu.
func is_finished() -> bool:
	return state in [State.CAUGHT, State.ESCAPED, State.CANCELLED]


## Avança a tentativa: o medidor de força, a espera pela mordida, a janela de fisgada ou a
## puxada.
func update(delta: float) -> void:
	match state:
		State.CHARGING:
			cast_meter.update(delta)
		State.WAITING:
			_time_left -= delta
			if _time_left <= 0.0:
				_time_left = HOOK_WINDOW_SECONDS
				_set_state(State.BITING)
		State.BITING:
			_time_left -= delta
			if _time_left <= 0.0:
				_set_state(State.ESCAPED)
		State.REELING:
			fight.update(delta)
			_end_if_fight_finished()


## Clique principal: trava a força do lançamento; fisga durante a mordida; na espera, recolhe a
## linha; na puxada, responde ao QTE em andamento. Com o anzol no ar, não faz nada.
func press() -> void:
	match state:
		State.CHARGING:
			cast_power = cast_meter.lock()
			_set_state(State.CASTING)
		State.BITING:
			fight = FishingFight.new(fish, _fishing_power, _rng)
			_set_state(State.REELING)
		State.WAITING:
			_set_state(State.CANCELLED)
		State.REELING:
			fight.press()
			_end_if_fight_finished()


## O anzol pousou na água a [param distance] metros do jogador; quanto mais longe, menos o peixe
## demora a morder. A força do medidor não conta aqui, só onde o anzol caiu. Só vale com o anzol
## no ar.
func land(distance: float) -> void:
	if state != State.CASTING:
		return
	var base_delay: float = _rng.randf_range(fish.bite_delay_min, fish.bite_delay_max)
	_time_left = (
		base_delay
		* CastRules.bite_delay_multiplier(distance, _bite_half_distance, _min_bite_multiplier)
	)
	_set_state(State.WAITING)


## Desistir: recolhe a linha. Durante a puxada, o peixe escapa.
func cancel() -> void:
	if state == State.REELING:
		_set_state(State.ESCAPED)
	elif state in [State.CHARGING, State.CASTING, State.WAITING, State.BITING]:
		_set_state(State.CANCELLED)


## Termina a tentativa se a puxada acabou: pescado ou escapou.
func _end_if_fight_finished() -> void:
	if fight.state == FishingFight.State.CAUGHT:
		_set_state(State.CAUGHT)
	elif fight.state == FishingFight.State.ESCAPED:
		_set_state(State.ESCAPED)


## Troca o estado e avisa pelo sinal state_changed.
func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(state)
