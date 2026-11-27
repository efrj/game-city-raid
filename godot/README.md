# City Raid — versão Godot

Remake 3D do City Raid em **Godot 4.7** (renderizador Forward+). As regras, as 10 fases e os mapas são os mesmos da versão de navegador: `scripts/sim.gd` é um porte linha a linha de `js/logic.js` e gera exatamente o mesmo mapa a partir da mesma semente.

## Como jogar

- Dê dois cliques em `jogar-macos.command`, ou
- `/Applications/Godot.app/Contents/MacOS/Godot --path godot` a partir da raiz do repositório, ou
- abra a pasta `godot/` no editor do Godot e aperte F5.

| Ação | Teclado | Controle |
| --- | --- | --- |
| Pilotar | Setas / A D | Analógico esquerdo, D-pad |
| Acelerar / frear | Cima / Baixo, W / S | Gatilho direito / esquerdo |
| Atirar | Espaço, Z ou K (segure) | A, RB |
| Escolher fase no título | Setas, ou 1–9 e 0 direto | D-pad |
| Pausa | P ou Esc (Q volta ao título) | Start |
| Som / tela cheia | M / F | — |

Mouse: segurar o clique atira; no terço esquerdo ou direito da tela, também pilota.

## O que mudou no visual

Tudo continua sendo gerado por código, sem modelos ou texturas de terceiros:

- cidade 3D procedural: fachadas com janelas, pele de vidro e brises (shader `building.gdshader`), torres recuadas, letreiros de neon animados, pórticos sobre a avenida e postes com luz real;
- asfalto molhado com poças e reflexos em tempo real (SSR), faixa de neon na guia;
- céu procedural com sol/lua, nuvens e estrelas; névoa volumétrica, bloom, SSAO, tonemapping AgX;
- clima por distrito: cinza na Fundição, chuva na Neon e nas Vielas, brasas na Cidadela;
- jato, helicóptero, blindado, drone, caça, caminhão-tanque e entulho modelados em código;
- explosões com fogo, fumaça, faíscas, destroços, onda de choque e luz; barricadas com campo de energia que racha a cada tiro;
- HUD moderno (fontes Orbitron e Rajdhani, licença OFL em `assets/fonts/`), barra de progresso com barricadas e postos de controle, distância até a barricada;
- pós-processamento: aberração cromática, vinheta, desfoque radial na aceleração e clarão de dano.

As trilhas são as mesmas partituras da versão web, renderizadas offline com síntese mais rica por `tools/render_audio.js` (`node tools/render_audio.js`). Os arquivos ficam em `assets/audio/`.

Pequenas diferenças de jogo: a tela de queda dura 1,6 s (era 1,15 s) e a de fase concluída 3,2 s (era 2,6 s), para dar tempo de ver a explosão e o jato saindo; o acelerador analógico é proporcional.

## Estrutura

```
project.godot
scenes/main.tscn        cena raiz (só o script main.gd)
scripts/stages.gd       fases, inimigos, textos e atmosfera de cada distrito
scripts/sim.gd          simulação (porte de js/logic.js) e piloto automático
scripts/world.gd        avenida, cidade, luzes, barricadas e ambiente
scripts/models.gd       modelos 3D procedurais
scripts/fx.gd           partículas, luzes de impacto, clima
scripts/hud.gd          HUD, título, briefing, pausa, fim de jogo
scripts/audio.gd        música, efeitos e motor
scripts/main.gd         entrada, estados, câmera e ponte simulação → 3D
shaders/                céu, prédios, asfalto, letreiros, escudo, brilho, pós
tests/test_sim.gd       testes da simulação
```

Coordenadas: 1 segmento = 6 m, meia-largura 1,0 = 14 m. A curva do segmento vira rumo (0,0052 rad por unidade), a altura vira relevo (0,02 m por unidade).

## Testes

```
/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot --script res://tests/test_sim.gd
```

Confere o mapa idêntico ao JS, as fases dentro da avenida, a direção, a queda por sair da pista e um piloto automático que vence as 10 fases (mesma pontuação da suíte em Node: 84770 ao entrar na fase 10). Leva uns 5 s.

Captura de tela automática (útil para revisar o visual):

```
Godot --path godot -- --shot=/tmp/x.png --phase=5 --at=6 [--mode=title|brief|play] [--skip=SEGMENTO]
```

Recorde e mudo ficam em `user://cityraid.cfg`.
