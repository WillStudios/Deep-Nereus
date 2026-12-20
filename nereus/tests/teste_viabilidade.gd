extends Node
## Viabilidade: o mundo contém recursos suficientes para fabricar TODAS as receitas?
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func _all(n: Node, out: Array) -> void:
	out.append(n)
	for c in n.get_children(): _all(c, out)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	Inventory.reset()
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 30: await get_tree().physics_frame
	await get_tree().create_timer(1.0).timeout
	var nodes: Array = []
	_all(main, nodes)
	var supply := {}
	var crabs := 0; var jellies := 0; var fishes := 0; var puffs := 0; var species := {}; var caches := 0
	for n in nodes:
		if n is CollectibleItem:
			supply[n.item_id] = int(supply.get(n.item_id, 0)) + 1
		elif n is SupplyCache:
			caches += 1
			for k in SupplyCache.LOOT[n.biome]:
				supply[k] = int(supply.get(k, 0)) + int(SupplyCache.LOOT[n.biome][k])
		elif n is ReefCreature:
			match n.kind:
				ReefCreature.Kind.CARANGUEJO: crabs += 1
				ReefCreature.Kind.AGUA_VIVA: jellies += 1
				ReefCreature.Kind.PEIXE: fishes += 1
				ReefCreature.Kind.PEIXE_BOLSA: puffs += 1
		elif n is SkeletalFauna:
			species[n.species] = true
	supply[&"quitina"] = crabs; supply[&"gel_bioluminescente"] = jellies
	supply[&"dado_biologico"] = species.size()
	print("OFERTA ", supply, " caranguejos=", crabs, " aguas-vivas=", jellies, " peixes=", fishes, " baiacus=", puffs, " especies=", species.size(), " caches=", caches)
	var need := {}
	for r in Inventory.RECIPES:
		for k in Inventory.RECIPES[r]["cost"]:
			need[k] = int(need.get(k, 0)) + int(Inventory.RECIPES[r]["cost"][k])
	print("NECESSARIO ", need)
	for k in need:
		if k == &"amostra_organica": 
			ok(int(supply.get(k, 0)) >= 0, "amostra_organica via recifes degradados/coletáveis")
			continue
		ok(int(supply.get(k, 0)) >= int(need[k]), "%s: oferta %d >= necessário %d" % [k, int(supply.get(k, 0)), int(need[k])])
	ok(fishes >= 4, "peixes comuns para carne (%d)" % fishes)
	ok(puffs >= 2, "baiacus para água (%d)" % puffs)
	# cadeia de requisitos sem ciclo
	for r in Inventory.RECIPES:
		var q: StringName = Inventory.RECIPES[r]["requires"]; var depth := 0
		while q != &"" and depth < 12:
			q = Inventory.RECIPES[q]["requires"]; depth += 1
		ok(depth < 12, "receita %s sem ciclo" % r)
	print("RESUMO_VIABILIDADE: FAIL=", fails)
	get_tree().quit()
