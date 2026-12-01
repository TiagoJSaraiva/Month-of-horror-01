class_name MouseLook
extends Node3D
## Olhar em primeira pessoa: gira este nó na horizontal e a câmera filha na vertical.
## Só reage com o mouse capturado, para o cursor livre não mexer a câmera.

## Graus girados por pixel de movimento do mouse na tela.
@export var sensitivity_degrees: float = 0.15
@export var max_pitch_degrees: float = 85.0

## Verdadeiro enquanto a câmera gira sozinha até um ponto; o mouse é ignorado até acabar.
var _turning: bool = false

## Inclinação da câmera pedida pela compensação do balanço, no referencial deste nó. A câmera
## guarda essa inclinação multiplicada pelo olhar.
var _view_tilt: Basis = Basis.IDENTITY

@onready var _camera: Camera3D = $Camera3D


## Gira este nó (o Head) na horizontal e a câmera filha na vertical, com a inclinação limitada a
## ±max_pitch_degrees; só age com o mouse capturado e fora do giro automático de turn_towards.
func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or _turning:
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null:
		return
	# screen_relative não depende da escala do SubViewport de baixa resolução (decisão 0009).
	var turn_degrees: Vector2 = motion.screen_relative * sensitivity_degrees
	rotate_y(deg_to_rad(-turn_degrees.x))
	var max_pitch: float = deg_to_rad(max_pitch_degrees)
	# O olhar vertical é medido sem a inclinação do balanço, que é reaplicada por cima.
	var look_basis: Basis = _view_tilt.inverse() * _camera.basis
	var pitch: float = clampf(
		look_basis.get_euler().x - deg_to_rad(turn_degrees.y), -max_pitch, max_pitch
	)
	_camera.basis = _view_tilt * Basis(Vector3.RIGHT, pitch)


## Gira suavemente, em [param seconds], até olhar para [param point] (no mundo). Durante o giro o
## mouse é ignorado; depois, o olhar volta a ser livre.
func turn_towards(point: Vector3, seconds: float = 0.5) -> void:
	var parent: Node3D = get_parent() as Node3D
	var direction: Vector3 = parent.global_basis.inverse() * (point - _camera.global_position)
	if direction.is_zero_approx():
		return
	var start_yaw: float = rotation.y
	var start_pitch: float = (_view_tilt.inverse() * _camera.basis).get_euler().x
	var target_yaw: float = atan2(-direction.x, -direction.z)
	var max_pitch: float = deg_to_rad(max_pitch_degrees)
	var target_pitch: float = clampf(
		atan2(direction.y, Vector2(direction.x, direction.z).length()), -max_pitch, max_pitch
	)
	_turning = true
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(
		_apply_turn.bind(start_yaw, start_pitch, target_yaw, target_pitch), 0.0, 1.0, seconds
	)
	tween.finished.connect(func() -> void: _turning = false)


## Troca a inclinação extra da câmera (a compensação do balanço, no referencial deste nó) pela nova,
## sem desfazer o resto da orientação dela.
func set_view_tilt(tilt: Basis) -> void:
	# orthonormalized evita que o erro de arredondamento de uma troca por frame vire escala.
	_camera.basis = (tilt * _view_tilt.inverse() * _camera.basis).orthonormalized()
	_view_tilt = tilt


## Passo do giro automático: [param progress] vai de 0 a 1 entre a orientação de partida e a alvo.
func _apply_turn(
	progress: float, start_yaw: float, start_pitch: float, target_yaw: float, target_pitch: float
) -> void:
	rotation.y = lerp_angle(start_yaw, target_yaw, progress)
	_camera.basis = _view_tilt * Basis(Vector3.RIGHT, lerpf(start_pitch, target_pitch, progress))
