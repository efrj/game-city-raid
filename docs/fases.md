# As 10 fases

Cada fase é um distrito gerado com semente fixa (`4000 + id × 97`, gerador mulberry32). A mesma fase produz a mesma avenida toda vez. Um segmento mede 200 unidades de mundo. A meia-largura é a coordenada `playerX` das guias: 1 é a avenida de referência, e o jato ocupa 0,09 para cada lado do nariz.

A velocidade está em unidades de mundo por segundo: cruzeiro, e entre parênteses o mínimo e o máximo. O consumo é o `fuelRate` da fase, já multiplicado pelo fator de velocidade descrito em [como-jogar.md](como-jogar.md).

Os inimigos são o pedido do distrito. O entulho só entra num segmento de meia-largura pelo menos 0,72 e com um corredor de pelo menos 0,32. Se o mapa não achar vaga, a contagem de entulho pode ficar um abaixo do pedido. Os outros tipos são colocados por inteiro nas fases atuais. Nada é colocado nos 30 primeiros segmentos nem nos 16 últimos, e nada fica a menos de 7 segmentos de uma barricada.

## Rota

| Fase | Nome | Distrito | Segmentos | Barricadas × HP | Meia-largura | Curva | Cruzeiro (mín–máx) | Consumo |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | DOCKS | PORTO ALBA | 1000 | 1 × 3 | 1,08–1,28 | 0,85 | 3200 (1800–4200) | 0,024 |
| 2 | MERCADO | BAIRRO DO MERCADO | 1100 | 1 × 4 | 0,92–1,18 | 1,35 | 3600 (2000–4800) | 0,026 |
| 3 | FUNDIÇÃO | DISTRITO INDUSTRIAL | 1200 | 1 × 4 | 0,86–1,14 | 1,25 | 3900 (2200–5200) | 0,028 |
| 4 | CIDADE VELHA | TELHADOS E BECOS | 1200 | 1 × 5 | 0,74–1,05 | 2,35 | 4000 (2200–5400) | 0,030 |
| 5 | NEON | CORTE DA METRÔ | 1300 | 2 × 4 | 0,76–1,10 | 1,90 | 4400 (2400–6000) | 0,032 |
| 6 | TORRES | EIXO FINANCEIRO | 1300 | 2 × 5 | 0,82–1,16 | 1,55 | 4800 (2600–6600) | 0,034 |
| 7 | EXPRESSA | VIA ELEVADA | 1400 | 2 × 5 | 0,88–1,20 | 1,70 | 5600 (3200–7600) | 0,040 |
| 8 | VIELAS | BAIRRO BAIXO | 1300 | 2 × 6 | 0,64–0,96 | 3,05 | 4600 (2600–6200) | 0,036 |
| 9 | CIVICO | CENTRO ADMINISTRATIVO | 1500 | 3 × 6 | 0,72–1,06 | 2,15 | 5200 (3000–7200) | 0,040 |
| 10 | CIDADELA | NÚCLEO DA CIDADE | 1600 | 3 × 8 | 0,66–1,02 | 2,70 | 6000 (3400–8200) | 0,044 |

Nas fases 9 e 10 os carros são blindados: 3 tiros e 180 pontos. Nas outras, 2 tiros e 120 pontos.

A curva da tabela é a amplitude usada para desenhar a estrada. Junto de cada barricada (8 segmentos) a curva diminui e a meia-largura sobe a pelo menos 1,02. O segmento da barricada em si fica com curva zero e meia-largura de pelo menos 1,06. Os 26 primeiros segmentos são retos, com meia-largura de pelo menos 1,16. Os 10 últimos também são retos, com meia-largura de pelo menos 1,08.

## Tráfego pedido

| Fase | Helicópteros | Carros | Drones | Jatos | Entulho | Tanques |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 10 | 6 | 0 | 0 | 8 | 6 |
| 2 | 12 | 12 | 0 | 0 | 12 | 6 |
| 3 | 14 | 10 | 4 | 0 | 10 | 6 |
| 4 | 10 | 8 | 10 | 0 | 16 | 6 |
| 5 | 12 | 6 | 14 | 4 | 12 | 7 |
| 6 | 8 | 14 | 8 | 8 | 10 | 6 |
| 7 | 6 | 18 | 6 | 10 | 8 | 7 |
| 8 | 14 | 8 | 16 | 6 | 18 | 7 |
| 9 | 12 | 16 | 12 | 12 | 14 | 7 |
| 10 | 16 | 14 | 18 | 16 | 16 | 8 |

## O que o briefing diz

| Fase | Dica |
| --- | --- |
| 1 | FIQUE NA AVENIDA. / PASSE SOBRE O TANQUE PARA ABASTECER. |
| 2 | DESVIE DOS CARROS. / ATIRE ANTES DA BARRICADA. |
| 3 | A NÉVOA ESCONDE O PERIGO. / ACELERE COM CALMA. |
| 4 | RUAS ESTREITAS. / O LIXO BLOQUEIA UM LADO. |
| 5 | DOIS BLOQUEIOS. / DRONES CRUZAM A PISTA. |
| 6 | JATOS VÊM DE FRENTE. / NÃO PARE NO MEIO DA AVENIDA. |
| 7 | VELOCIDADE ALTA QUEIMA O TANQUE. / ABASTEÇA CEDO. |
| 8 | CURVAS FECHADAS EMPURRAM O JATO. / CORRIJA O TEMPO TODO. |
| 9 | BLINDADOS LEVAM MAIS TIROS. / TEM TRÊS BARRICADAS. |
| 10 | A CIDADELA NÃO PERDOA. / DESTRUA OS BLOQUEIOS E SIGA. |

## Clima de cada distrito

O desenho de cada paleta está em [direcao-de-arte.md](direcao-de-arte.md). Em uma linha:

1. Amanhecer no porto, céu azul e horizonte coral.
2. Dia claro, prédios de terracota.
3. Névoa industrial, sol baixo e laranja.
4. Entardecer sobre telhados e becos.
5. Noite de neon, estrelas, guia rosa e janelas ciano. Duas barricadas.
6. Torres no fim da tarde, horizonte muito alto.
7. Via elevada ao meio-dia, concreto e céu aberto. A velocidade máxima é alta e o tanque sofre.
8. Noite tóxica, curvas mais fechadas do jogo, avenida mais estreita, estrelas.
9. Centro administrativo de pedra clara, guia vermelha, três barricadas, carros blindados.
10. Núcleo em brasa, noite, estrelas, três barricadas de 8 tiros, blindados e o tráfego mais denso.

Quando há mais de uma barricada, a última fica perto de 90% do comprimento. As anteriores dividem o trecho.
