class_name FishingHook
extends RigidBody3D
## Anzol com boia, um corpo físico: voa com gravidade e arrasto do ar, entra na água com empuxo e
## arrasto da água, boia acompanhando as ondas e fica preso à vara pela linha. As contas ficam em
## HookRules; aqui só se lê o mundo e se aplica o resultado. É filho da vara com top_level, para a
## câmera não o carregar.

## Pousou na água; [param position] é onde ele tocou a superfície.
signal landed(position: Vector3)
## Parou no barco sem chegar à água: o lançamento não valeu.
signal landed_on_boat
## Voou tempo demais sem chegar à água.
signal lost

enum State { STOWED, FLYING, FLOATING }

## Tempo máximo de voo, em segundos, antes de dar o lançamento por perdido.
const MAX_FLIGHT_SECONDS: float = 10.0
## Comprimento de linha tratado como sem limite durante o voo.
const UNLIMITED_LINE: float = 1.0e6
## Menor comprimento de linha, em metros.
const MIN_LINE_LENGTH: float = 0.5
## Velocidade, em m/s, abaixo da qual o anzol em contato com o barco conta como parado.
const REST_SPEED: float = 0.5
## Quanto tempo, em segundos, parado em contato com o barco até o lançamento ser dado como perdido.
const REST_SECONDS: float = 0.6

## Ponta da vara, onde a linha está presa.
@export var line_anchor: Node3D
## Raio da boia, em metros, usado nas contas de empuxo e de arrasto. A massa é a do corpo.
@export var bobber_radius: float = 0.08
@export_group("Água")
## Força, em newtons, com que o peixe puxa a boia para baixo durante a mordida.
@export var bite_pull_force: float = 14.0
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
var _rest_time: float = 0.0
var _target_line_length: float = UNLIMITED_LINE
## Lançamento pedido e ainda não aplicado ao corpo (ver _integrate_forces).
var _launch_pending: bool = false
var _launch_from: Vector3 = Vector3.ZERO
var _launch_velocity: Vector3 = Vector3.ZERO
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _shape: CollisionShape3D = $CollisionShape3D


## Começa guardado.
func _ready() -> void:
	stow()


## Procura a água, pousa o anzol que a alcançou, aplica arrasto, empuxo e limite da linha e, no
## voo, dá o lançamento por perdido se o anzol assentou no barco ou voou demais. Com o lançamento
## ainda não aplicado ao corpo, não faz nada: o corpo ainda está onde foi guardado.
func _physics_process(delta: float) -> void:
	if state == State.STOWED or _launch_pending:
		return
	if not visible:
		show()
	var immersion: float = _immersion()
	if state == State.FLYING:
		if immersion > 0.0:
			_land()
		elif _has_failed_flight(delta):
			return
	var accel: Vector3 = Vector3.ZERO
	if immersion > 0.0:
		var pull: float = bite_pull_force if _biting else 0.0
		accel += HookRules.water_acceleration(
			immersion, linear_velocity, bobber_radius, mass, _gravity * gravity_scale, pull, delta
		)
	else:
		accel += HookRules.air_acceleration(linear_velocity, bobber_radius, mass, delta)
	if state == State.FLOATING:
		line_length = move_toward(line_length, _target_line_length, reel_speed * delta)
		var anchor: Vector3 = line_anchor.global_position
		accel += HookRules.pull_acceleration(global_position, anchor, line_length, line_stiffness)
		linear_velocity = HookRules.limit_velocity(
			global_position, linear_velocity, anchor, line_length
		)
	apply_central_force(accel * mass)


## Aplica o lançamento pedido no passo de física: põe o corpo em _launch_from com
## _launch_velocity.
func _integrate_forces(body_state: PhysicsDirectBodyState3D) -> void:
	if not _launch_pending:
		return
	# Mover o nó (global_position) não basta: o motor às vezes sincronizava a posição antiga de
	# volta antes de receber a nova, e o anzol saía de onde tinha sido guardado, com a velocidade
	# nova. Aqui, dentro do passo, a posição vale sempre.
	body_state.transform = Transform3D(Basis.IDENTITY, _launch_from)
	body_state.linear_velocity = _launch_velocity
	body_state.angular_velocity = Vector3.ZERO
	_launch_pending = false


## Diz se o anzol está fora da vara (voando ou na água), já no ponto de onde foi lançado.
func is_deployed() -> bool:
	return state != State.STOWED and not _launch_pending


## Joga o anzol de [param from] com [param velocity]; a linha começa sem limite. O corpo só é
## movido no próximo passo de física, e até lá o anzol fica invisível e is_deployed() é falso.
func launch(from: Vector3, velocity: Vector3) -> void:
	state = State.FLYING
	_biting = false
	_flight_time = 0.0
	_rest_time = 0.0
	line_length = UNLIMITED_LINE
	_target_line_length = UNLIMITED_LINE
	surface_y = -INF
	# Adiado como o stow(): chamadas adiadas rodam na ordem, então o último pedido vale.
	_shape.set_deferred("disabled", false)
	freeze = false
	_launch_from = from
	_launch_velocity = velocity
	_launch_pending = true


## Recolhe o anzol para a vara: some, para e descarta o lançamento ainda não aplicado.
func stow() -> void:
	state = State.STOWED
	_biting = false
	_launch_pending = false
	freeze = true
	_shape.set_deferred("disabled", true)
	hide()


## Liga ou desliga o afundamento da mordida.
func set_biting(biting: bool) -> void:
	_biting = biting


## Pede que a linha encurte até [param length]; o anzol é puxado para perto da vara.
func reel_to(length: float) -> void:
	_target_line_length = maxf(length, MIN_LINE_LENGTH)


## Quanto da boia está abaixo da superfície (0 se está acima ou se não há água por perto). Guarda a
## altura da superfície em surface_y.
func _immersion() -> float:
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
	return HookRules.immersion(surface_y, global_position.y, bobber_radius)


## Passa a boiar e avisa onde tocou a água; a linha fica com a folga de line_slack.
func _land() -> void:
	state = State.FLOATING
	var anchor: Vector3 = line_anchor.global_position
	line_length = maxf(global_position.distance_to(anchor) * line_slack, MIN_LINE_LENGTH)
	_target_line_length = line_length
	landed.emit(global_position)


## Diz se o voo falhou e avisa: o anzol voou tempo demais ou ficou parado em contato com o barco.
## Bater no barco e seguir caindo não é falha: o anzol só quica e pode ainda cair no mar.
func _has_failed_flight(delta: float) -> bool:
	_flight_time += delta
	if _flight_time > MAX_FLIGHT_SECONDS:
		lost.emit()
		return true
	var resting: bool = HookRules.is_resting(linear_velocity.length(), REST_SPEED)
	if get_contact_count() > 0 and resting:
		_rest_time += delta
	else:
		_rest_time = 0.0
	if _rest_time >= REST_SECONDS:
		landed_on_boat.emit()
		return true
	return false
