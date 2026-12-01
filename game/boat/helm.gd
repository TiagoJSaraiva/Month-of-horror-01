class_name Helm
extends Interactable
## Volante (leme) da cabine. Com o pedido da noite completo, segurar E nele leva o barco de volta ao
## porto, e a noite acaba antes do amanhecer.

## O jogador pediu a volta ao porto com o pedido completo.
signal steered

## Segundos segurando E até o barco partir, para a noite não acabar com um toque sem querer.
@export var hold_seconds: float = 1.5

## Pedido da noite. A Night define no começo dela; sem pedido, o volante não tem ação.
var order: NightOrder


## Dica de interação: voltar ao porto, só com o pedido completo; vazia antes disso.
func get_prompt(_hands: Hands) -> String:
	if order == null or not order.is_complete():
		return ""
	return "Head back to port"


## Tempo segurando E até a volta ao porto.
func get_hold_seconds(_hands: Hands) -> float:
	return hold_seconds


## Emite steered, se o pedido está completo.
func interact(hands: Hands) -> void:
	if get_prompt(hands).is_empty():
		return
	steered.emit()
