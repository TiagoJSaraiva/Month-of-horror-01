class_name ViewStabilizer
extends Node
## Faz o jogador tentar ficar na vertical enquanto o barco balança: a câmera gira uma fração do
## balanço, então o horizonte e o céu balançam menos na tela e o interior do barco balança um
## pouco. Não mexe no mundo de fora: ele continua girando por inteiro (BoatSway).

## Quem aplica a inclinação à câmera. O Head do jogador.
@export var look: MouseLook
## Fração do balanço que a cabeça compensa: 0 deixa a câmera presa ao barco (o mundo balança por
## inteiro) e 1 deixa o mundo parado na tela (o interior do barco balança por inteiro).
@export_range(0.0, 1.0, 0.01) var compensation: float = 0.5


## Recebe o balanço do barco (radianos, x = arfagem, z = rolagem) e inclina a câmera para
## compensá-lo, no referencial de quem olha. Ligado ao BoatSway.sway_changed pela Night.
func set_sway(angles: Vector3) -> void:
	var tilt: Basis = SwayRules.view_tilt(angles, compensation)
	look.set_view_tilt(SwayRules.to_local(tilt, look.global_basis))
