class_name FishingHook
extends RigidBody3D
## Anzol com boia, um corpo físico: voa com gravidade e momentum, boia na água acompanhando as
## ondas e fica preso à vara pela linha. As contas ficam em HookRules; aqui só se lê o mundo e se
## aplica o resultado. É filho da vara com top_level, para a câmera não o carregar.

## Pousou na água; [param distance] é a distância horizontal até a vara.
signal landed(distance: float)
## Bateu em algo sólido do barco durante o voo.
signal hit_obstacle
## Voou tempo demais sem chegar à água.
signal lost

enum State { STOWED, FLYING, FLOATING }

## Tempo máximo de voo, em segundos, antes de dar o lançamento por perdido.
const MAX_FLIGHT_SECONDS: float = 6.0
## Comprimento de linha tratado como sem limite durante o voo.
const UNLIMITED_LINE: float = 1.0e6
## Menor comprimento de linha, em metros.
const MIN_LINE_LENGTH: float = 0.5

## Ponta da vara, onde a linha está presa.
@export var line_anchor: Node3D
@export_group("Água")
## Rigidez da mola de flutuação, em 1/s².
@export var water_stiffness: float = 60.0
## Quanto o anzol fica abaixo da superfície em repouso, em metros.
@export var float_depth: float = 0.03
## Arrasto horizontal na água, em 1/s.
@export var water_drag: float = 3.5
## Arrasto vertical na água, em 1/s: alto para a boia assentar sem quicar para fora d'água.
@export var water_vertical_drag: float = 9.0
## Quanto a boia afunda a mais durante a mordida, em metros.
@export var bite_depth: float = 0.12
## Até quantos metros acima e abaixo do anzol procurar a superfície.
@export var probe_range: float = 3.0
@export_group("Linha")
## Rigidez da mola da linha esticada, em 1/s².
@export var line_stiffness: float = 40.0
## Folga da linha ao pousar: comprimento = distância × este valor.
@export var line_slack: float = 1.1
## Velocidade em que o comprimento da linha muda ao recolher, em metros por segundo.
@export var reel_speed: float = 3.0

var state: State = State.STOWED
## Comprimento máximo da linha agora; o anzol não passa dele.
var line_length: float = UNLIMITED_LINE
## Altura da superfície da água sob o anzol na última consulta; -INF se ainda não achou.
var surface_y: float = -INF

var _biting: bool = false
var _flight_time: float = 0.0
var _target_line_length: float = UNLIMITED_LINE
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _shape: CollisionShape3D = $CollisionShape3D


## Escuta as colisões do voo e começa guardado.
func _ready() -> void:
	body_entered.connect(_on_body_entered)
	stow()


## Procura a água, pousa o anzol que a alcançou e aplica flutuação e limite da linha.
func _physics_process(delta: float) -> void:
	if state == State.STOWED:
		return
	if state == State.FLYING:
		_flight_time += delta
		if _flight_time > MAX_FLIGHT_SECONDS:
			lost.emit()
			return
	var depth: float = _depth_in_water()
	if state == State.FLYING and depth > 0.0:
		_land()
	var accel: Vector3 = Vector3.ZERO
	if depth > 0.0:
		var target_depth: float = float_depth + (bite_depth if _biting else 0.0)
		accel += HookRules.water_acceleration(
			depth,
			linear_velocity,
			_gravity * gravity_scale,
			water_stiffness,
			target_depth,
			water_drag,
			water_vertical_drag
		)
	if state == State.FLOATING:
		line_length = move_toward(line_length, _target_line_length, reel_speed * delta)
		var anchor: Vector3 = line_anchor.global_position
		accel += HookRules.pull_acceleration(global_position, anchor, line_length, line_stiffness)
		linear_velocity = HookRules.limit_velocity(
			global_position, linear_velocity, anchor, line_length
		)
	apply_central_force(accel * mass)


## Diz se o anzol está fora da vara (voando ou na água).
func is_deployed() -> bool:
	return state != State.STOWED


## Joga o anzol de [param from] com [param velocity]; a linha começa sem limite.
func launch(from: Vector3, velocity: Vector3) -> void:
	state = State.FLYING
	_biting = false
	_flight_time = 0.0
	line_length = UNLIMITED_LINE
	_target_line_length = UNLIMITED_LINE
	surface_y = -INF
	# Adiado como o stow(): chamadas adiadas rodam na ordem, então o último pedido vale.
	_shape.set_deferred("disabled", false)
	freeze = false
	global_position = from
	linear_velocity = velocity
	angular_velocity = Vector3.ZERO
	show()


## Recolhe o anzol para a vara: some e para.
func stow() -> void:
	state = State.STOWED
	_biting = false
	freeze = true
	_shape.set_deferred("disabled", true)
	hide()


## Liga ou desliga o afundamento da mordida.
func set_biting(biting: bool) -> void:
	_biting = biting


## Pede que a linha encurte até [param length]; o anzol é puxado para perto da vara.
func reel_to(length: float) -> void:
	_target_line_length = maxf(length, MIN_LINE_LENGTH)


## Quanto o anzol está abaixo da superfície da água; 0 ou menos se está acima ou se não há água por
## perto. Guarda a altura da superfície em surface_y.
func _depth_in_water() -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * probe_range,
		global_position + Vector3.DOWN * probe_range,
		PhysicsLayers.WATER
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 0.0
	var surface: Vector3 = hit["position"]
	surface_y = surface.y
	return surface_y - global_position.y


## Passa a boiar e avisa a distância; a linha fica com a folga de line_slack.
func _land() -> void:
	state = State.FLOATING
	var anchor: Vector3 = line_anchor.global_position
	line_length = maxf(global_position.distance_to(anchor) * line_slack, MIN_LINE_LENGTH)
	_target_line_length = line_length
	var offset: Vector3 = global_position - anchor
	landed.emit(Vector2(offset.x, offset.z).length())


## Durante o voo, qualquer colisão com o barco encerra o lançamento.
func _on_body_entered(_body: Node) -> void:
	if state == State.FLYING:
		hit_obstacle.emit()
