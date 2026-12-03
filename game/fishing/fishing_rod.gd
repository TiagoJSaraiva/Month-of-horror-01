class_name FishingRod
extends Node3D
## Vara de pesca na mão direita: o primeiro clique ergue a vara e abre o medidor de força, o segundo
## golpeia com ela e, quando ela para à frente, solta o anzol físico. A vara troca de isca e conduz
## a tentativa, da mordida à puxada com QTEs.
## As regras ficam em FishingAttempt; aqui entram só o input, o visual e as mensagens.

## A vara pede que a câmera olhe para [param point] (o anzol, na fisgada).
signal look_requested(point: Vector3)

## Quanto a ponta da vara recua ao fisgar, em metros, e quanto dura o recuo e a volta.
const KICK_DISTANCE: float = 0.12
const KICK_OUT_SECONDS: float = 0.08
const KICK_BACK_SECONDS: float = 0.3
## Comprimento da linha, em metros, a que o anzol chega com a puxada completa.
const REEL_END_LENGTH: float = 2.5
## Distância, em metros, que o anzol guarda de uma parede entre o olho e a ponta da vara; maior
## que o raio de colisão dele (0,06 m).
const RELEASE_MARGIN: float = 0.1

@export var hands: Hands
@export var hud_events: HudEvents
@export var baits: Array[BaitData] = []
## Aumenta a zona de acerto dos QTEs da puxada. Cartas e upgrades vão aumentar.
@export var fishing_power: float = 1.0
## Chance, de 0 a 1, de o peixe pescado vir em dobro (carta lendária).
@export var double_catch_chance: float = 0.0
## Quanto tempo, em segundos, as mensagens de resultado ficam na tela.
@export var result_hint_seconds: float = 2.5
@export_group("Lançamento")
## Velocidade do medidor de força, em trilhos por segundo.
@export var meter_speed: float = 1.6
## Velocidade do anzol com a força mínima e a máxima, em m/s. O alcance não tem limite: ele sai
## da velocidade, do arrasto do ar e da gravidade (a 30°, 6 m/s dão uns 6 m, 20 m/s uns 25 m e
## 40 m/s uns 47 m, contados do jogador).
@export var min_cast_speed: float = 6.0
@export var max_cast_speed: float = 40.0
## Ângulo, acima da horizontal, em que o anzol sai.
@export var cast_angle_degrees: float = 30.0
## Distância, em metros, da água onde o anzol cai em que a espera pela mordida cai pela metade.
@export var bite_half_distance: float = 30.0
## Piso do multiplicador da espera pela mordida, de 0 a 1: por mais longe que caia, o peixe não
## morde antes disso.
@export var min_bite_multiplier: float = 0.2

var _bait_index: int = 0
var _attempt: FishingAttempt
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _meter_open: bool = false
var _fight_start_length: float = 0.0
var _kick_tween: Tween

@onready var _model: Node3D = $Grip/Model
@onready var _tip: Marker3D = $Grip/Model/Tip
@onready var _hook: FishingHook = $FishingHook
@onready var _swing: RodSwing = $RodSwing


## Conecta o anzol, o gesto da vara e hands.changed e mostra a isca inicial no HUD. Sem Hands,
## HudEvents ou iscas, registra um aviso no console e a vara não funciona.
func _ready() -> void:
	_rng.randomize()
	if hands == null or hud_events == null or baits.is_empty():
		push_warning("FishingRod sem Hands, HudEvents ou iscas: a vara não funciona.")
		return
	_hook.landed.connect(_on_hook_landed)
	_hook.landed_on_boat.connect(_on_hook_landed_on_boat)
	_hook.lost.connect(_on_hook_lost)
	_swing.released.connect(_on_swing_released)
	hands.changed.connect(_on_hands_changed)
	_on_hands_changed()
	hud_events.bait_changed.emit(_current_bait().display_name)


