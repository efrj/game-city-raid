# Como jogar

O jato voa para a frente sozinho. O jogador desvia, acelera, freia e atira. O objetivo de cada fase é destruir todas as barricadas e cruzar a última. Depois da décima, a cidade está livre.

## Controles

| Ação | Teclado | Mouse ou toque | Controle padrão |
| --- | --- | --- | --- |
| Desviar à esquerda / direita | Setas ou A / D | Terço esquerdo / direito da tela, segurando | Analógico horizontal ou D-pad |
| Acelerar / frear | Seta para cima ou W / seta para baixo ou S | — | Analógico para cima, gatilho direito / analógico para baixo, gatilho esquerdo |
| Atirar | Espaço, Z ou K, segurando para rajada | Segurar o clique durante o voo | Botão principal (botão 0) |
| Confirmar título, briefing, fim e vitória | Espaço, Enter, Z ou K | Clique na tela | Botão principal ou Start |
| Pausar | P ou Esc | — | Start durante o voo, a queda ou a pausa |
| Tela cheia | F, ou o botão TELA CHEIA | O mesmo botão, acima da tela | — |
| Som | M | — | — |
| Treino de fase, só no título | 1 a 9, e 0 para a fase 10 | — | — |

No título, um clique começa a fase 1. As teclas 1–9 e 0 começam aquela fase do zero: pontuação 0 e 3 vidas. A aba do navegador em segundo plano pausa o voo.

A abertura tem uma música, e cada distrito tem a sua, também durante o briefing. A pausa segura a faixa. M corta a música junto com o resto do som. O navegador só libera o áudio depois do primeiro toque de tecla, clique ou botão.

F, ou o botão TELA CHEIA no topo do aparelho, põe só a tela do jogo em tela cheia, no maior 4:3 que cabe no monitor. F de novo volta à janela. Esc também sai da tela cheia e, nesse caso, não pausa. Fora da tela cheia, Esc pausa. Para pausar sem sair da tela cheia, use P ou Start.

O manual impresso debaixo da tela repete o essencial.

## O que derruba o jato

| Causa | Texto na tela |
| --- | --- |
| Combustível em zero | SEM COMBUSTÍVEL |
| O nariz sai do asfalto | FORA DA AVENIDA |
| Cruzar uma barricada que ainda tem pontos de vida | BARRICADA INTACTA |
| Encostar em helicóptero, carro, drone, jato ou entulho | COLISÃO |

Cada queda custa uma vida. Com vidas restantes, o jato volta ao último posto de controle, no centro da avenida, na velocidade mínima, com invulnerabilidade de 2,4 s. Se a queda foi por combustível, o tanque volta a pelo menos 80%. Nos outros casos, volta a pelo menos 70%. Inimigos sólidos encostados no ponto da queda somem. Com zero vidas, a partida acaba.

Durante a invulnerabilidade (também 1,35 s depois da decolagem) o jato é empurrado de volta para dentro da avenida. O piscar indica esse intervalo. O tanque ainda pode ser reabastecido nesse estado.

Os postos ficam a 16%, 44% e 72% do comprimento da avenida, e só são gravados se não houver barricada viva a menos de 12 segmentos.

## Combustível

O tanque esvazia o tempo todo. A queima da fase é `fuelRate × (0,4 + 0,6 × velocidade / máxima)` por segundo. Acelerar gasta mais. Abaixo de 25% a barra pisca, o texto TANQUE BAIXO aparece e um aviso sonoro toca.

Passar com o nariz sobre um caminhão-tanque enche 50% do tanque, uma vez. O caminhão some. Atirar nele não dá pontos.

## Inimigos

Eles só se movem quando o jato chega perto (cerca de três quartos da distância de desenho).

| Tipo | Tiros | Pontos | Movimento |
| --- | --- | --- | --- |
| Helicóptero | 1 | 150 | Segue a avenida devagar e oscila de lado |
| Carro | 2, ou 3 nas fases 9 e 10 | 120, ou 180 se forem 3 tiros | Anda para a frente, mais lento que o jato, na mesma faixa |
| Drone | 1 | 200 | Atravessa a avenida de um lado ao outro |
| Jato | 1 | 250 | Vem de frente, com deriva lateral leve |
| Entulho | 2 | 40 | Parado, encostado numa das guias, com corredor livre |
| Tanque | — | 0 | Parado, perto do centro |
| Barricada | 3 a 8, conforme a fase | 20 por acerto, 500 ao derrubar | Fecha a avenida inteira |

O acerto de 20 pontos na barricada entra na pontuação e não desenha o número flutuante. Números flutuantes aparecem a partir de 40 pontos.

Há no máximo 16 tiros vivos. A rajada espera 0,14 s entre disparos. Cada tiro alcança 36 segmentos à frente do nariz.

## Barricada e fim de fase

Uma barricada intacta ocupa a largura da avenida. O aviso BARRICADA À FRENTE aparece quando falta menos de 18 segmentos. É preciso esvaziar os pontos de vida antes de chegar nela.

A fase termina quando toda barricada está destruída e o nariz passou 8 segmentos além da última. O bônus é `1000 × número da fase` (1000 na primeira, 10000 na décima). A tela FASE CONCLUÍDA fica 2,6 s e o briefing da fase seguinte abre. Depois da fase 10, a tela é CIDADE LIVRE.

## Vidas e recorde

A partida começa com 3 vidas. Aos 20000 pontos ganha-se uma vida, e depois a cada 30000. O máximo guardado é 9. O HUD desenha um jato pequeno por vida.

O recorde é a maior pontuação ao chegar em FIM DE JOGO ou CIDADE LIVRE. Espaço (ou o equivalente) volta ao título.

## Ritmo de voo

Sem acelerar nem frear, a velocidade busca a de cruzeiro da fase. Há sempre um mínimo e um máximo. A curva da avenida empurra o jato para fora: quanto mais rápido, mais forte. Os primeiros 26 segmentos de cada fase são retos, e a avenida também endireita junto das barricadas e no final.

A página de baixo da tela, o briefing e o HUD estão em português, numa fonte bitmap que inclui Á, Ã, Ç, É, Í, Ó e Õ.
