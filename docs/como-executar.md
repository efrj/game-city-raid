# Como executar

O jogo é `index.html`. Qualquer navegador atual serve: Chrome, Edge, Firefox ou Safari. Não há binário nativo separado para cada sistema. O navegador desenha, toca o som e lê o teclado, o mouse, o toque e o controle.

JavaScript precisa estar ligado. A página mostra um aviso se estiver desligado.

## macOS

Dê um duplo clique em `jogar-macos.command`. O Terminal pode pedir confirmação na primeira vez; o script só chama `open index.html`.

Ou arraste `index.html` para uma janela do navegador. Ou, na pasta do jogo:

```
open index.html
```

Se o Finder bloquear o `.command` por ele ter sido baixado, use o botão direito, escolha Abrir, e confirme. O comando `chmod +x jogar-macos.command` devolve a permissão de execução se ela se perder.

## Windows

Dê um duplo clique em `jogar-windows.bat`. Ele abre `index.html` com o programa associado a páginas HTML.

Também vale um duplo clique direto em `index.html`.

O arquivo `.bat` usa fins de linha CRLF, que o Prompt de Comando espera.

## Linux

No terminal, a partir da pasta do jogo:

```
chmod +x jogar-linux.sh
./jogar-linux.sh
```

O script usa `xdg-open`. Se esse comando não existir, abra `index.html` pelo gerenciador de arquivos ou com o navegador:

```
firefox index.html
```

`google-chrome` e `chromium` aceitam o mesmo caminho.

## Som e gravação local

O navegador só deixa o áudio começar depois de um toque de tecla, um clique ou um botão do controle. A tecla M alterna o mudo. A preferência fica em `localStorage` na chave `cityraid.mute`. O recorde fica em `cityraid.best`. Os dois valores são por origem: abrir por `file://` e abrir por um servidor HTTP são origens diferentes, cada uma com o seu recorde.

## Endereço de demonstração

Para uma captura ou um teste visual, a página aceita uma query:

| Query | Efeito |
| --- | --- |
| `?demo=1&fase=1&z=80` | Entra na fase 1, já em voo, no segmento 80 |
| `?demo=1&fase=4&brief=1` | Mostra o briefing da fase 4, sem decolar |
| `?demo=1&fase=10&brief=1` | Briefing da fase 10 |

`fase` vai de 1 a 10. `z` é o índice do segmento (cada um tem 200 unidades). Sem `brief`, a invulnerabilidade de largada é zerada para a câmera mostrar o jogo de imediato. Esses parâmetros são de desenvolvimento. O jogador usa o título e as teclas 1–9 e 0.
