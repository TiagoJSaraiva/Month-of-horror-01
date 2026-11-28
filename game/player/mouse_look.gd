class_name MouseLook
extends Node3D
## Olhar em primeira pessoa: gira este nó na horizontal e a câmera filha na vertical.
## Só reage com o mouse capturado, para o cursor livre não mexer a câmera.

## Graus girados por pixel de movimento do mouse na tela.
@export var sensitivity_degrees: float = 0.15
@export var max_pitch_degrees: float = 85.0

## Inclinação da câmera pedida pela compensação do balanço, no referencial deste nó. A câmera
## guarda essa inclinação multiplicada pelo olhar.
var _view_tilt: Basis = Basis.IDENTITY

@onready var _camera: Camera3D = $Camera3D


## Gira este nó (o Head) na horizontal e a câmera filha na vertical, com a inclinação limitada a
## ±max_pitch_degrees; só age com o mouse capturado.
func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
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


## Troca a inclinação extra da câmera (a compensação do balanço, no referencial deste nó) pela nova,
## sem desfazer o resto da orientação dela.
func set_view_tilt(tilt: Basis) -> void:
	# orthonormalized evita que o erro de arredondamento de uma troca por frame vire escala.
	_camera.basis = (tilt * _view_tilt.inverse() * _camera.basis).orthonormalized()
	_view_tilt = tilt
