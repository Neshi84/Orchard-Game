class_name OrchardOrder
extends RefCounted

var title: String
var needs: Dictionary[StringName, int]
var quantity := 0
var bonus: int
var reward: int
var special: bool

func _init(name: String, requirements: Dictionary[StringName, int], extra: int, rare := false) -> void:
	title = name
	needs = requirements
	for count in needs.values():
		quantity += count
	bonus = extra
	special = rare
	reward = 0 if special else quantity + bonus

static func offers() -> Array[OrchardOrder]:
	var kinds := [&"apple", &"plum", &"pear"]
	kinds.shuffle()
	# Each larger order covers the smaller one, so it never needs less work
	# even when the player has stock left over from a previous delivery.
	var quick := randi_range(2, 4)
	var first := randi_range(maxi(quick, 3), 5)
	var fair: Dictionary[StringName, int] = {}
	var total := 0
	for kind in kinds:
		fair[kind] = randi_range(5, 6)
		total += fair[kind]
	return [
		OrchardOrder.new("Quick Sale", {kinds[0]: quick}, 0),
		OrchardOrder.new("Town Market", {kinds[0]: first, kinds[1]: 8 - first}, 2),
		OrchardOrder.new("Harvest Fair", fair, ceili(total * 0.5)),
	]

func packed(stock: Dictionary[StringName, int]) -> int:
	var count := 0
	for kind in needs:
		count += mini(stock.get(kind, 0), needs[kind])
	return count
