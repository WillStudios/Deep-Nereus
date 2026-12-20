class_name Biome
extends RefCounted
## Zonas (biomas) de Deep: Nereus, definidas pela posição X no mapa.
## Recife Raso  : x < -6   (corais, laminárias, tartarugas)
## Jardim de Cristais : -6 <= x < 52 (cristais, relva luminosa, águas-vivas)
## Abismo de Nereus   : x >= 52 (tubos abissais, orbes, predadores)

enum Id { RECIFE, CRISTAIS, ABISSO }

const EDGE_RECIFE := -6.0
const EDGE_CRISTAIS := 52.0

const IDS := [&"recife", &"cristais", &"abisso"]
const NAMES := ["Recife Raso", "Jardim de Cristais", "Abismo de Nereus"]
const TINTS := [Color(0.10, 0.50, 0.52), Color(0.16, 0.34, 0.60), Color(0.12, 0.06, 0.26)]


static func at(x: float, _z: float = 0.0) -> int:
	if x < EDGE_RECIFE:
		return Id.RECIFE
	if x < EDGE_CRISTAIS:
		return Id.CRISTAIS
	return Id.ABISSO


static func id_of(biome: int) -> StringName:
	return IDS[clampi(biome, 0, IDS.size() - 1)]


static func name_of(biome: int) -> String:
	return NAMES[clampi(biome, 0, NAMES.size() - 1)]


static func tint_of(biome: int) -> Color:
	return TINTS[clampi(biome, 0, TINTS.size() - 1)]
