# Deep:Nereus — contexto curto

Godot 4.8, GDScript, Forward+, exploração submarina em primeira pessoa. Visual cartoon contrastado com atmosfera oceânica, inspirado em Dredge e Subnautica. Meta atual é um protótipo jogável com exploração e progressão envolventes.

## Onde mexer
- `scenes/main.tscn`, `player.tscn`, `capsula.tscn` são as cenas principais.
- `scripts/world_populator.gd` distribui recursos e criaturas e instancia os sistemas abaixo. `visual_reef.gd` cria algas e corais do recife. `reef_creature.gd`, `animated_reef_fish.gd`, `predator_angler.gd` e `titan_monster.gd` controlam a fauna original.
- **Biomas** (`biome.gd`, por X): Recife Raso (x<-6), Jardim de Cristais (-6..52), Abismo de Nereus (x>=52). `biome_flora.gd` + `shaders/flora_bio.gdshader` geram laminária gigante, relva luminosa, cristais, tubos abissais e orbes em MultiMesh. `ocean_atmosphere.gd` tinge a névoa por bioma.
- **Fauna esqueletal CC0** (`skeletal_fauna.gd`, Quaternius): manta, golfinho (salta), tubarão, baleia e cardumes. Escaneável com E (1 Dado Biológico por espécie). Oculta e pausa longe da câmera.
- **Exploração** (`exploration_manager.gd`): avisa novas zonas, cria 9 caches EDEN (`supply_cache.gd`) e a fauna. Diário no `Inventory` (zonas, espécies, caches) salvo no checkpoint e mostrado no HUD (Tab).
- **Progressão** (`inventory.gd` RECIPES): tanque → traje → farol; propulsor (+25% nado), sonar (feixe e seta para caches), casco abissal (150 m). Novos itens: Pérola Abissal, Dado Biológico.
- **Desempenho** (`perf_manager.gd`): máx. 14 luzes omni ativas, alcance de visibilidade em props, criaturas distantes a 1/3 da taxa, plantas distantes não balançam.
- `ASSET_CREDITS.md` registra licenças.
- Testes: `tests/verificacao_deep_completo.tscn` (54/54) e `tests/teste_exploracao.tscn` (31/31, biomas, flora, fauna, caches, progressão, desempenho). Rodar com `godot --headless res://tests/<cena>.tscn`.

## Atenção
- Na RX 570, MSAA 3D produziu blocos pretos no Vulkan. FXAA está ativado e foi verificado visualmente.
- Evite enviar ao contexto arquivos `.obj`, `.glb`, `.fbx`, texturas e o conteúdo integral de `.tscn` grandes. O terreno e a colisão contêm linhas enormes. Busque nós ou trechos específicos.
- Execute a cena principal com F5. E interage/escaneia, C fabrica na cápsula, Tab abre inventário e diário, N alterna dia/noite.
- Não verificado visualmente com Vulkan nesta sessão (sem GPU): confira cores/brilho da flora e a orientação da fauna esqueletal na RX 570.

## Sobrevivência e monstros (sessão 3)
- `survival.gd` (filho do Jogador): fome, sede, calor, vida, bateria da lanterna (F), comer (G), pressão (`pressure_atm`, `oxygen_drain`), efeitos de oxigênio baixo (<25% escurece+abafa, <10% pisca+coração), desmaio (perde metade dos itens). `equipment_models.gd`: tanque (tier 1–3), lanterna e peixe-bolsa procedurais.
- Oxigênio inicia em 20 s; tanques I/II/III somam +30/+60/+120 s. Trajes `traje_termico` e `traje_reforcado` reduzem frio. Cozinha em `Inventory.COOKING`.
- `jumpscare.gd` + `shaders/jumpscare.gdshader`: Titã (raio 21 m) e Peixe-Lanterna matam com jumpscare.
- Testes novos: `teste_sobrevivencia`, `teste_jumpscare`.

## Mapa e gráficos (sessão 4)
- `landmarks.gd` + `shaders/rocha_triplanar.gdshader`: arcos de pedra, agulhas, colunas de basalto, fumarolas (aquecem o jogador via `Landmarks.heat_sources`) e cogumelos gigantes. Colisão só convexa. Gerados por `ExplorationManager._spawn_landmarks` (um frame depois do mundo).
- `audio_layers.gd`: respiração com bolhas, nado, splash, drone de pressão, baleia, ronco. `tela_post.gdshader` agora amostra a tela (aberração cromática, refração). Câmera com DOF distante e projetor na lanterna.
- Malhas procedurais: winding do Godot é horário; use `cull_disabled` ou confira normais para não ficar invertido.
- Teste novo: `teste_marcos`.

## Sessão 5 — execução e varredura de problemas
- `tests/bot_jogador.tscn`: bot que nada por 10 waypoints nos 3 biomas com lanterna (NaN, queda no terreno, travamento, vazamento de nós). Atenção: o `HatchController` tem a própria flag `inside_capsule`; ao teleportar o jogador para fora da cápsula em testes, zere as DUAS.
- Correção: `Player.respawn_after_death()` agora chama `Survival.restore_after_respawn()` (fome/sede>=35, calor>=60, vida 60) — vale para desmaio e jumpscare, evitando morrer em loop.

## Sessão 6 — viabilidade e animações
- `tests/teste_viabilidade`: oferta do mundo (minérios, caches, caranguejos, águas-vivas, espécies) >= custo de todas as receitas.
- `ReefCreature._animate_body`: peixe (cauda por velocidade, pitch, banking), baiacu infla perto, tartaruga rema, caranguejo corre de lado e ergue garras, água-viva inclina. Player: lean lateral e bob/surge da câmera por braçada. Titã: respiração e pitch.
- `tests/teste_animacoes`. ReefCreature agora acha o jogador subindo pelos ancestrais.
