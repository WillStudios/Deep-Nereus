# ASSET_CREDITS — Deep: Nereus

## Fauna marinha

Os modelos abaixo foram obtidos da biblioteca Mint e publicados sob
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
As malhas são estáticas. O movimento e as colisões são controlados pelo jogo.

- [Peixe-lanterna](https://mint.gg/free-3d-models/anglerfish)
- [Tubarão-duende](https://mint.gg/free-3d-models/goblin-shark)
- [Kraken](https://mint.gg/free-3d-models/kraken-sea-monster)
- [Água-viva](https://mint.gg/free-3d-models/pink-jellyfish)
- [Tartaruga](https://mint.gg/free-3d-models/loggerhead-sea-turtle)
- [Caranguejo](https://mint.gg/free-3d-models/japanese-spider-crab)

Arquivos em `assets/models/marine_cc0/`.

## Peixe de recife animado

- [Reef Fish, tevy](https://tevy.dev/models/reef-fish), [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
- Arquivos em `assets/models/reef_animated_cc0/`, com três níveis de detalhe.
- Inclui texturas de cor, normal e rugosidade e os clipes `swim`, `swim_fast` e `turn_L`.
- A geometria foi descomprimida e desquantizada para importação no Godot. O jogo usa o clipe `swim`, com velocidade variável.
- Os peixes verde-azulados são gerados em `scripts/reef_fish_mesh.gd` e recebem escamas procedurais.

Registro de modelos 3D externos e suas licenças utilizados no projeto **`Deep: Nereus`**.

---

## 1. Nature Kit (GLTF / GLB)
- **Criador:** Kenney (`https://kenney.nl`)
- **Origem:** [Kenney Nature Kit](https://kenney.nl/assets/nature-kit) (`kenney_nature-kit.zip`)
- **Licença:** Creative Commons Zero (CC0 1.0 Universal — Domínio Público)
- **Atribuição necessária:** Nenhuma obrigatória (crédito mantido por boas práticas)
- **Arquivos utilizados** (em `res://assets/models/kenney_nature/`):
  - Rochas e pilares submersos: `rock_largeA/B/C.glb`, `rock_tallA/C/E.glb`, `stone_largeA.glb`, `stone_tallB.glb`
  - Minérios e cristais coletáveis: `rock_smallA.glb`, `rock_smallC.glb`, `rock_smallE.glb`, `stone_tallA.glb`
  - Amostras orgânicas, corais e flora submersa: `mushroom_redTall.glb`, `mushroom_redGroup.glb`, `mushroom_tanGroup.glb`, `plant_bushDetailed.glb`, `flower_purpleB.glb`, `flower_redB.glb`, `crops_bambooStageB.glb`, `plant_flatTall.glb`, `grass_leafsLarge.glb`
  - Ruína-Portal (Operação TITÃ): `statue_ring.glb`, `statue_obelisk.glb`, `statue_columnDamaged.glb`
  - Licença original inclusa: `res://assets/models/kenney_nature/License.txt`

---

## 2. Animated Fish Pack (FBX com Animações)
- **Criador:** Quaternius (`https://quaternius.com`)
- **Origem:** [Quaternius Animated Fish Pack](https://quaternius.com/packs/animatedfish.html) (`Animated_Fish_Pack_by_@Quaternius`)
- **Licença:** Creative Commons Zero (CC0 1.0 Universal — Domínio Público)
- **Atribuição necessária:** Nenhuma obrigatória (crédito mantido por boas práticas)
- **Arquivos utilizados** (em `res://assets/models/quaternius_fish/`):
  - Cardumes e criaturas do recife: `Fish1.fbx`, `Fish2.fbx`, `Fish3.fbx`, `Dolphin.fbx`, `Manta_ray.fbx`
  - Predador abissal: `Shark.fbx`
  - Monstro TITÃ (40 m): `Whale.fbx`
  - Licença original inclusa: `res://assets/models/quaternius_fish/License.txt`
# Mergulhador

O modelo `assets/models/deep_custom/Explorador_Mergulhador_CC0.glb` foi obtido de [Scuba Diver Character, Mint](https://mint.gg/free-3d-models/scuba-diver-character), publicado sob [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

O arquivo contém uma malha estática sem esqueleto ou animações embutidas.


## 2. Fauna esqueletal animada (Quaternius, CC0) — uso atual

Os modelos de `res://assets/models/quaternius_fish/` agora são usados por `scripts/skeletal_fauna.gd`
(clipe `Swim` em loop, velocidade de animação ligada à velocidade real de nado):
- `Manta_ray.fbx` (raia-manta), `Dolphin.fbx` (golfinho, salta fora d'água), `Shark.fbx` (tubarão do abismo),
  `Whale.fbx` (baleia antiga) e `Fish1/2/3.fbx` (cardumes do Jardim de Cristais).

## 3. Conteúdo procedural (sem créditos necessários)

Laminária gigante, relva luminosa, cristais, tubos abissais, orbes e o cache EDEN são gerados em código
(`scripts/biome_flora.gd`, `scripts/supply_cache.gd`, `shaders/flora_bio.gdshader`).
