extends GdUnitTestSuite
## Comportamento principal da fisgada: ao fisgar, a vara recua, a câmera gira até o anzol e a
## puxada começa com a roda de QTE no HUD; o botão direito desiste do peixe.

const NIGHT_SCENE: String = "res://night/night.tscn"
const PLAYER_ON_DECK: Vector3 = Vector3(0.0, 1.0, 1.0)
## Ponto no mar, a boreste, na altura da cabeça do jogador.
const SEA_LOOK_POINT: Vector3 = Vector3(40.0, 2.6, 1.0)
const BITE_HINT: String = "Something's biting! Click to hook it."
## Quanto o jogador desvia o olhar do anzol antes da fisgada, em radianos.
const LOOK_AWAY_RADIANS: float = 1.8
const BITE_WAIT_STEPS: int = 150


func test_hooking_the_fish_turns_the_camera_to_the_hook_and_starts_the_fight() -> void:
	var runner: GdUnitSceneRunner = scene_runner(NIGHT_SCENE)
	var player: Player = runner.find_child("Player") as Player
	var head: Node3D = runner.find_child("Head") as Node3D
	var camera: Camera3D = runner.find_child("Camera3D") as Camera3D
	var hook: FishingHook = runner.find_child("FishingHook") as FishingHook
	var hud_events: HudEvents = (runner.find_child("FishingRod") as FishingRod).hud_events
	var bites: Array[int] = [0]
	hud_events.hint_requested.connect(
		func(text: String, _seconds: float) -> void:
			if text == BITE_HINT:
				bites[0] += 1
	)
	var fights: Array[int] = [0, 0]
	hud_events.fight_started.connect(func(_fight: FishingFight) -> void: fights[0] += 1)
	hud_events.fight_finished.connect(func() -> void: fights[1] += 1)
	player.global_position = PLAYER_ON_DECK
	await await_millis(100)
	camera.look_at(SEA_LOOK_POINT)
	await await_millis(100)
	runner.simulate_action_pressed("primary_action")
	await await_millis(200)
	runner.simulate_action_pressed("primary_action")
	for _step: int in BITE_WAIT_STEPS:
		if bites[0] > 0:
			break
		await await_millis(100)
	assert_int(bites[0]).is_equal(1)
	# O jogador olha para outro lado enquanto espera; a fisgada precisa trazer o olhar de volta.
	head.rotate_y(LOOK_AWAY_RADIANS)

	runner.simulate_action_pressed("primary_action")
	await await_millis(1200)

	assert_int(fights[0]).is_equal(1)
	var to_hook: Vector3 = (hook.global_position - camera.global_position).normalized()
	var facing: Vector3 = -camera.global_basis.z
	assert_float(facing.dot(to_hook)).is_greater(0.97)

	runner.simulate_action_pressed("secondary_action")
	await await_millis(200)

	assert_int(fights[1]).is_equal(1)
	assert_bool(player.hands.state.tool_busy).is_false()
	assert_bool(hook.is_deployed()).is_false()
