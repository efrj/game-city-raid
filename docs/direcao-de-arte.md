# Direção de arte

O alvo é o visual de console da era 32 bits: PS1, 32X e Saturn. Pouca cor, perspectiva afim, vértice encaixado no pixel, silhueta de cidade e um jato desenhado com poucos blocos. Não há textura importada, modelo 3D nem imagem gerada. Tudo sai de código.

## Resolução e cor

O mundo é desenhado num canvas de 320×240. A página estica esse canvas com `image-rendering: pixelated`, dentro de um bisel 4:3. Depois da estrada e dos sprites, um dither ordenado (matriz Bayer 4×4, viés `(bayer − 7,5) × 1,7`) soma um pouco de ruído e cada canal é truncado com `& 0xF8`. Isso deixa 5 bits por canal, 15 bits no pixel, que é o tipo de posterização da época. O HUD, o briefing e as outras telas são desenhados depois da quantização, para o texto continuar nítido.

Linhas de varredura e um vinheta CSS cobrem a tela. Quem pede menos movimento no sistema (`prefers-reduced-motion`) não vê as linhas de varredura, e o tremor de impacto também fica desligado.

A câmera de perseguição usa segmentos no estilo das estradas pseudo-3D clássicas: cada faixa é um trapézio, do horizonte para o primeiro plano. Prédios mostram a face interna e uma borda de telhado. Depois vêm calçada, asfalto, guia e a linha tracejada do centro. Depois da última barricada a linha central usa a cor de sol da fase, marcando a reta de chegada. Os vértices passam por `Math.round`.

## O que cada fase pinta

As cores estão no objeto `pal` de cada estágio em `js/logic.js`. O céu é um degradê de 8 faixas de `skyTop` até `skyHor`. O sol é um disco na posição `sunAt` (x, y, raio), também ditherizado. `stars: true` liga um campo de estrelas nas fases 5, 8 e 10. A silhueta usa `buildA`, `buildB` e `roof`, com altura `bhL` / `bhR` proporcional a `skyline`. Janelas usam `win` e `win2`. A guia usa `edge`. O asfalto alterna `roadA` e `roadB`.

| Fase | Céu | Horizonte | Guia | Notas |
| --- | --- | --- | --- | --- |
| 1 DOCKS | `#1c2a4e` | `#e88858` | `#e0b25a` | Amanhecer, skyline 2600 |
| 2 MERCADO | `#3e86c8` | `#f0d0a0` | `#d07038` | Dia, terracota, skyline 3400 |
| 3 FUNDIÇÃO | `#3a342e` | `#c47848` | `#c86830` | Névoa, skyline 4600 |
| 4 CIDADE VELHA | `#241430` | `#c45a78` | `#e07858` | Entardecer, skyline 3800 |
| 5 NEON | `#080c1c` | `#1a2868` | `#ff3d8a` | Noite, estrelas, janela `#3de0ff`, skyline 5200 |
| 6 TORRES | `#1a2848` | `#f0a060` | `#f0c060` | Torres, skyline 9200 |
| 7 EXPRESSA | `#2a68b8` | `#c0dcf4` | `#f0d060` | Meio-dia, concreto, skyline 3000 |
| 8 VIELAS | `#07140c` | `#143028` | `#c6ff4a` | Noite verde, estrelas, skyline 3600 |
| 9 CIVICO | `#6888b0` | `#f2efe6` | `#c43030` | Pedra clara, skyline 7400 |
| 10 CIDADELA | `#10080c` | `#401018` | `#ffb040` | Brasa, estrelas, skyline 8600 |

A névoa mistura a cor do chão e dos prédios na direção de `skyHor`. Não existe uma cor de névoa separada.

## Sprites

Os desenhos são strings de caracteres, uma cor por dígito. O jato do jogador tem 19×9 pixels de arte, desenhados em escala 2, com motores laranja. No voo ele fica na base da tela. No título ele sobe para y = 142, acima da faixa de texto que começa em y = 176, para não cobrir “ESPAÇO PARA COMEÇAR”.

Helicóptero, carro, drone, jato inimigo, tanque e entulho têm 11 pixels de largura. O helicóptero troca dois quadros de rotor. O carro blindado (vida máxima ≥ 3) usa uma paleta mais escura. A escala na pista é `halfPx` projetado, limitada entre 1 e 5, para o sprite não virar um borrão quando está perto.

A barricada é uma viga amarela e preta entre duas torres. Cada ponto de vida que falta vira uma rachadura. Destruída, ficam os tocos. Se a viga tem mais de 50 pixels de largura, a palavra PARE é desenhada nela.

`checkArt()` roda na carga e recusa uma fileira com o comprimento errado. O erro aparece numa faixa no topo do canvas.

## Texto

`js/font.js` tem glifos 5×7. O bit 0x10 é o pixel da esquerda. Há A–Z, 0–9, espaço e `. , ! ? - / : +`, mais Á À Â Ã É Ê Í Ó Ô Õ Ú Ç. `drawText` põe o texto em maiúsculas. Cada glifo ocupa 6 pixels de avanço na escala 1. Uma sombra de um pixel acompanha o texto, salvo quando o chamador desliga.

O teste de glifos percorre `City.UI`, os nomes, os subtítulos e as dicas das fases, e também `0123456789+:PARE`.

## Página

Fora do canvas, a página é uma mesa escura com um bisel de plástico quente, um LED verde e o rótulo CITY RAID. Abaixo, o manual de voo em duas colunas (uma coluna quando a janela tem menos de 720 px). A fonte da página é Courier New. O canvas continua sendo a única superfície do jogo.

## Áudio

`js/audio.js` usa um oscilador quadrado filtrado para o motor. A nota sobe com a velocidade. Tiros, explosões, queda, reabastecimento, tanque baixo, vida extra, fase concluída e vitória são rajadas curtas de quadrado ou de ruído. Com a música ligada, o motor fica mais baixo para a trilha ocupar a frente.

`js/music.js` toca as trilhas. São peças originais no jeito de um jogo de voo do Super Nintendo: metais em onda quadrada com um leve deslize de afinação, um segundo oscilador desafinado, baixo em galope ou em pulso, caixa e chimbal feitos de ruído, e um eco de colcheia sincronizado com o andamento. Nada é arquivo de áudio e nada é citação de trilha da Nintendo.

| Trecho | Andamento | Clima |
| --- | --- | --- |
| Abertura | 148 | Marcha em dó maior, oito compassos |
| 1 Docks | 132 | Patrulha aberta, lá menor |
| 2 Mercado | 158 | Dia claro, sol maior, ritmo saltado |
| 3 Fundição | 124 | Pesada, ré menor, bumbo espaçado |
| 4 Cidade Velha | 118 | Entardecer, fá sustenido menor |
| 5 Neon | 166 | Arpejo em semicolcheias, mi menor |
| 6 Torres | 150 | Metais largos, si bemol maior |
| 7 Expressa | 176 | Corrida, lá maior, baixo em oitavas |
| 8 Vielas | 142 | Sincopada, dó menor |
| 9 Cívico | 128 | Ritmo pontuado, mi bemol maior |
| 10 Cidadela | 160 | Ostinato frígio em mi |
| Vitória | 136 | Fanfarra em dó |
| Fim de jogo | 80 | Dois compassos graves |

A abertura toca no título. Cada fase, inclusive o briefing, usa a faixa daquele distrito. A pausa segura a música no ponto em que parou. Vitória e fim de jogo trocam de faixa. O navegador só deixa o som começar depois de uma tecla, um clique ou um botão do controle. M corta música, motor e efeitos, e grava `cityraid.mute`.
