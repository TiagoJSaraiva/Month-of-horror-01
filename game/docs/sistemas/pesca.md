# Pesca

## Propósito
Lançar o anzol com um medidor de força, esperar a mordida, fisgar e vencer o minijogo para pegar o peixe que a isca atrai.

## Componentes
- `fish/fish_data.gd` (grupo "Fishing"): `bite_delay_min/max` (segundos até a mordida), `swim_speed` (trilhos por segundo no minijogo) e `direction_changes_per_second`.
- `fish/bait_data.gd` + `fish/data/{worm,squid}.tres`: `BaitData`, isca que atrai uma espécie. Worm atrai Mackerel e Squid atrai Swordfish.
- `fishing/fishing_attempt.gd`: `FishingAttempt` (`RefCounted`), uma tentativa do medidor de força ao fim.
- `fishing/cast_meter.gd`: `CastMeter` (`RefCounted`), o medidor de força que sobe e desce até ser travado.
- `fishing/cast_rules.gd`: `CastRules`, regras puras do lançamento: velocidade do anzol pela força e multiplicador da espera pela distância.
- `fishing/fishing_hook.tscn` / `fishing_hook.gd`: `FishingHook` (`RigidBody3D`, `top_level`, filho da vara), anzol com boia. Voa com a gravidade do motor, boia na água com mola e arrasto e é preso à vara pela linha.
- `fishing/hook_rules.gd`: `HookRules`, a física pura do anzol: aceleração na água, mola e limite da linha.
- `fishing/fishing_line.gd`: `FishingLine`, a linha visível, uma polilinha desenhada a partir da corda simulada.
- `fishing/rope_simulation.gd`: `RopeSimulation` (`RefCounted`), corda de Verlet presa nas duas pontas, com piso na altura do mar.
- `ui/hud/cast_meter_view.gd`: `CastMeterView`, o trilho do medidor de força no HUD.
- `fishing/fishing_minigame.gd`: `FishingMinigame` (`RefCounted`), regras puras do minijogo.
- `fishing/fishing_rod.gd`: `FishingRod`, filho da `Camera3D` do jogador, ligado a `Hands` e `HudEvents` por `@export`.
  - Trata botão esquerdo (abrir o medidor, lançar, fisgar, puxar segurando), botão direito (recolher ou desistir) e Q (trocar isca, só com a linha fora d'água).
  - Conduz a `FishingAttempt` e mostra `Model` (vara greybox) só com a vara pronta na mão (`is_tool_ready(ROD)`). A `Tip`, filha do `Model`, é a ponta da vara: de lá o anzol sai e a linha parte.
  - Parâmetros do lançamento em `@export` (grupo "Lançamento"): velocidade do medidor, velocidades mínima e máxima do anzol, ângulo, alcance máximo e multiplicador da espera no alcance máximo.
- `night/water_surface.gd`: `WaterSurface` (`StaticBody3D`, camada `water`, sem máscara), caixa de 2000×0,2×2000 m com o topo na altura do mar (`BoatSway.sea_level`; o nó fica dentro do `OutsideWorld`, que está nessa altura).
- `ui/hud/fishing_minigame_view.gd`: `FishingMinigameView`, `Control` do `Hud` que desenha o trilho, a barra, o peixe e a captura lendo o modelo.

## Regras
- Lançar exige a vara pronta na mão (ver `docs/sistemas/maos.md`). Primeiro clique: abre o medidor (`CHARGING`), que sobe e desce a 1,6 trilho/s. Segundo clique: trava a força e lança o anzol (`CASTING`) para onde a câmera olha, no ângulo fixo de 30° acima da horizontal; olhar para cima ou para baixo não muda o arco, só a força (de 6 a 18 m/s, cerca de 6 a 33 m de alcance).
- O anzol é um corpo físico: se bate no barco durante o voo (parede da cabine, amurada), a tentativa é cancelada com "Cast over the water."; se não pousa em 6 s, também.
- Ao pousar, a distância horizontal até a vara, em relação ao alcance máximo (32 m), encurta a espera pela mordida: no alcance máximo a espera cai a 35% do sorteado para a espécie.
- Com a tentativa em andamento (medidor, voo ou linha na água), `tool_busy` fica ligado: não dá para abrir o diário nem pegar coisas.
- Sacar o revólver (tecla 2) com a linha na água cancela a tentativa: antes da fisgada recolhe a linha, durante o minijogo o peixe escapa.
- A isca escolhida define a espécie que morde. As iscas ficam em `baits` (`@export` na vara), e a atual aparece no HUD.
- Pescado, o peixe vai para as mãos (modo `CARRYING`) depois de a vara liberar `tool_busy`.
- Mensagens no HUD: "Click again to cast.", "Waiting for a bite...", "Something's biting! Click to hook it.", "Hold the mouse button to reel.", "You caught a X!" e "It got away...". As de resultado somem em 2,5 s.
- Tentativa:
  - `CHARGING`: o medidor sobe e desce. O botão direito desiste sem custo.
  - `CASTING`: o anzol está no ar; cliques são ignorados.
  - `WAITING`: o peixe morde depois de um tempo sorteado no intervalo da espécie (Mackerel 2–5 s, Swordfish 4–8 s) vezes o multiplicador da distância.
  - `BITING`: o jogador tem 1,2 s (`HOOK_WINDOW_SECONDS`) para fisgar. Se perder, o peixe escapa.
  - Clicar na espera só recolhe a linha (`CANCELLED`).
  - `REELING`: roda o minijogo. Desistir agora faz o peixe escapar.
  - Fins possíveis: `CAUGHT`, `ESCAPED` e `CANCELLED`.
- Minijogo (posições de 0 = fundo a 1 = topo do trilho):
  - a barra ocupa 25% do trilho. Segurando o botão, ela acelera para cima a 3 trilhos/s²; solto, cai a 2,5 trilhos/s² e para nas pontas;
  - o peixe anda até um destino a `swim_speed` e sorteia um destino novo em média `direction_changes_per_second` vezes por segundo (Mackerel 0,35 e 0,8; Swordfish 0,7 e 1,6);
  - a captura começa em 0,3. Com o peixe dentro da barra, enche 0,3/s × poder de pesca; fora, esvazia 0,2/s. Em 1 o peixe é pescado; em 0, escapa;
  - o poder de pesca (1 por padrão) é o valor que as cartas e os upgrades vão aumentar.

- Anzol (`FishingHook`): `STOWED` (guardado, invisível), `FLYING` e `FLOATING`.
  - Na água, a aceleração extra de `HookRules.water_acceleration` o leva a 3 cm de profundidade com uma mola (60 1/s²), arrasto horizontal de 3,5 e vertical de 9; na mordida, a profundidade pedida sobe 12 cm. A superfície vem de um raio na camada `water`, então acompanha as ondas e o balanço.
  - A linha tem comprimento máximo: ao pousar, 1,1 × a distância. Além dele, o anzol é puxado por uma mola (40 1/s²) e perde a velocidade que o afasta da vara.
  - A linha visível (`FishingLine`) é a `RopeSimulation` de 20 pontos entre a `Tip` e o anzol, 2% mais longa que a distância, com gravidade 6 m/s², e nunca desce abaixo da superfície do mar.

## Sinais
- `FishingAttempt.state_changed(state)` → `FishingRod._on_attempt_state_changed`: anzol, medidor, mensagens, minijogo e peixe para as mãos.
- `FishingHook.landed(distance)` → `FishingRod._on_hook_landed`; `FishingHook.hit_obstacle` e `lost` → `FishingRod._on_hook_lost`.
- `Hands.changed` → `FishingRod._on_hands_changed`: mostra ou esconde a vara e cancela a tentativa quando a vara sai da mão.
- Pelo canal `HudEvents`: `bait_changed`, `hint_requested`, `cast_meter_started(meter)`, `cast_meter_finished`, `minigame_started(minigame)` e `minigame_finished`.

## Testes
- `test/unit/fishing_minigame_test.gd`: peixe dentro da barra é pescado em cerca de 2,3 s; peixe fora escapa em cerca de 1,5 s; poder 2 pesca mais rápido; a barra sobe segurando, fica no trilho e cai ao soltar; nada muda depois do fim.
- `test/unit/fishing_attempt_test.gd`: o medidor sobe, o clique trava a força e lança, sem mordida com o anzol no ar, a mordida segue o tempo da espécie, lançar longe morde antes, fisgar abre o minijogo, perder a janela faz escapar, clicar na espera recolhe, cancelar em qualquer etapa antes da puxada recolhe, desistir puxando faz escapar, vencer o minijogo pesca e cada mudança é anunciada.
- `test/unit/cast_meter_test.gd`, `cast_rules_test.gd`, `hook_rules_test.gd` e `rope_simulation_test.gd`: as regras puras do lançamento, do anzol e da corda.
- `test/scenes/fishing_hook_test.gd`: o anzol voa, pousa, boia, afunda na mordida, é segurado pela linha esticada, bate na parede e é guardado.
- `test/scenes/fishing_cast_test.gd`: dois cliques lançam o anzol sobre a amurada até o mar, e o botão direito no medidor libera as mãos.
- A boia na água, o desenho do minijogo e o peixe nas mãos depois da captura foram conferidos com capturas de tela (lançamento e vitória forçados pelo script de captura).
