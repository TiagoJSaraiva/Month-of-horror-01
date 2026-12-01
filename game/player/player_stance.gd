class_name PlayerStance
extends Node
## Postura do jogador em pé, correndo ou agachado. Decide a postura com StanceRules e aplica a
## altura na cápsula do corpo e na cabeça (os olhos).

## Raio da esfera que procura teto acima da cabeça agachada. Menor que a cápsula, para não
## travar o jogador em vão ao lado de uma parede.
const CEILING_PROBE_RADIUS: float = 0.3

@export var stand_height: float = 1.8
@export var crouch_height: float = 1.1
## Distância dos olhos até o topo da cápsula, em metros.
@export var eye_drop: float = 0.2
@export var sprint_multiplier: float = 1.6
@export var crouch_multiplier: float = 0.5
## Metros por segundo com que a altura da cápsula muda ao agachar e levantar.
@export var height_change_speed: float = 4.0
@export var head: Node3D
@export var body_shape: CollisionShape3D
@export var ceiling_check: ShapeCast3D

var stance: StanceRules.Stance = StanceRules.Stance.STANDING

var _height: float
var _capsule: CapsuleShape3D


## Separa a cápsula das outras instâncias da cena, monta a sonda de teto e aplica a altura em pé.
func _ready() -> void:
	_height = stand_height
	# O sub-recurso é compartilhado entre as instâncias da cena: sem a cópia, o jogador de uma noite
	# deixaria a cápsula agachada para o da noite seguinte.
	_capsule = (body_shape.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	body_shape.shape = _capsule
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = CEILING_PROBE_RADIUS
	ceiling_check.shape = probe
	ceiling_check.position = Vector3(0.0, crouch_height - CEILING_PROBE_RADIUS, 0.0)
	ceiling_check.target_position = Vector3(0.0, stand_height - crouch_height, 0.0)
	_apply_height()


## Atualiza a postura e a altura a cada quadro de física. [param moving_forward] diz se o input
## empurra o jogador para frente; [param on_floor], se ele está no chão (no ar a postura não muda).
func update(
	wants_sprint: bool, wants_crouch: bool, moving_forward: bool, on_floor: bool, delta: float
) -> void:
	stance = StanceRules.resolve(
		stance, wants_sprint, wants_crouch, moving_forward, _has_room_to_stand(), on_floor
	)
	var target: float = StanceRules.target_height(stance, stand_height, crouch_height)
	_height = StanceRules.next_height(_height, target, height_change_speed, delta)
	_apply_height()


## Multiplicador da velocidade de caminhada na postura atual.
func speed_multiplier() -> float:
	return StanceRules.speed_multiplier(stance, sprint_multiplier, crouch_multiplier)


## Diz se cabe em pé: só consulta o teto quando está agachado.
func _has_room_to_stand() -> bool:
	if stance != StanceRules.Stance.CROUCHING:
		return true
	ceiling_check.force_shapecast_update()
	return not ceiling_check.is_colliding()


## Põe a altura atual na cápsula (pés fixos no chão) e nos olhos.
func _apply_height() -> void:
	_capsule.height = _height
	body_shape.position.y = _height / 2.0
	head.position.y = _height - eye_drop
