class_name SwayRules
extends RefCounted
## Regra pura do balanço do barco ao longo do tempo.


## Ângulos do balanço em radianos: x = arfagem (proa sobe e desce), z = rolagem (bordo a bordo).
## Cada eixo é uma senoide com período próprio, para o movimento não parecer mecânico.
## Período zero ou negativo deixa o eixo parado.
static func angles(
	time: float,
	pitch_amplitude: float,
	pitch_period: float,
	roll_amplitude: float,
	roll_period: float,
	intensity: float,
) -> Vector3:
	var pitch: float = _wave(time, pitch_amplitude * intensity, pitch_period)
	var roll: float = _wave(time, roll_amplitude * intensity, roll_period)
	return Vector3(pitch, 0.0, roll)


## Devolve a senoide do balanço no instante dado; período zero ou negativo devolve zero.
static func _wave(time: float, amplitude: float, period: float) -> float:
	if period <= 0.0:
		return 0.0
	return amplitude * sin(TAU * time / period)


## Rotação, no referencial do barco, que a cabeça faz para ficar na vertical diante do balanço.
## O mundo de fora gira -sway; a câmera gira a fração compensation (0 a 1) desse mesmo ângulo,
## então o mundo aparece girado (1 - compensation) vezes o balanço, e o interior do barco, preso
## a ele, o contrário.
static func view_tilt(sway: Vector3, compensation: float) -> Basis:
	return Basis.from_euler(-sway * clampf(compensation, 0.0, 1.0))


## Passa uma rotação dada no referencial do barco para o referencial de um nó, cuja base global é
## node_basis. Vale para qualquer direção do olhar: um balanço de rolagem vira arfagem para quem
## olha para o lado.
static func to_local(tilt: Basis, node_basis: Basis) -> Basis:
	var inverse: Basis = node_basis.orthonormalized().inverse()
	return inverse * tilt * node_basis.orthonormalized()
