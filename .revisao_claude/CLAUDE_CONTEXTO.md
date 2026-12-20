# Deep:Nereus — contexto curto

Godot 4.8, GDScript, Forward+, exploração submarina em primeira pessoa. Visual cartoon contrastado com atmosfera oceânica, inspirado em Dredge e Subnautica. Meta atual é um protótipo jogável com exploração e progressão envolventes.

## Onde mexer
- `scenes/main.tscn`, `player.tscn`, `capsula.tscn` são as cenas principais.
- `scripts/world_populator.gd` distribui recursos e criaturas e instancia os sistemas abaixo. `visual_reef.gd` cria algas e corais do recife. `reef_creature.gd`, `animated_reef_fish.gd`, `predator_angler.gd` e `titan_monster.gd` controlam a fauna original.
- **Biomas** (`biome.gd`, por X): Recife Raso (x<-6), Jardim de Cristais (-6..52), Abismo de Nereus (x>=52). `biome_flora.gd` + `shaders/flora_bio.gdshader` geram laminária gigante, relva luminosa, cristais, tubos abissais e orbes em MultiMesh. `ocean_atmosphere.gd` tinge a névoa por bioma.
- **Fauna esqueletal CC0** (`skeletal_fauna.gd`, Quaternius): manta, golfinho (salta), tubarão, baleia e cardumes. Escaneável com E (1 Dado Biológico por espécie). Oculta e pausa longe da câmera. Volumes físicos compostos acompanham os ossos e bloqueiam o jogador; o movimento usa varredura de colisão.
- **Exploração** (`exploration_manager.gd`): avisa novas zonas, cria 9 caches EDEN (`supply_cache.gd`) e a fauna. Diário no `Inventory` (zonas, espécies, caches) salvo no checkpoint e mostrado no HUD (Tab).
- **Progressão** (`inventory.gd` RECIPES): tanque → traje → farol; propulsor (+25% nado), sonar (feixe e seta para caches), casco abissal (150 m). Novos itens: Pérola Abissal, Dado Biológico.
- **Desempenho** (`perf_manager.gd`): máx. 14 luzes omni ativas, alcance de visibilidade em props, criaturas distantes a 1/3 da taxa, plantas distantes não balançam.
- `ASSET_CREDITS.md` registra licenças.
- Testes: `tests/verificacao_deep_completo.tscn` (54/54) e `tests/teste_exploracao.tscn` (31/31, biomas, flora, fauna, caches, progressão, desempenho). Teste físico adicional: `tests/teste_colisao_fauna.tscn` (7 espécies). Rodar com `godot --headless res://tests/<cena>.tscn`.

## Atenção
- Na RX 570, MSAA 3D produziu blocos pretos no Vulkan. FXAA está ativado e foi verificado visualmente.
- Evite enviar ao contexto arquivos `.obj`, `.glb`, `.fbx`, texturas e o conteúdo integral de `.tscn` grandes. O terreno e a colisão contêm linhas enormes. Busque nós ou trechos específicos.
- Execute a cena principal com F5. E interage/escaneia, C fabrica na cápsula, Tab abre inventário e diário, N alterna dia/noite.
- Não verificado visualmente com Vulkan nesta sessão (sem GPU): confira cores/brilho da flora e a orientação da fauna esqueletal na RX 570.
