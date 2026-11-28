extends GdUnitTestSuite
## Comportamento principal da compensação do balanço: com compensação total, o mundo de fora
## aparece parado para a câmera do jogador, mesmo com o balanço exagerado e o jogador virado.

const NIGHT_SCENE: String = "res://night/night.tscn"


func test_full_compensation_keeps_the_outside_world_still_on_screen() -> void:
	var runner: GdUnitSceneRunner = scene_runner(NIGHT_SCENE)
	var sway: BoatSway = runner.find_child("OutsideWorld") as BoatSway
	var stabilizer: ViewStabilizer = runner.find_child("ViewStabilizer") as ViewStabilizer
	var camera: Camera3D = runner.find_child("Camera3D") as Camera3D
	sway.intensity = 6.0
	stabilizer.compensation = 1.0
	# Jogador olhando para o lado, para a rolagem do barco virar arfagem na câmera.
	stabilizer.look.rotate_y(PI * 0.5)

	await await_millis(1500)

	# Sem balanço, a câmera veria o mundo girado só pela orientação do Head (a do jogador mais o
	# olhar para o lado). Com a compensação total, é isso que sobra, em qualquer instante.
	var head: Node3D = stabilizer.look
	var seen: Basis = camera.global_basis.inverse() * sway.global_basis
	var expected: Basis = head.global_basis.inverse()
	(
		assert_float(seen.get_rotation_quaternion().angle_to(expected.get_rotation_quaternion()))
		. is_less(0.01)
	)
