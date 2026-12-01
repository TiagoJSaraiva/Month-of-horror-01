class_name CastMeter
extends RefCounted
## Medidor de força do lançamento (regras puras). O valor sobe de 0 a 1 e desce de volta, sem parar,
## até o jogador travá-lo com o segundo clique.

## Valor atual, de 0 (embaixo) a 1 (topo).
var value: float = 0.0
## Quanto o valor anda por segundo (1 = o trilho inteiro em 1 s).
var speed: float
var _locked: bool = false
var _rising: bool = true


## Cria o medidor parado embaixo, com a velocidade em trilhos por segundo.
func _init(meter_speed: float) -> void:
	speed = meter_speed


## Diz se o jogador já travou a força.
func is_locked() -> bool:
	return _locked


## Avança o valor, voltando ao sentido contrário ao chegar numa ponta. Travado, não muda.
func update(delta: float) -> void:
	if _locked:
		return
	var step: float = speed * delta if _rising else -speed * delta
	value += step
	# Sobra de um quadro grande é devolvida no sentido contrário, para o valor não grudar na ponta.
	if value > 1.0:
		value = 2.0 - value
		_rising = false
	elif value < 0.0:
		value = -value
		_rising = true
	value = clampf(value, 0.0, 1.0)


## Trava o valor atual e o devolve como a força do lançamento.
func lock() -> float:
	_locked = true
	return value
