# Deep:Nereus — contexto curto

Godot 4.8, GDScript, Forward+, exploração submarina em primeira pessoa. Visual cartoon contrastado com atmosfera oceânica, inspirado em Dredge e Subnautica. Meta atual é um protótipo jogável com exploração e progressão envolventes.

## Onde mexer
- `scenes/main.tscn`, `player.tscn`, `capsula.tscn` são as cenas principais.
- `scripts/world_populator.gd` distribui recursos e criaturas. `visual_reef.gd` cria algas e corais. `reef_creature.gd`, `animated_reef_fish.gd`, `predator_angler.gd` e `titan_monster.gd` controlam a fauna.
- `scripts/ocean_atmosphere.gd`, `shaders/` e `assets/mapa/deep_terreno.gdshader` cuidam de água, luz e terreno.
- `scripts/` também contém jogador, escotilha, inventário e progressão. `ASSET_CREDITS.md` registra licenças.
- `tests/verificacao_deep_completo.tscn` reúne testes. Última execução passou 54/54.

## Atenção
- Na RX 570, MSAA 3D produziu blocos pretos no Vulkan. FXAA está ativado e foi verificado visualmente.
- Evite enviar ao contexto arquivos `.obj`, `.glb`, texturas e o conteúdo integral de `.tscn` grandes. O terreno e a colisão contêm linhas enormes. Busque nós ou trechos específicos.
- Execute a cena principal com F5. E interage, C fabrica na cápsula, Tab abre inventário, N alterna dia/noite.
