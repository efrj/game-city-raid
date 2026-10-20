# Testes

A suíte de regras é `test/logic.test.js`. A das trilhas é `test/music.test.js`. As duas usam o teste embutido do Node. Na pasta do jogo:

```
node --test --test-timeout 180000 test/logic.test.js test/music.test.js
```

`test/music.test.js` confere as 13 faixas: abertura, fases 0 a 9, vitória e fim de jogo. Cada uma fecha o compasso, tem melodia, baixo e bateria.

A suíte de regras tem 9 testes. Na última execução junto com a das trilhas, os 10 passaram. A duração foi cerca de 0,2 s de relógio. O limite de 180000 existe porque o piloto automático mede o tempo em passos simulados de 1/60 s, e o Node conta esse orçamento em milissegundos de parede se um teste travar de verdade. O piloto em si terminou em cerca de 130 ms.

| Teste | O que prova |
| --- | --- |
| every drawn character has a glyph | Todo caractere de interface, nome, subtítulo e dica tem glifo |
| ten stages build inside the avenue | 10 fases, contagem de segmentos e barricadas, sprites dentro da pista, corredor do entulho ≥ 0,3, distância de 7 segmentos até cada barricada, tanques completos, entulho no máximo um abaixo do pedido, sem NaN, e o mesmo mapa na segunda geração |
| projection keeps the pinned frame | Centro em x = 160; câmera à direita desloca a estrada para a esquerda |
| view shifts the avenue left when the jet moves right | `playerX` 0,8 move o meio da pista para a esquerda, e há segmentos desenhados |
| steer right increases playerX on the opening straight | 30 passos com direita deixam `playerX` acima de 0,4 ainda em `play` |
| leaving the avenue crashes and spends a life | Com a invulnerabilidade em zero, `playerX` 3 cai, sobram 2 vidas e a causa é `wall` |
| fuel burns, a tanker refills, and shots open a barricade | O tanque desce em 90 quadros, um caminhão sobe o combustível em mais de 0,3 a partir de 0,2, e a barricada da fase 5 perde vida sob tiro |
| a cleared barricade ends the phase | Barricadas já abertas e o nariz depois da última levam a `clear`, com bônus |
| an autopilot clears all ten districts | Um bot chega a `win` com mais de 10000 pontos |

## Piloto automático

O bot olha ameaças a cerca de 1200 unidades, escolhe a faixa mais limpa entre 9 amostras, procura tanque se o combustível está abaixo de 0,48 e o tanque está mais perto que a ameaça, atira sempre e não acelera além do cruzeiro. Se a posição não mudar por 300 passos de voo, o teste desiste.

Na execução desta entrega ele não caiu. O registro é a pontuação no instante em que cada fase entra em `play`:

| Fase | Pontos | Vidas | Tempo (s) |
| --- | --- | --- | --- |
| 1 | 0 | 3 | 0,0 |
| 2 | 2680 | 3 | 59,9 |
| 3 | 6800 | 3 | 118,5 |
| 4 | 12980 | 3 | 177,5 |
| 5 | 21160 | 4 | 235,2 |
| 6 | 31900 | 4 | 292,0 |
| 7 | 41820 | 4 | 344,3 |
| 8 | 53320 | 5 | 392,9 |
| 9 | 68090 | 5 | 447,3 |
| 10 | 84770 | 6 | 502,8 |

Esse piloto joga melhor que uma pessoa distraída: desvia cedo e não erra o tanque. Uma pessoa que saia da avenida ou ignore o combustível ainda cai. Os números de fase foram deixados como estão porque o bot só prova que as 10 fases têm caminho, não que sejam triviais no controle humano.

O modo final foi `win`. A pontuação exata no quadro da vitória não é impressa pelo teste. Ele só exige que passe de 10000, o que a entrada na fase 10 já cumpre.

## Capturas

O Chrome headless abriu `index.html` por `file://`, com `--virtual-time-budget=2500` e uma janela de 1100 px de largura. Foram lidas as imagens de:

- título, janela alta o bastante para o manual de voo aparecer por inteiro;
- briefing da fase 4 (`?demo=1&fase=4&brief=1`);
- briefing da fase 10 (`?demo=1&fase=10&brief=1`);
- voo da fase 1 no segmento 80 (`?demo=1&fase=1&z=80`).

No título, o jato fica no meio da avenida e o texto “10 FASES”, “ESPAÇO PARA COMEÇAR” e “1 A 9 E 0 ESCOLHEM A FASE” fica na faixa de baixo, sem sobreposição. Os briefings mostram o nome, o distrito, as duas dicas e os três comandos dentro do painel. O voo dos docks mostra a avenida ao amanhecer, o HUD com PONTOS, FASE 01 DE 10, três vidas, a barra de combustível cheia e o nome DOCKS. Os acentos do texto bitmap aparecem, inclusive o Ç de COMEÇAR.

A linha “ESPAÇO PARA DECOLAR” do briefing pisca. A captura pode pegar o quadro apagado. O restante do painel permanece.

O log do Chrome headless no macOS cita falha de CVDisplayLink, allocator e sandbox. As imagens foram gravadas mesmo assim. Esse ruído é do navegador sem tela, não do jogo.

## O que não foi exercido

Não houve uma sessão de cliques num navegador interativo: ninguém segurou as setas, pausou com P nem passou da fase 1 até a 10 com as mãos. O controle de gamepad não entra na suíte de Node. O som não foi ouvido nesta verificação. Não há binário nativo para inspecionar; a compatibilidade entre macOS, Windows e Linux é a da página e dos três atalhos que só pedem ao sistema para abrir `index.html`.
