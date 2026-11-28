# Balanço do barco

## Propósito
Dar a sensação de estar num barco balançando sem mover o barco na física (decisão 0008).

## Componentes
- `night/boat_sway.gd`: `BoatSway`, script do nó `OutsideWorld` da cena da noite. Gira o próprio nó (o mar e o que mais estiver fora do barco) com o inverso do balanço e aplica a mesma rotação a `Environment.sky_rotation` (o `night/sky_environment.tres`, o mesmo do `Sky3D`).
- `night/sway_rules.gd`: `SwayRules.angles()`, regra pura que devolve os ângulos de arfagem (x) e rolagem (z) para um instante.

## Regras
- Tudo é `@export` no `BoatSway` (grupo "Movimento do barco"). Padrões, que são estimativas a validar jogando: arfagem de 0,8° com período de 6,5 s e rolagem de 1,5° com período de 5 s (o casco tem 5 m de boca, e a regra britânica MGN 503 pede período de rolagem em segundos menor ou igual à boca em metros). Os períodos diferentes evitam um movimento mecânico.
- `sea_level` (-0,6 m) é a altura do mar em relação à origem do barco: o `OutsideWorld` fica nessa altura e gira em torno dela, como o barco girando em torno da linha d'água. O convés está em y = 1, então a borda livre é de 1,6 m. O casco vai de y = -3 a 1 para o fundo não aparecer nas cavas das ondas. A `Night` repassa `sea_level` ao `FishmanSpawner`, para os peixes-homens subirem da água.
- `intensity` multiplica as duas amplitudes: 1 é o balanço normal. A tempestade leva o multiplicador até `storm_intensity` (3) pela intensidade dela (`set_storm_strength`), mudando só a amplitude para o movimento não dar saltos (ver `docs/sistemas/tempestade.md`).
- O balanço é só visual: não empurra o jogador nem os objetos do barco.
- Tudo o que está fora do barco precisa ser filho de `OutsideWorld`, senão não balança junto com o mar.

## Sinais
- `BoatSway.sway_changed(angles)`: o balanço atual (radianos, x = arfagem, z = rolagem), a cada frame.

## Testes
- `test/unit/sway_rules_test.gd`: ângulos dentro da amplitude, intensidade zero deixa tudo parado, cada eixo se repete após o seu período e período não positivo deixa o eixo parado.
- O alinhamento entre o céu e o mar foi conferido visualmente com balanço exagerado (6×), porque não dá para cobrir com teste unitário.
