# DEEP — Instruções completas pro Antigravity

Leia este arquivo inteiro antes de mexer no projeto. Execute UMA etapa por vez, teste no Godot, explique como testar em 2 passos e PARE esperando aprovação. Não baixe assets da internet. Não altere o que já funciona. Animações por código com Tweens e curvas suaves (ease in-out), nada robótico.

## Visão do jogo
DEEP: sobrevivência, exploração, pesquisa e restauração ecológica no planeta oceânico Nereus. Protótipo com 3 biomas no mesmo mapa aleatório (260x260m): recife raso, zona de cristais, ruína do Projeto EDEN. Cápsula danificada flutuando em (-75, 0, 0) é a casa do jogador.

## Estética: DREDGE + luz nível Unreal
Referência visual: DREDGE (Steam). Low-poly estilizado pintado à mão, cores chapadas dessaturadas (verde-azulado, cinza-azulado, areia apagada), superfícies lisas sem facetas visíveis, nada de textura realista/fotográfica, nada atravessando nada, estilo uniforme em tudo. Em cima disso, efeitos de luz no nível mais alto que o Godot Forward+ entrega (comparável ao visual de Unreal):

### Renderização (Project Settings)
- Renderer: Forward+ (obrigatório)
- MSAA 3D: 4x; TAA ligado se não borrar; FXAA desligado
- Sombras direcionais: tamanho 8192, filtro soft (PCF soft), blur de sombra ligado
- Sombras posicionais (Omni/Spot): 4096, soft
- SSAO: ligado, qualidade alta, raio 1.2, intensidade 1.4
- SSIL (iluminação indireta em tela): ligado, qualidade média-alta
- SSR (reflexos em tela): ligado, passos 64 — reflexo do sol/lua na água
- SDFGI: ligado para iluminação global suave (rebotes de luz no terreno/cápsula), cascatas cobrindo o mapa
- Glow/bloom: ligado, modo HDR, intensidade 0.8, força 1.1, limiar baixo só para emissivos (bioluminescência, janelas, isca)
- Tonemap: ACES, exposição ajustada por profundidade (ver abaixo)
- Ajuste de cor: saturação 0.78, contraste 1.05, brilho 1.0 — paleta DREDGE
- Vinheta suave + grão de filme leve (shader de tela cheia)
- Fog volumétrico: ligado, densidade ~0.012, cor verde-acinzentada, anisotropia 0.6 (luz atravessando a névoa)
- Fog de profundidade exponencial ~0.028 debaixo d'água, mais fraco na superfície

### Luz por profundidade (coração do visual)
- 0–10m: luz do sol difusa verde-azulada, raios de luz (god rays volumétricos/fake cones aditivos) e cáusticas animadas no chão
- 10–35m: luz cai, fog engrossa, cores somem (vermelho primeiro)
- 35m+: quase preto azulado; só bioluminescência e luzes artificiais iluminam
- Transição contínua conforme a câmera desce (lerp de fog, ambiente, exposição), sem degraus

### Linguagem de luz (cada cor tem dono)
- Roxo-rosa forte = águas-vivas
- Ciano pálido = cristais (translúcidos, núcleo brilhando dentro, pulso lento)
- Luz quente = cápsula, destroços, ruína (tecnologia humana)
- Branco = isca do peixe-lanterna (perigo)
- Cada fonte emissiva tem OmniLight3D própria com alcance curto e pulso suave; sombras só nas luzes importantes (performance)

### Água
- Shader estilizado DREDGE: cor chapada verde-azulada escura, ondas geométricas suaves (Gerstner leve), espuma branca nas bordas (profundidade da cena) onde encosta em terreno/cápsula/pedras, reflexo especular do sol e da lua, transparência maior no raso
- Debaixo d'água: partículas de neve marinha, bolhas do jogador, distorção leve nas bordas da tela

### Céu, dia/noite e lua gigante
- Ciclo de 8 minutos com transições suaves
- Dia: degradê cinza-azulado, nuvens baixas estilizadas (formas chapadas macias, movimento lento, sombras suaves), sol difuso
- Entardecer: laranja apagado, luz longa
- Noite: quase preto, estrelas fracas, LUA GIGANTE bem perto no horizonte ocupando boa parte do céu, luz azul-prateada refletindo no mar
- Maré da lua: à noite ondas bem mais altas/agitadas, cápsula balança forte, mais espuma, correnteza debaixo d'água, bioluminescência mais forte
- Atalho de teste pra pular pra noite

### Performance
- Meta: 60 FPS numa RX 570. Se cair, reduza nesta ordem: SSR, SDFGI cascatas, sombra 8192→4096, SSIL. Nunca corte fog volumétrico nem glow — são a identidade visual.

