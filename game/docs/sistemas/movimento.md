# Movimento

## Propósito
Andar e olhar em primeira pessoa no convés e na cabine do barco.

## Componentes
- `player/player.tscn`: `Player` (`CharacterBody3D`) → `CollisionShape3D` (cápsula de 1,8 m), `Head` (`MouseLook`, a 1,6 m) → `ViewStabilizer` e `Camera3D`.
- `player/player.gd`: lê o input, calcula a velocidade horizontal com `MovementRules`, aplica a gravidade e chama `move_and_slide`.
- `player/mouse_look.gd`: gira o `Head` na horizontal e a câmera na vertical. O corpo nunca gira. `turn_towards(point, seconds)` gira suavemente até olhar para um ponto do mundo (usado na fisgada); durante o giro o mouse é ignorado. Também recebe do `ViewStabilizer` a inclinação que compensa o balanço do barco e a aplica só à câmera, nunca ao `Head`, para a direção de andar continuar no plano do convés (ver `docs/sistemas/balanco.md`).
- `player/view_stabilizer.gd`: `ViewStabilizer`, a compensação do balanço (`@export compensation`, 0 a 1).
- `player/movement_rules.gd`: regra pura da velocidade horizontal.
- `player/stance_rules.gd`: `StanceRules`, regras puras da postura (em pé, correndo ou agachado), do multiplicador de velocidade e da altura da cápsula.
- `player/player_stance.gd`: `PlayerStance` (`Player/Stance`), aplica a postura. Muda a altura da cápsula (1,8 m em pé, 1,1 m agachado, pés fixos no chão) e a altura dos olhos no `Head` com suavização, e usa o `CeilingCheck` (`ShapeCast3D`) para não levantar com teto acima. Duplica a cápsula no `_ready`, porque o sub-recurso da cena é compartilhado entre as instâncias.

## Regras
- Velocidade de caminhada de 3,5 m/s, aceleração de 20 m/s² e frenagem de 25 m/s² (`@export` no `Player`).
- O input diagonal não anda mais rápido: a direção desejada é limitada a comprimento 1.
- Pulo (Espaço): 4 m/s para cima, cerca de 0,8 m de altura, só do chão e só em pé (`@export jump_velocity` no `Player`). Não passa da amurada de 1,1 m; o modelo do barco vai mudar, e o pulo não foi calibrado para isso.
- Corrida (segurar Shift): ×1,6 a velocidade, só em pé e com input para frente. Agachar (segurar C ou Ctrl): ×0,5 e vence a corrida; só levanta com 0,7 m livres acima (`CeilingCheck`). Os multiplicadores e as alturas são `@export` do `PlayerStance`.
- Mouse: 0,15° por pixel e olhar vertical limitado a ±85° (`@export` no `MouseLook`). Usa `screen_relative` para não depender da escala do `SubViewport` (decisão 0009). Só gira com o mouse capturado.

## Sinais
Nenhum.

## Testes
- `test/unit/movement_rules_test.gd`: aceleração, limite de velocidade, diagonal, frenagem, `delta` grande e componente vertical ignorada.
- `test/unit/stance_rules_test.gd`: postura padrão, corrida só andando para frente, agachar vence a corrida, não levanta sem espaço, multiplicador e altura por postura e altura sem ultrapassar o alvo.
- `test/scenes/player_movement_test.gd`: segurar `move_forward` por 1 s leva o jogador para frente numa faixa de 2 a 4,5 m, sem sair do chão; correndo vai mais longe; o pulo sobe e volta ao chão; agachar abaixa os olhos e soltar os restaura.
