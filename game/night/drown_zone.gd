class_name DrownZone
extends Area3D
## Volume sob a superfície do mar. O jogador que entra nele se afogou.
## Fica dentro do OutsideWorld para acompanhar a altura do mar e o balanço.

signal player_drowned


## Escuta quem entra no volume.
func _ready() -> void:
	body_entered.connect(_on_body_entered)


## Avisa o afogamento quando o corpo que entrou é o jogador.
func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		player_drowned.emit()
