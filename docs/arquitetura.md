# Arquitetura

Dois módulos dividem o trabalho. `js/logic.js` simula e projeta. `js/game.js` desenha, lê o controle e chama a simulação a 60 passos por segundo. O teste em Node importa só `logic.js` e `font.js`, então a regra do jogo pode ser verificada sem canvas.

## Sistema de coordenadas

O comentário no topo de `js/logic.js` é o contrato. O teste `projection keeps the pinned frame` prende o sinal.

- `+z` é para a frente. A câmera está em `z = run.pos`. O nariz do jato está em `pos + PLAYER_Z` (`PLAYER_Z = 840`).
- `playerX > 0` é o lado direito da avenida. Direita no teclado aumenta `playerX`.
- Na tela, um `playerX` maior empurra a estrada para a esquerda. As guias estão em `playerX = ±segment.width`.
- Na tela, x cresce para a direita e y cresce para baixo. A resolução interna é 320×240.

A projeção de um ponto de mundo `(wx, wy, wz)` com a câmera em `(camX, camY, camZ)` é:

```
cz = wz - camZ
scale = CAM_DEPTH / cz
sx = W/2 + scale * (wx - camX) * W/2
sy = H/2 - scale * (wy - camY) * H/2
sw = scale * roadWorldW * W/2
```

`CAM_DEPTH = 0,84`, `CAM_H = 1000`, `ROAD_W = 2000`. `ROAD_W` é a largura de mundo da faixa quando a meia-largura vale 1: um `playerX` de 1 desloca a estrada exatamente meia largura de referência. Se `cz < 10`, o ponto não é desenhado. A câmera horizontal usada na estrada é `playerX * ROAD_W`, com a curva acumulada segmento a segmento.

O teste confirma dois fatos: o centro do mundo cai em x = 160, e uma câmera deslocada +2000 (para a direita no mundo) produz um x de tela menor.

## Constantes da simulação

| Nome | Valor | Papel |
| --- | --- | --- |
| `SEG` | 200 | Comprimento de um segmento |
| `DRAW` | 100 | Segmentos desenhados à frente |
| `PLAYER_HALF` | 0,09 | Meia-largura do jato em unidades de `playerX` |
| `SHOT_COOLDOWN` | 0,14 s | Intervalo da rajada |
| `SHOT_EXTRA` | 3400 | Velocidade do tiro somada à do jato |
| `SHOT_RANGE` | 36 segmentos | Alcance |
| `SHOT_MAX` | 16 | Tiros vivos |
| `FUEL_GAIN` | 0,5 | Recarga de um tanque |

O passo de `City.step` recusa `dt` acima de 0,05 s. O loop do navegador acumula o tempo real e consome passos de 1/60, no máximo 5 por quadro, para um travamento não simular um salto enorme.

Direção: `playerX` muda em `(1,55 + 0,75 × velocidade/máxima) × entrada × dt`. A curva empurra no sentido oposto: `playerX -= curve × (velocidade/máxima) × 0,11 × dt`. `playerX` fica limitado a ±2,2. Acelerar soma `thrust × dt`, frear tira `brake × dt`, e soltar os dois aproxima a velocidade de cruzeiro. `thrust` é `(máxima − mínima) / 1,5` e `brake` é `(máxima − mínima) / 1,05`, por segundo.

## Estados

`City.createRun(índice)` zera pontuação, põe 3 vidas e `nextLife` em 20000, e carrega a fase em modo `brief`.

| Modo | Quem muda | O que acontece |
| --- | --- | --- |
| `brief` | `engage` | Painel da fase. A simulação espera. |
| `play` | `step` | Voo. |
| `crash` | 1,15 s depois, `respawn` ou `over` | Texto da causa. |
| `clear` | 2,6 s depois, próxima fase ou `win` | Bônus na tela. |
| `over` | — | Fim de jogo. |
| `win` | — | As 10 fases caíram. |

A página ainda tem `atTitle` e `paused`, que ficam fora da simulação. O título usa uma corrida decorativa da fase 1, com a câmera andando e voltando, sem ler colisão.

## Mundo

`buildPhase` cria os segmentos, smooth das curvas, larguras, alturas e silhuetas, marca as barricadas e então coloca tanques, entulho, helicópteros, carros, drones e jatos, nessa ordem. A posição lateral do entulho deixa um corredor. Tanques ficam perto do centro. O restante sorteia uma faixa dentro da avenida.

Cada sprite guarda `z`, `x` (na mesma unidade de `playerX`), meia-largura, vida, pontos e velocidades. `vz` positivo acompanha o sentido da avenida. O jato inimigo tem `vz` negativo e por isso vem de frente. Helicópteros, drones e jatos quicam nas guias quando `speedX` não é zero. Carros e entulho não andam de lado. Um sprite atrás da câmera por 2 segmentos deixa de existir.

A colisão com sprite usa a sobreposição do nariz em z e `|playerX − x| < PLAYER_HALF + hw`. Tanque reabastece. O resto, fora da invulnerabilidade, é queda.

A barricada é testada por varredura: o nariz anterior está antes de `gate.z` e o nariz novo (mais 16 unidades) já alcançou a viga. Assim um passo rápido não atravessa o bloqueio sem colidir.

## API pública de `City`

`SEG`, `ROAD_W`, `CAM_H`, `CAM_DEPTH`, `DRAW`, `PLAYER_Z`, `PLAYER_HALF`, `STAGES`, `UI`, `KINDS`, `createRun`, `loadPhase`, `engage`, `step`, `view`, `project`, `buildPhase`, `segmentAt`, `stageOf`.

`step(run, input, dt)` recebe `{ x, accel, fire }` nos intervalos −1…1, −1…1 e booleano. Devolve eventos: `shot`, `spark`, `explode`, `score`, `life`, `crash`, `fuel`, `clear`. O jogo traduz isso em som, clarão e números.

`view(run, 320, 240)` devolve os quads da estrada, os sprites, tiros e barricadas já em pixels, o horizonte e a fase. O desenho ordena os objetos do mais longe para o mais perto.

## Entrada e persistência

`game.js` junta teclado, ponteiro e o primeiro gamepad. O Start do controle (botão 9) e o botão 0 disparam uma borda: só o quadro em que o botão desce conta. Isso impede a pausa de ligar e desligar no mesmo aperto.

`localStorage` guarda `cityraid.best` e `cityraid.mute`. Se o armazenamento estiver bloqueado, o jogo segue sem recorde e sem memória do mudo.

`js/music.js` compila as partituras na carga e o loop chama `Sfx.score` uma vez por quadro. O relógio da música é o `currentTime` do WebAudio, com agenda de 0,2 s, não o quadro do jogo. A identificação é `title`, `p0`…`p9`, `win` ou `over`. A pausa não avança o compasso.

## O que fica de fora de propósito

Não há mapa salvo, conta de jogador, rede nem editor. A fase de treino escolhida no título começa uma partida nova naquele distrito. Não há continuação no meio de uma fase depois de fechar a aba.
