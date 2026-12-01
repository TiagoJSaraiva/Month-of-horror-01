class_name FishingRod
extends Node3D
## Vara de pesca na mão direita: o primeiro clique abre o medidor de força, o segundo lança o anzol
## físico, e a vara troca de isca e conduz a tentativa.
## As regras ficam em FishingAttempt; aqui entram só o input, o visual e as mensagens.

@export var hands: Hands
@export var hud_events: HudEvents
@export var baits: Array[BaitData] = []
## Multiplica a velocidade da captura no minijogo. Cartas e upgrades vão aumentar.
@export var fishing_power: float = 1.0
## Chance, de 0 a 1, de o peixe pescado vir em dobro (carta lendária).
@export var double_catch_chance: float = 0.0
## Quanto tempo, em segundos, as mensagens de resultado ficam na tela.
@export var result_hint_seconds: float = 2.5
@export_group("Lançamento")
## Velocidade do medidor de força, em trilhos por segundo.
@export var meter_speed: float = 1.6
## Velocidade do anzol com a força mínima e a máxima, em m/s.
@export var min_cast_speed: float = 6.0
@export var max_cast_speed: float = 18.0
## Ângulo, acima da horizontal, em que o anzol sai.
@export var cast_angle_degrees: float = 30.0
## Distância, em metros, tratada como o alcance máximo para encurtar a espera pela mordida.
@export var max_cast_distance: float = 32.0
## Multiplicador da espera pela mordida no alcance máximo (1 = sem efeito).
@export var farthest_bite_multiplier: float = 0.35

var _bait_index: int = 0
var _attempt: FishingAttempt
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _meter_open: bool = false

@onready var _model: Node3D = $Model
@onready var _tip: Marker3D = $Model/Tip
@onready var _hook: FishingHook = $FishingHook


## Conecta o anzol e hands.changed e mostra a isca inicial no HUD. Sem Hands, HudEvents ou iscas,
## registra um aviso no console e a vara não funciona.
func _ready() -> void:
	_rng.randomize()
	if hands == null or hud_events == null or baits.is_empty():
		push_warning("FishingRod sem Hands, HudEvents ou iscas: a vara não funciona.")
		return
	_hook.landed.connect(_on_hook_landed)
	_hook.hit_obstacle.connect(_on_hook_lost)
	_hook.lost.connect(_on_hook_lost)
	hands.changed.connect(_on_hands_changed)
	_on_hands_changed()
	hud_events.bait_changed.emit(_current_bait().display_name)


## Com a vara na mão: o primário abre o medidor (sem tentativa) ou age na tentativa (travar a força,
## fisgar); o secundário desiste, se há tentativa; a tecla de isca troca a isca, só sem tentativa.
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


## Avança a tentativa em andamento a cada quadro; segurar o botão primário puxa a linha no minijogo.
func _process(delta: float) -> void:
	if _attempt != null:
		_attempt.update(delta, Input.is_action_pressed(&"primary_action"))


## Cria a tentativa, ocupa as mãos e abre o medidor de força no HUD.
func _start_attempt() -> void:
	_attempt = FishingAttempt.new(
		_current_bait().fish, fishing_power, _rng, meter_speed, farthest_bite_multiplier
	)
	_attempt.state_changed.connect(_on_attempt_state_changed)
	hands.state.tool_busy = true
	_meter_open = true
	hud_events.cast_meter_started.emit(_attempt.cast_meter)
	hud_events.hint_requested.emit("Click again to cast.", 0.0)


## Devolve a isca selecionada no momento.
func _current_bait() -> BaitData:
	return baits[_bait_index]


## Joga o anzol para onde a câmera olha, com a velocidade que a força travada dá.
func _launch_hook() -> void:
	var facing: Vector3 = -global_basis.z
	var velocity: Vector3 = CastRules.launch_velocity(
		facing, _attempt.cast_power, min_cast_speed, max_cast_speed, cast_angle_degrees
	)
	_hook.launch(_tip.global_position, velocity)


## Fecha o medidor no HUD, se ele está aberto.
func _close_meter() -> void:
	if _meter_open:
		_meter_open = false
		hud_events.cast_meter_finished.emit()


## Reage a cada estado da tentativa: ao travar a força, lança o anzol; na mordida, afunda a boia e
## pede a fisgada; no minijogo, pede para puxar e abre o HUD dele; nos estados finais, encerra via
## _finish.
func _on_attempt_state_changed(state: FishingAttempt.State) -> void:
	match state:
		FishingAttempt.State.CASTING:
			_close_meter()
			hud_events.hint_requested.emit("", 0.0)
			_launch_hook()
		FishingAttempt.State.WAITING:
			hud_events.hint_requested.emit("Waiting for a bite...", 0.0)
		FishingAttempt.State.BITING:
			_hook.set_biting(true)
			hud_events.hint_requested.emit("Something's biting! Click to hook it.", 0.0)
		FishingAttempt.State.REELING:
			hud_events.hint_requested.emit("Hold the mouse button to reel.", 0.0)
			hud_events.minigame_started.emit(_attempt.minigame)
		FishingAttempt.State.CAUGHT:
			_finish("You caught a %s!" % _attempt.fish.display_name)
		FishingAttempt.State.ESCAPED:
			_finish("It got away...")
		FishingAttempt.State.CANCELLED:
			_finish("")


## O anzol pousou na água: repassa a distância à tentativa, que começa a esperar a mordida.
func _on_hook_landed(distance: float) -> void:
	if _attempt != null:
		_attempt.land(CastRules.distance_ratio(distance, max_cast_distance))


## O anzol bateu no barco ou se perdeu: recolhe a linha e avisa onde lançar.
func _on_hook_lost() -> void:
	if _attempt == null:
		return
	_attempt.cancel()
	hud_events.hint_requested.emit("Cast over the water.", result_hint_seconds)


## Encerra a tentativa: recolhe o anzol, fecha o medidor e o HUD do minijogo (se estavam abertos),
## libera as mãos, mostra a mensagem e, se pescado, entrega o peixe, às vezes em dobro.
func _finish(message: String) -> void:
	var caught_fish: FishData = (
		_attempt.fish if _attempt.state == FishingAttempt.State.CAUGHT else null
	)
	if _attempt.minigame != null:
		hud_events.minigame_finished.emit()
	_close_meter()
	_attempt = null
	_hook.stow()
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
