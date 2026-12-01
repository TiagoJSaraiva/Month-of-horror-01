class_name RopeSimulation
extends RefCounted
## Corda de Verlet (regras puras): uma fileira de pontos presa nas duas pontas. Com folga, cai em
## curva sob a gravidade; esticada, fica reta. Só mede e desenha a linha; quem limita o anzol é o
## HookRules.

## Pontos da corda, da vara (0) ao anzol (último).
var points: PackedVector3Array = PackedVector3Array()

var _previous: PackedVector3Array = PackedVector3Array()
var _segment_length: float = 0.0


## Cria a corda com [param point_count] pontos (pelo menos 2), esticada de [param start] a
## [param end], com o comprimento total [param length].
func _init(point_count: int, start: Vector3, end: Vector3, length: float) -> void:
	var count: int = maxi(point_count, 2)
	points.resize(count)
	for index: int in count:
		points[index] = start.lerp(end, float(index) / float(count - 1))
	_previous = points.duplicate()
	set_length(length)


## Troca o comprimento total da corda. Menor que o de antes, ela recolhe; maior, ela solta.
func set_length(length: float) -> void:
	_segment_length = maxf(length, 0.0) / float(points.size() - 1)


## Comprimento total da corda.
func length() -> float:
	return _segment_length * float(points.size() - 1)


## Soma dos segmentos da corda como ela está agora.
func polyline_length() -> float:
	var total: float = 0.0
	for index: int in range(1, points.size()):
		total += points[index - 1].distance_to(points[index])
	return total


## Avança a corda: prende as pontas em [param start] e [param end], deixa os pontos do meio caírem
## com [param gravity] e refaz os comprimentos dos segmentos [param iterations] vezes.
## [param damping] é a fração da velocidade perdida por segundo. Os pontos do meio não descem
## abaixo de [param floor_height]: a linha pousa na superfície do mar em vez de afundar nela.
func step(
	delta: float,
	start: Vector3,
	end: Vector3,
	gravity: Vector3,
	damping: float = 1.0,
	iterations: int = 24,
	floor_height: float = -INF,
) -> void:
	if delta <= 0.0:
		return
	var keep: float = clampf(1.0 - damping * delta, 0.0, 1.0)
	for index: int in range(1, points.size() - 1):
		var current: Vector3 = points[index]
		points[index] = current + (current - _previous[index]) * keep + gravity * delta * delta
		_previous[index] = current
	points[0] = start
	points[points.size() - 1] = end
	_previous[0] = start
	_previous[points.size() - 1] = end
	for _pass: int in iterations:
		_relax_segments()
		_lift_above(floor_height)


## Aproxima cada par de pontos do comprimento de repouso; as pontas presas não se movem.
func _relax_segments() -> void:
	var last: int = points.size() - 1
	for index: int in last:
		var offset: Vector3 = points[index + 1] - points[index]
		var distance: float = offset.length()
		if distance <= 0.0001:
			continue
		var correction: Vector3 = offset * ((distance - _segment_length) / distance)
		var first_free: bool = index > 0
		var second_free: bool = index + 1 < last
		if first_free and second_free:
			points[index] += correction * 0.5
			points[index + 1] -= correction * 0.5
		elif first_free:
			points[index] += correction
		elif second_free:
			points[index + 1] -= correction


## Sobe até [param floor_height] os pontos do meio que ficaram abaixo dele.
func _lift_above(floor_height: float) -> void:
	for index: int in range(1, points.size() - 1):
		if points[index].y < floor_height:
			points[index].y = floor_height
