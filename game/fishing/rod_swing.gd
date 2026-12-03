class_name RodSwing
extends Node
## Gesto da vara no lançamento, só visual: ergue a vara para trás, por cima do ombro, enquanto o
## jogador escolhe a força, e a golpeia para frente ao lançar. Avisa quando a vara para à frente,
## que é o instante em que o anzol sai da ponta.

## A vara parou à frente no fim do golpe: é a hora de soltar o anzol.
signal released

## Pivô da vara, na empunhadura; o gesto o gira em torno do próprio eixo X.
@export var grip: Node3D
## Quanto a vara gira para trás ao ser erguida, em graus, a partir do repouso (que já tem a ponta
## 30° acima da horizontal): 80° deixam a ponta um pouco atrás da vertical.
@export var raise_degrees: float = 80.0
## Duração da subida, em segundos.
@export var raise_seconds: float = 0.25
## Duração do golpe para frente, em segundos: o anzol sai esse tempo depois do clique.
@export var swing_seconds: float = 0.18

var _rest_angle: float = 0.0
var _tween: Tween


## Guarda o ângulo de repouso da vara. Sem grip, registra um aviso e o gesto não funciona.
func _ready() -> void:
	if grip == null:
		push_warning("RodSwing sem grip: a vara não se mexe no lançamento.")
		return
	_rest_angle = grip.rotation.x


## Ergue a vara para trás, desacelerando ao chegar em cima.
func raise() -> void:
	if grip == null:
		return
	var raised: float = _rest_angle + deg_to_rad(raise_degrees)
	var step: PropertyTweener = _start_tween().tween_property(
		grip, "rotation:x", raised, raise_seconds
	)
	step.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Golpeia a vara para frente, acelerando até o repouso, e emite released quando ela para. Sem
## grip, emite released na hora, para o lançamento não travar.
func swing() -> void:
	if grip == null:
		released.emit()
		return
	var tween: Tween = _start_tween()
	var step: PropertyTweener = tween.tween_property(grip, "rotation:x", _rest_angle, swing_seconds)
	step.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(released.emit)


## Põe a vara em repouso na hora e interrompe o gesto em andamento, sem emitir released.
func reset() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	if grip != null:
		grip.rotation.x = _rest_angle


## Interrompe o gesto em andamento e devolve um tween novo para o próximo.
func _start_tween() -> Tween:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	return _tween
