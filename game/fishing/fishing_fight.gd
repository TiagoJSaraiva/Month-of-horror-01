class_name FishingFight
extends RefCounted
## A puxada do peixe fisgado (regras puras): o jogador espera, e de tempos em tempos surge um QTE de
## roda (SkillCheck) que ele precisa acertar. A quantidade e a dificuldade vêm do nível do peixe.
## A qualquer momento em que os erros passam os acertos, o peixe escapa; resolvidos todos os QTEs
## sem isso, o peixe é pescado.

## Um QTE apareceu; o HUD desenha a roda lendo [param check].
signal check_started(check: SkillCheck)
## O QTE terminou; [param hit] diz se foi acerto.
signal check_finished(hit: bool)

enum State { WAITING, CHECKING, CAUGHT, ESCAPED }

var state: State = State.WAITING
var fish: FishData
var hits: int = 0
var misses: int = 0
## Resultado de cada QTE já resolvido, na ordem (true = acerto), para o HUD.
var history: Array[bool] = []
## Quantos QTEs a puxada tem no total.
var total: int
## O QTE em andamento; nulo fora do estado CHECKING.
var current_check: SkillCheck

var _fishing_power: float
var _rng: RandomNumberGenerator
var _wait_left: float


## Cria a puxada com o primeiro QTE ainda por vir, no tempo sorteado.
func _init(hooked_fish: FishData, fishing_power: float, rng: RandomNumberGenerator) -> void:
	fish = hooked_fish
	_fishing_power = fishing_power
	_rng = rng
	total = FightRules.qte_count(fish.level)
	_roll_wait()


## Fração da puxada já resolvida, de 0 a 1; puxa o anzol para perto da vara.
func progress() -> float:
	return float(hits + misses) / float(total)


## Diz se a puxada acabou.
func is_finished() -> bool:
	return state == State.CAUGHT or state == State.ESCAPED


## Avança a espera ou o QTE em andamento. Um QTE que acaba sem clique conta como erro.
func update(delta: float) -> void:
	match state:
		State.WAITING:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_start_check()
		State.CHECKING:
			current_check.update(delta)
			if current_check.state != SkillCheck.State.RUNNING:
				_resolve_check()


## Clique do jogador. Só vale com um QTE em andamento; fora dele, é ignorado.
func press() -> void:
	if state != State.CHECKING:
		return
	current_check.press()
	if current_check.state != SkillCheck.State.RUNNING:
		_resolve_check()


## Desistir: o peixe escapa. Depois do fim, não faz nada.
func give_up() -> void:
	if not is_finished():
		_finish(State.ESCAPED)


## Sorteia a espera até o próximo QTE, no intervalo do nível do peixe.
func _roll_wait() -> void:
	var wait_range: Vector2 = FightRules.wait_range(fish.level)
	_wait_left = _rng.randf_range(wait_range.x, wait_range.y)


## Cria o QTE com a velocidade e a zona do nível e o anuncia.
func _start_check() -> void:
	current_check = SkillCheck.new(
		_rng, FightRules.marker_speed(fish.level), FightRules.zone_size(fish.level, _fishing_power)
	)
	state = State.CHECKING
	check_started.emit(current_check)


## Conta o acerto ou o erro do QTE que acabou, guarda no histórico e decide: erros acima dos
## acertos, o peixe escapa; todos resolvidos, é pescado; senão, espera o próximo.
func _resolve_check() -> void:
	var hit: bool = current_check.state == SkillCheck.State.HIT
	history.append(hit)
	if hit:
		hits += 1
	else:
		misses += 1
	current_check = null
	check_finished.emit(hit)
	if misses > hits:
		_finish(State.ESCAPED)
	elif hits + misses >= total:
		_finish(State.CAUGHT)
	else:
		state = State.WAITING
		_roll_wait()


## Encerra a puxada no estado final.
func _finish(final_state: State) -> void:
	state = final_state
	current_check = null