## Etapas (nesta ordem, uma por vez)
1. Mapa aleatório importado com colisão — FEITO
2. Água e luz base — FEITO
2.5 Cápsula grande (8m) flutuando em (-75,0,0), interior alinhado, moldura + porta com dobradiça, luz quente nas janelas
3. Jogador primeira pessoa: nasce na cápsula, WASD+mouse, nadar na direção da câmera, Espaço sobe, Ctrl desce, Shift acelera com balanço de câmera e bolhas; HUD oxigênio (90s) + profundidade; pernas com nadadeiras visíveis ao olhar pra baixo batendo alternadas; braço com luva balançando ao nadar
4. Animação da porta: E alinha o jogador, braço alcança o volante, gira 2 voltas em 1,2s com rangido, porta abre na dobradiça em 1s com luz vazando, câmera entra, oxigênio enche; E de dentro inverte; trava movimento durante; prompt "E — Entrar/Sair"
5. Criaturas do recife: cardumes de peixes ondulando e fugindo, águas-vivas pulsando com luz roxo-rosa, tartaruga batendo nadadeiras, caranguejo andando de lado; cada uma dropa um item (carne, gel bioluminescente, amostra de casco, quitina)
6. Predador e monstro: peixe-lanterna patrulhando cristais, isca balançando, acelera com boca abrindo se chegar a 8m, desiste na luz rasa; monstro TITÃ de 40m passando ao longe nos bolsões fundos com som grave e sombra enorme, sem atacar
7. Recursos: ferro/cobre no raso-médio, ouro/cristal nos fundos, amostra orgânica perto de corais, espalhados aleatoriamente; E coleta com braço esticando e item voando pra câmera; inventário simples no Tab; nome do item ao mirar
8. Destroços e ruína: painel/tanque/asa espalhados meio enterrados e inclinados, alguns com luz piscando; portal EDEN em (82,-58,18) com luz ciano e registro da Operação TITÃ ao interagir
9. Vegetação e restauração: coral/alga balançando na correnteza; área degradada cinzenta perto da cápsula que restaura com 3 amostras orgânicas (cor volta, peixes chegam, bioluminescência acende)
10. Polimento: sons ambientes, bolhas ao respirar, neve marinha, vinheta de oxigênio acabando, tela inicial DEEP com botão Jogar, teste do loop completo
Visual (pode ir junto das etapas 2.5–3): aplicar toda a seção "Estética" acima.
Céu (depois do visual): ciclo dia/noite completo com lua gigante e maré.

## Regras que não mudam
- Visual uniforme DREDGE, cor natural dessaturada, superfície lisa, nada visivelmente atravessando nada
- Mapa aleatório, sem direção única; destroços espalhados
- Cada criatura dropa algo; metais são coletáveis de verdade
- Uma etapa por vez, testar, parar e esperar aprovação

## ATUALIZAÇÃO DE ESTILO (22:14) — Cartoon assustador
Novo estilo: formas cartoon (redondas, olhos grandes, cores mais vivas no raso) MAS assustador pelo clima: fog pesado, escuridão no fundo, silhuetas enormes, dentes grandes, olhos brilhando no escuro, lua gigante, mar agitado à noite, sons graves. De dia parece jogo fofo; de noite/fundo vira terror. Manter: superfície lisa, nada atravessando nada, luz por profundidade, linguagem de cor da bioluminescência.
Modelos externos permitidos (licença livre, uso comercial): Quaternius (peixes animados, monstros, animais — conferir licença na página do pack), Kenney CC0 (natureza, pedras, props), Mixamo (personagem + animações, download com conta própria). Recolorir tudo pra paleta do DEEP pra manter uniformidade. Nunca usar modelo de outro jogo (Subnautica etc.) nem asset sem licença clara.

## ATUALIZAÇÃO FINAL (23:16) — Melhorar tudo
- Modelos: usar o pack cartoon novo (20 modelos, mapa inalterado). Da internet só peixes pequenos animados (Quaternius Animated Fish/Sea Creatures) e boneco (Kenney Animated Characters / KayKit), sempre recoloridos pra paleta do DEEP. Monstro TITÃ, peixe-lanterna, cápsula e recursos ficam os nossos.
- Estilo: cartoon assustador — dia colorido e fofo, noite/fundo terror (fog, lua gigante, olhos brilhando, mar agitado).
- Luz: nível máximo do Forward+ conforme seção de estética (SSAO, SSIL, SSR, SDFGI, glow HDR, fog volumétrico, ACES, saturação 0.78 de dia).
- Executar etapas pendentes na ordem, uma por vez, testar e parar.
