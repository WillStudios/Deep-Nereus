extends Node

func _ready() -> void:
	var failures := 0
	Inventory.reset()
	if Inventory.can_craft(&"tanque"):
		failures += 1
	Inventory.add(&"ferro", 5)
	Inventory.add(&"cobre", 1)
	Inventory.add(&"cristal", 2)
	if Inventory.can_craft(&"traje"):
		failures += 1
	if not Inventory.craft(&"tanque") or Inventory.oxygen_capacity() != 150.0:
		failures += 1
	if not Inventory.craft(&"traje") or Inventory.depth_rating() != 85.0:
		failures += 1
	if Inventory.craft(&"traje") or Inventory.count(&"ferro") != 0:
		failures += 1
	if Inventory.consume(&"ferro", -1):
		failures += 1
	Inventory.reset()
	print("FALHAS_PROGRESSAO: ", failures)
	get_tree().quit(1 if failures > 0 else 0)