## Com a vara na mão: o primário abre o medidor (sem tentativa) ou age na tentativa (travar a força,
## fisgar, responder ao QTE); o secundário desiste, se há tentativa; a tecla de isca troca a isca,
## só sem tentativa.
func _unhandled_input(event: InputEvent) -> void:
	if hands == null or baits.is_empty() or not hands.state.is_tool_ready(HandsState.Tool.ROD):
		return
	if event.is_action_pressed(&"primary_action"):
		if _attempt == null:
			_start_attempt()
		else:
			_attempt.press()
	elif event.is_action_pressed(&"secondary_action") and _attempt != null:
		_attempt.cancel()
	elif event.is_action_pressed(&"cycle_bait") and _attempt == null:
		_bait_index = posmod(_bait_index + 1, baits.size())
		hud_events.bait_changed.emit(_current_bait().display_name)
	else:
		return
	get_viewport().set_input_as_handled()


## Avança a tentativa em andamento a cada quadro.
func _process(delta: float) -> void:
	if _attempt != null:
		_attempt.update(delta)


## Cria a tentativa, ocupa as mãos, ergue a vara e abre o medidor de força no HUD.
func _start_attempt() -> void:
	_attempt = FishingAttempt.new(
		_current_bait().fish,
		fishing_power,
		_rng,
		meter_speed,
		bite_half_distance,
		min_bite_multiplier
	)
	_attempt.state_changed.connect(_on_attempt_state_changed)
	hands.state.tool_busy = true
	_swing.raise()
	_meter_open = true
	hud_events.cast_meter_started.emit(_attempt.cast_meter)
	hud_events.hint_requested.emit("Click again to cast.", 0.0)


## Devolve a isca selecionada no momento.
func _current_bait() -> BaitData:
	return baits[_bait_index]


## Joga o anzol para onde a câmera olha, com a velocidade que a força travada dá. Ele sai da
## ponta da vara, ou de antes da parede que estiver entre o olho e ela.
func _launch_hook() -> void:
	var facing: Vector3 = -global_basis.z
	var velocity: Vector3 = CastRules.launch_velocity(
		facing, _attempt.cast_power, min_cast_speed, max_cast_speed, cast_angle_degrees
	)
	_hook.launch(_release_point(), velocity)


## Ponto de onde o anzol sai: a ponta da vara, recuada se ela atravessou uma parede ou a amurada
## (a vara fica presa à câmera e não colide com nada).
func _release_point() -> Vector3:
	# A vara é filha da câmera sem deslocamento, então a origem dela é o olho do jogador.
	var eye: Vector3 = global_position
	var tip: Vector3 = _tip.global_position
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		eye, tip, PhysicsLayers.WORLD
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var hit_position: Vector3 = hit["position"] if not hit.is_empty() else tip
	return CastRules.release_point(eye, tip, not hit.is_empty(), hit_position, RELEASE_MARGIN)


## Fecha o medidor no HUD, se ele está aberto.
func _close_meter() -> void:
	if _meter_open:
		_meter_open = false
		hud_events.cast_meter_finished.emit()


## Reage a cada estado da tentativa: ao travar a força, golpeia com a vara (o anzol sai no fim do
## golpe, em _on_swing_released); na mordida, afunda a boia e pede a fisgada; na puxada, dá a
## puxadinha, vira a câmera para o anzol e abre o HUD dela; nos estados finais, encerra via _finish.
func _on_attempt_state_changed(state: FishingAttempt.State) -> void:
	match state:
		FishingAttempt.State.CASTING:
			_close_meter()
			hud_events.hint_requested.emit("", 0.0)
			_swing.swing()
		FishingAttempt.State.WAITING:
			hud_events.hint_requested.emit("Waiting for a bite...", 0.0)
		FishingAttempt.State.BITING:
			_hook.set_biting(true)
			hud_events.hint_requested.emit("Something's biting! Click to hook it.", 0.0)
		FishingAttempt.State.REELING:
			hud_events.hint_requested.emit("", 0.0)
			_start_fight()
		FishingAttempt.State.CAUGHT:
			_finish("You caught a %s!" % _attempt.fish.display_name)
		FishingAttempt.State.ESCAPED:
			_finish("It got away...")
		FishingAttempt.State.CANCELLED:
			_finish("")


