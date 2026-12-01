# Pesca

## Propósito
Lançar o anzol com um medidor de força, esperar a mordida, fisgar e vencer a puxada (uma sequência de QTEs de roda) para pegar o peixe que a isca atrai.

## Componentes
- `fish/fish_data.gd` (grupo "Fishing"): `level` (nível do peixe, 1 ou mais) e `bite_delay_min/max` (segundos até a mordida). Mackerel é nível 1 e Swordfish, nível 3.
- `fish/bait_data.gd` + `fish/data/{worm,squid}.tres`: `BaitData`, isca que atrai uma espécie. Worm atrai Mackerel e Squid atrai Swordfish.
- `fishing/fishing_attempt.gd`: `FishingAttempt` (`RefCounted`), uma tentativa do medidor de força ao fim.
- `fishing/cast_meter.gd`: `CastMeter` (`RefCounted`), o medidor de força que sobe e desce até ser travado.
- `fishing/cast_rules.gd`: `CastRules`, regras puras do lançamento: velocidade do anzol pela força e multiplicador da espera pela distância.
- `fishing/fishing_hook.tscn` / `fishing_hook.gd`: `FishingHook` (`RigidBody3D`, `top_level`, filho da vara), anzol com boia. Voa com a gravidade do motor, boia na água com mola e arrasto e é preso à vara pela linha.
- `fishing/hook_rules.gd`: `HookRules`, a física pura do anzol: aceleração na água, mola e limite da linha.
- `fishing/fishing_line.gd`: `FishingLine`, a linha visível, uma polilinha desenhada a partir da corda simulada.
- `fishing/rope_simulation.gd`: `RopeSimulation` (`RefCounted`), corda de Verlet presa nas duas pontas, com piso na altura do mar.
- `fishing/fishing_fight.gd`: `FishingFight` (`RefCounted`), a puxada: espera, QTEs em sequência e a regra de acertos e erros.
- `fishing/skill_check.gd`: `SkillCheck` (`RefCounted`), um QTE de roda.
- `fishing/fight_rules.gd`: `FightRules`, a dificuldade da puxada pelo nível do peixe e pelo poder de pesca.
- `fishing/fishing_rod.gd`: `FishingRod`, filho da `Camera3D` do jogador, ligado a `Hands` e `HudEvents` por `@export`.
  - Trata botão esquerdo (abrir o medidor, lançar, fisgar, responder ao QTE), botão direito (recolher ou desistir) e Q (trocar isca, só com a linha fora d'água).
  - Conduz a `FishingAttempt` e mostra `Model` (vara greybox) só com a vara pronta na mão (`is_tool_ready(ROD)`). A `Tip`, filha do `Model`, é a ponta da vara: de lá o anzol sai e a linha parte.
  - Parâmetros do lançamento em `@export` (grupo "Lançamento"): velocidade do medidor, velocidades mínima e máxima do anzol, ângulo, alcance máximo e multiplicador da espera no alcance máximo.
  - Na fisgada, dá a puxadinha (a vara recua 12 cm e volta), emite `look_requested(point)` com a posição do anzol e, a cada QTE resolvido, encurta a linha do anzol.
- `night/water_surface.gd`: `WaterSurface` (`StaticBody3D`, camada `water`, sem máscara), caixa de 2000×0,2×2000 m com o topo na altura do mar (`BoatSway.sea_level`; o nó fica dentro do `OutsideWorld`, que está nessa altura).
- `ui/hud/cast_meter_view.gd`: `CastMeterView`, o trilho do medidor de força no HUD.
- `ui/hud/fight_view.gd`: `FightView`, `Control` do `Hud` que desenha a roda do QTE (anel, zona dourada e marcador branco) e, acima dela, um ponto por QTE (verde acerto, vermelho erro, cinza por vir), lendo o modelo.

## Regras
- Lançar exige a vara pronta na mão (ver `docs/sistemas/maos.md`). Primeiro clique: abre o medidor (`CHARGING`), que sobe e desce a 1,6 trilho/s. Segundo clique: trava a força e lança o anzol (`CASTING`) para onde a câmera olha, no ângulo fixo de 30° acima da horizontal; olhar para cima ou para baixo não muda o arco, só a força (de 6 a 18 m/s, cerca de 6 a 33 m de alcance).
- O anzol é um corpo físico: se bate no barco durante o voo (parede da cabine, amurada), a tentativa é cancelada com "Cast over the water."; se não pousa em 6 s, também.
- Ao pousar, a distância horizontal até a vara, em relação ao alcance máximo (32 m), encurta a espera pela mordida: no alcance máximo a espera cai a 35% do sorteado para a espécie.
- Com a tentativa em andamento (medidor, voo, linha na água ou puxada), `tool_busy` fica ligado: não dá para abrir o diário nem pegar coisas.
- Sacar o revólver (tecla 2) com a linha na água cancela a tentativa: antes da fisgada recolhe a linha, durante a puxada o peixe escapa.
- A isca escolhida define a espécie que morde. As iscas ficam em `baits` (`@export` na vara), e a atual aparece no HUD.
- Pescado, o peixe vai para as mãos (modo `CARRYING`) depois de a vara liberar `tool_busy`.
- Mensagens no HUD: "Click again to cast.", "Waiting for a bite...", "Something's biting! Click to hook it.", "You caught a X!" e "It got away...". As de resultado somem em 2,5 s. A fisgada não mostra mensagem: a vara recua e a câmera gira.
- Tentativa:
  - `CHARGING`: o medidor sobe e desce. O botão direito desiste sem custo.
  - `CASTING`: o anzol está no ar; cliques são ignorados.
  - `WAITING`: o peixe morde depois de um tempo sorteado no intervalo da espécie (Mackerel 2–5 s, Swordfish 4–8 s) vezes o multiplicador da distância.
  - `BITING`: o jogador tem 1,2 s (`HOOK_WINDOW_SECONDS`) para fisgar com um clique. Se perder, o peixe escapa.
  - Clicar na espera só recolhe a linha (`CANCELLED`).
  - `REELING`: roda a puxada (`FishingFight`). Desistir agora faz o peixe escapar.
  - Fins possíveis: `CAUGHT`, `ESCAPED` e `CANCELLED`.
- Fisgada: a vara recua, a câmera gira em 0,5 s até olhar para o anzol (`MouseLook.turn_towards`; o mouse é ignorado só durante o giro e depois volta a ser livre) e o jogador pode andar. Não há mensagem na tela.
- Puxada (`FishingFight`): o jogador não faz nada até surgir um QTE.
  - Quantidade de QTEs: 2 + nível do peixe (Mackerel 3, Swordfish 5).
  - Entre um QTE e outro há uma espera sorteada: de 1,2 s a 3,5 s no nível 1, com o máximo caindo 0,25 s por nível até 2 s.
  - A roda (`SkillCheck`): o marcador dá uma volta a 0,7 volta/s no nível 1 (+0,12 por nível) e o jogador clica quando ele está sobre a zona. A zona mede 0,2 volta no nível 1, encolhe 0,025 por nível (mínimo 0,08) e é multiplicada pelo poder de pesca (o valor que as cartas e os upgrades aumentam). Ela nunca começa nos primeiros 30% da volta. Clicar fora da zona ou deixar a volta acabar é um erro; clicar sem QTE na tela não faz nada.
  - Regra de vitória e derrota: o jogador tem acertos e erros. Se os erros passarem os acertos em qualquer momento, o peixe escapa. Resolvidos todos os QTEs sem isso, o peixe é pescado. Consequência: errar o primeiro QTE sempre perde o peixe; erros depois dele são perdoados enquanto os acertos acumulados os cobrem.
  - Cada QTE resolvido encurta a linha do anzol até 2,5 m, e ele vem na direção da vara.
- Anzol (`FishingHook`): `STOWED` (guardado, invisível), `FLYING` e `FLOATING`.
  - Na água, a aceleração extra de `HookRules.water_acceleration` o leva a 3 cm de profundidade com uma mola (60 1/s²), arrasto horizontal de 3,5 e vertical de 9; na mordida, a profundidade pedida sobe 12 cm. A superfície vem de um raio na camada `water`, então acompanha as ondas e o balanço.
  - A linha tem comprimento máximo: ao pousar, 1,1 × a distância. Além dele, o anzol é puxado por uma mola (40 1/s²) e perde a velocidade que o afasta da vara.
  - A linha visível (`FishingLine`) é a `RopeSimulation` de 20 pontos entre a `Tip` e o anzol, 2% mais longa que a distância, com gravidade 6 m/s², e nunca desce abaixo da superfície do mar.

## Sinais
- `FishingAttempt.state_changed(state)` → `FishingRod._on_attempt_state_changed`: anzol, medidor, mensagens, puxada e peixe para as mãos.
- `FishingHook.landed(distance)` → `FishingRod._on_hook_landed`; `FishingHook.hit_obstacle` e `lost` → `FishingRod._on_hook_lost`.
- `FishingFight.check_finished(hit)` → `FishingRod._on_fight_check_finished`: encurta a linha.
- `FishingRod.look_requested(point)` → `Player._head.turn_towards` (`MouseLook`): a câmera gira até o anzol.
- `Hands.changed` → `FishingRod._on_hands_changed`: mostra ou esconde a vara e cancela a tentativa quando a vara sai da mão.
- Pelo canal `HudEvents`: `bait_changed`, `hint_requested`, `cast_meter_started(meter)`, `cast_meter_finished`, `fight_started(fight)` e `fight_finished`.

## Testes
- `test/unit/fishing_attempt_test.gd`: o medidor sobe, o clique trava a força e lança, sem mordida com o anzol no ar, a mordida segue o tempo da espécie, lançar longe morde antes, fisgar abre a puxada, perder a janela faz escapar, clicar na espera recolhe, cancelar em qualquer etapa antes da puxada recolhe, desistir puxando faz escapar, acertar todos os QTEs pesca, errar o primeiro perde o peixe, clicar entre QTEs não faz nada e cada mudança é anunciada.
- `test/unit/skill_check_test.gd`, `fight_rules_test.gd` e `fishing_fight_test.gd`: a roda (acerto, erro, tempo, zona longe do começo), a dificuldade por nível e a regra de que os erros nunca passam os acertos.
- `test/unit/cast_meter_test.gd`, `cast_rules_test.gd`, `hook_rules_test.gd` e `rope_simulation_test.gd`: as regras puras do lançamento, do anzol e da corda.
- `test/scenes/fishing_hook_test.gd`: o anzol voa, pousa, boia, afunda na mordida, é segurado pela linha esticada, bate na parede e é guardado.
- `test/scenes/fishing_cast_test.gd`: dois cliques lançam o anzol sobre a amurada até o mar, e o botão direito no medidor libera as mãos.
- `test/scenes/fishing_reel_test.gd`: ao fisgar com o olhar desviado, a câmera volta a olhar para o anzol, a puxada começa no HUD e o botão direito desiste e libera tudo.
- Para validar jogando: a sensação do lançamento e da corda, o ritmo e a dificuldade dos QTEs, a puxadinha e o giro da câmera, e a roda no HUD (não há captura de tela dela ainda).
