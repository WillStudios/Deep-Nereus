# DEEP — Todas as etapas restantes (pra Antigravity executar e Claude revisar)

Regras: uma etapa por vez, testar no Godot, explicar teste em 2 passos e parar. Animações por código com Tweens suaves. Nada atravessando nada. Estilo cartoon assustador: dia azul claro e colorido com sol refletindo na água; noite/fundo terror com lua gigante, mar agitado, fog e olhos brilhando. Luz Forward+ no máximo (SSAO, SSIL, SSR, SDFGI, glow HDR, fog volumétrico, ACES). Modelos: pack cartoon (28 modelos) + cápsula grande com interior novo; mapa aleatório inalterado.

## Consertos pendentes
- Cápsula opaca (sem ver interior por fora), entrar e andar dentro (gravidade), sair nadando; zona seca sem água no piso
- Colisões gerais: jogador/criaturas/itens não atravessam terreno, cápsula, destroços, portal, corais, pedras; porta fechada bloqueia

## Etapa 7 — Recursos, coleta e inventário
Ferro/cobre raso-médio, ouro/cristal fundos, amostra orgânica perto de corais; nome ao mirar; E coleta com braço e som; inventário Tab; drops das criaturas (carne, gel, casco, quitina)

## Etapa 8 — Destroços e ruína
Painel/tanque/asa espalhados meio enterrados, luz piscando; portal EDEN (82,-58,18) luz ciano + registro Operação TITÃ

## Etapa 9 — Construção/fabricação
Fabricador na cápsula: tanque maior (2 ferro+1 cobre), nadadeira rápida (2 amostra), lanterna (1 cristal+1 cobre), scanner (1 ouro+1 cristal). Scanner escaneia criaturas/plantas e registra descobertas. Construção de base: módulo e tubo colocáveis no fundo com custo em ferro/cobre, interior seco com oxigênio

## Etapa 10 — Restauração
Área degradada cinzenta perto da cápsula; 3 amostras orgânicas restauram: cor volta, peixes chegam, bioluminescência acende; planta-luminosa e ovo-criatura aparecem na área restaurada

## Etapa 11 — Céu e ciclo
5 min dia / 5 min noite; sol gira em arco completo no céu durante o dia com luz/cor mudando; lua gigante faz o mesmo arco à noite, mar agitado, correnteza, bioluminescência forte; nuvens macias; atalho de teste pra noite

## Etapa 12 — Polimento final
Sons (ambiente, bolhas, coleta, porta, monstro distante), neve marinha, vinheta de oxigênio, tela inicial DEEP + Jogar, menu de pausa, salvar inventário/posição, teste do loop completo: nascer, sair, coletar, fabricar, descer, restaurar, voltar antes do oxigênio acabar

## Para o Claude revisar amanhã
Código das etapas, colisões, performance (meta 60 FPS RX 570), bugs de entrada/saída da cápsula, balanceamento de oxigênio/receitas e se o visual está uniforme cartoon assustador.