## Começa a puxada: a vara dá uma puxadinha, a câmera vira para o anzol, o HUD mostra os QTEs e
## cada QTE resolvido traz o anzol mais perto.
func _start_fight() -> void:
	_fight_start_length = _hook.line_length
	_attempt.fight.check_finished.connect(_on_fight_check_finished)
	hud_events.fight_started.emit(_attempt.fight)
	_kick_rod()
	look_requested.emit(_hook.global_position)


## A vara recua e volta, a puxadinha de quem sente o peixe fisgar.
func _kick_rod() -> void:
	if _kick_tween != null:
		_kick_tween.kill()
	var rest: Vector3 = _model.position
	_kick_tween = create_tween()
	_kick_tween.tween_property(
		_model, "position", rest + Vector3(0.0, 0.0, KICK_DISTANCE), KICK_OUT_SECONDS
	)
	_kick_tween.tween_property(_model, "position", rest, KICK_BACK_SECONDS)


## Cada QTE resolvido encurta a linha: o anzol vem para perto da vara conforme a puxada avança.
func _on_fight_check_finished(_hit: bool) -> void:
	_hook.reel_to(lerpf(_fight_start_length, REEL_END_LENGTH, _attempt.fight.progress()))


## A vara parou à frente no fim do golpe: solta o anzol, se a tentativa ainda espera por ele.
func _on_swing_released() -> void:
	if _attempt != null and _attempt.state == FishingAttempt.State.CASTING:
		_launch_hook()


## O anzol tocou a água em [param position]: repassa à tentativa a distância horizontal até o
## jogador (a vara está na câmera, sobre o corpo), e ela começa a esperar a mordida.
func _on_hook_landed(position: Vector3) -> void:
	if _attempt != null:
		var offset: Vector3 = position - global_position
		_attempt.land(Vector2(offset.x, offset.z).length())


## O anzol assentou no barco sem achar o mar: recolhe a linha e avisa que ele caiu no convés.
func _on_hook_landed_on_boat() -> void:
	_cancel_cast("The hook landed on the boat.")


## O anzol não pousou a tempo e se perdeu: recolhe a linha e avisa onde lançar.
func _on_hook_lost() -> void:
	_cancel_cast("Cast over the water.")


## Cancela a tentativa em andamento e mostra [param message] no HUD.
func _cancel_cast(message: String) -> void:
	if _attempt == null:
		return
	_attempt.cancel()
	hud_events.hint_requested.emit(message, result_hint_seconds)


## Encerra a tentativa: recolhe o anzol, põe a vara em repouso, fecha o medidor e o HUD da puxada
## (se estavam abertos), libera as mãos, mostra a mensagem e, se pescado, entrega o peixe, às vezes
## em dobro.
func _finish(message: String) -> void:
	var caught_fish: FishData = (
		_attempt.fish if _attempt.state == FishingAttempt.State.CAUGHT else null
	)
	if _attempt.fight != null:
		hud_events.fight_finished.emit()
	_close_meter()
	_attempt = null
	_hook.stow()
	_swing.reset()
	hands.state.tool_busy = false
	hud_events.hint_requested.emit(message, result_hint_seconds)
	# O peixe vai para as mãos só depois de a vara liberar as mãos.
	if caught_fish != null:
		var amount: int = 2 if _rng.randf() < double_catch_chance else 1
		hands.carry_item(caught_fish, amount)


## Mostra a vara só quando ela é a ferramenta na mão; guardá-la com a linha na água cancela a
## tentativa.
func _on_hands_changed() -> void:
	_model.visible = hands.state.is_tool_ready(HandsState.Tool.ROD)
	# Sacar o revólver com a linha na água recolhe a linha: o peixe em andamento se perde.
	if _attempt != null and hands.state.tool != HandsState.Tool.ROD:
		_attempt.cancel()
