# Visão geral

City Raid coloca o jogador num jato que percorre uma avenida. A pista é o “rio” de *River Raid*: sair do asfalto derruba o jato, o combustível acaba com o tempo, inimigos ocupam a faixa e uma barricada de ponta a ponta só abre depois dos tiros. Há 10 fases. Três vidas no começo. O recorde fica no navegador.

## Homenagem

*River Raid* foi lançado em 1982 pela Activision, com design de Carol Shaw. City Raid usa a mesma estrutura de jogo (corredor, combustível, pontes que bloqueiam a passagem, fases em sequência) com tema urbano e visual da era 32 bits. Nenhum código, ROM, mapa ou desenho da Activision entra neste projeto. Sprites, prédios, texto e som são gerados pelo próprio jogo.

## Por que é uma página

O pedido pede macOS, Windows e Linux, 10 fases e um visual de PS1, 32X e Saturn, sem gastar um pipeline pesado de arte ou um motor nativo. Uma página com canvas cumpre isso:

- o mesmo `index.html` abre nos três sistemas;
- scripts clássicos funcionam em `file://`, sem empacotar e sem `npm install`;
- a resolução interna baixa, a quantização de cor e a estrada em segmentos produzem o visual 32 bits sem texturas de disco.

## Árvore

```
index.html              página, moldura e manual de voo
css/style.css           mesa, bisel e tipografia da página
js/font.js              fonte bitmap 5×7, com acentos
js/logic.js             fases, física, colisão e projeção
js/audio.js             motor, tiros e avisos em WebAudio
js/music.js             trilhas da abertura, das fases e dos finais
js/game.js              desenho, HUD, entrada e loop
test/logic.test.js      simulação em Node
jogar-macos.command     abre a página no macOS
jogar-linux.sh          abre a página no Linux
jogar-windows.bat       abre a página no Windows
docs/                   esta documentação
```

A ordem dos scripts na página é `font.js`, `logic.js`, `audio.js`, `music.js`, `game.js`. `logic.js`, `font.js` e `music.js` também exportam `module.exports` para o teste em Node. `audio.js` e `game.js` só rodam no navegador.
