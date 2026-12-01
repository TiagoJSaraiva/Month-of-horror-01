class_name CastMeterView
extends Control
## Desenha o medidor de força do lançamento: um trilho vertical que enche de baixo para cima.
## Só lê o CastMeter; as regras ficam nele.

const TRACK_COLOR: Color = Color(0.08, 0.12, 0.16, 0.85)
const LOW_COLOR: Color = Color(0.3, 0.85, 0.4, 0.9)
const HIGH_COLOR: Color = Color(0.95, 0.3, 0.2, 0.9)
const MARKER_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)
## Medidas em pixels.
const MARKER_HEIGHT: float = 4.0

var _meter: CastMeter


## Redesenha enquanto há um medidor para mostrar.
func _process(_delta: float) -> void:
	if _meter != null:
		queue_redraw()


## Passa a desenhar o medidor e se mostra.
func show_meter(meter: CastMeter) -> void:
	_meter = meter
	show()


## Larga o medidor e se esconde.
func hide_meter() -> void:
	_meter = null
	hide()


## Desenha o trilho, o enchimento (verde embaixo, vermelho no topo) e a marca no valor atual.
func _draw() -> void:
	if _meter == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), TRACK_COLOR)
	var filled: float = _meter.value * size.y
	draw_rect(Rect2(0.0, size.y - filled, size.x, filled), LOW_COLOR.lerp(HIGH_COLOR, _meter.value))
	draw_rect(
		Rect2(0.0, size.y - filled - MARKER_HEIGHT / 2.0, size.x, MARKER_HEIGHT), MARKER_COLOR
	)
