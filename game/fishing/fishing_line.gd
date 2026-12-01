class_name FishingLine
extends Node3D
## Linha de pesca visível: uma corda simulada (RopeSimulation) entre a ponta da vara e o anzol,
## desenhada como uma polilinha. Aparece só com o anzol fora da vara. Não decide nada da física:
## o limite da linha é do FishingHook.

## Folga da linha em voo e na água: o comprimento é a distância × este valor, no máximo o
## comprimento da linha do anzol.
const SLACK: float = 1.02

@export var hook: FishingHook
## Ponta da vara, onde a linha está presa.
@export var line_anchor: Node3D
@export var point_count: int = 20
## Aceleração da gravidade sobre a linha, em m/s².
@export var gravity: float = 6.0
## Fração da velocidade que a linha perde por segundo.
@export var damping: float = 2.0
@export var color: Color = Color(0.85, 0.85, 0.8)

var _rope: RopeSimulation
var _mesh: ImmediateMesh = ImmediateMesh.new()


## Fica solta do pai (a câmera), na origem do mundo, e monta a malha da polilinha, escondida.
func _ready() -> void:
	top_level = true
	# O top_level guarda a pose global da câmera no spawn. Os pontos da corda já estão no mundo:
	# sem zerar a pose, a linha era desenhada deslocada e girada, longe da ponta da vara.
	global_transform = Transform3D.IDENTITY
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = _mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Linha longa e fina: sem margem, o corte por visibilidade a esconderia nas pontas da tela.
	instance.extra_cull_margin = 100.0
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	instance.material_override = material
	add_child(instance)
	hide()


## Com o anzol fora, avança a corda e a redesenha; com ele guardado, some e esquece a corda.
func _physics_process(delta: float) -> void:
	if not hook.is_deployed():
		_rope = null
		hide()
		return
	var start: Vector3 = line_anchor.global_position
	var end: Vector3 = hook.global_position
	var length: float = maxf(minf(hook.line_length, start.distance_to(end) * SLACK), 0.1)
	if _rope == null:
		_rope = RopeSimulation.new(point_count, start, end, length)
		show()
	_rope.set_length(length)
	_rope.step(delta, start, end, Vector3.DOWN * gravity, damping, 24, hook.surface_y)
	_redraw()


## Refaz a polilinha com os pontos atuais da corda.
func _redraw() -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for point: Vector3 in _rope.points:
		_mesh.surface_add_vertex(point)
	_mesh.surface_end()
