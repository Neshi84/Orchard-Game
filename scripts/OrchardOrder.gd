class_name OrchardOrder
extends RefCounted

enum Customer { ROSIE, TRADER, FESTIVAL, ENGINEER, BOTANIST }
const PEOPLE := [
	["Grandma Rosie", "Just a few for my neighbors.", "Bless you, dear!"],
	["Otto the Trader", "Two varieties for my stall!", "Sold out by lunch!"],
	["Mayor Marigold", "A feast for the whole town!", "The fair is a hit!"],
	["Professor Cog", "Bottles for my workshop!", "A workshop reward!"],
	["Fern the Botanist", "I’ll trade you a rare sapling.", "Plant it somewhere sunny!"]
]
const ATLAS = preload("res://assets/orchard_customers.png")
const FRUITS := [&"apple", &"plum", &"pear"]

var title: String
var needs: Dictionary[StringName, int]
var quantity := 0
var bonus: int
var reward: int
var special: bool
var customer: int
var welcome := 0

func _init(name: String, requirements: Dictionary[StringName, int], extra: int, rare := false, buyer := 0) -> void:
	title = name
	needs = requirements
	for count in needs.values():
		quantity += count
	bonus = extra
	special = rare
	reward = 0 if special else quantity + bonus
	customer = Customer.ENGINEER if special else buyer

static func portrait(index: int) -> AtlasTexture:
	var image := AtlasTexture.new()
	image.atlas = ATLAS
	var cell := ATLAS.get_size() / Vector2(3, 2)
	image.region = Rect2(Vector2(index % 3, floori(index / 3.0)) * cell, cell)
	image.filter_clip = true
	return image

static func offers(stock := {}, deliveries := 0) -> Array[OrchardOrder]:
	var kinds := FRUITS.duplicate()
	kinds.shuffle()
	# Rosie takes a surplus. The second customer always offers another outlet.
	kinds.sort_custom(func(a, b): return stock.get(a, 0) > stock.get(b, 0))
	var quick := OrchardOrder.new("Quick Sale", {kinds[0]: randi_range(2, 4)}, 0)
	if deliveries == 0:
		quick.welcome = maxi(0, 5 - quick.reward)
		quick.reward += quick.welcome
	var market: OrchardOrder
	if deliveries % 2 == 0:
		var first := randi_range(3, 5)
		market = OrchardOrder.new("Town Market", {kinds[1]: first, kinds[2]: 8 - first}, 2, false, Customer.TRADER)
	else:
		market = OrchardOrder.new("Seed Exchange", {kinds[1]: randi_range(6, 8)}, 0, false, Customer.BOTANIST)
	var fair: Dictionary[StringName, int] = {}
	var total := 0
	for kind in kinds:
		fair[kind] = randi_range(5, 6)
		total += fair[kind]
	return [quick, market, OrchardOrder.new("Harvest Fair", fair, ceili(total * 0.5), false, Customer.FESTIVAL)]

func perk() -> String:
	if special:
		return "Rivet part or attachment"
	if welcome:
		return "Includes %d welcome gold" % welcome
	match customer:
		Customer.BOTANIST: return "+ Sunburst apple sapling"
		Customer.FESTIVAL: return "+1 festival star"
		Customer.TRADER: return "Includes %d bonus gold" % bonus
	return "Single variety"

func packed(stock: Dictionary[StringName, int]) -> int:
	var count := 0
	for kind in needs:
		count += mini(stock.get(kind, 0), needs[kind])
	return count

func ship(stock: Dictionary[StringName, int]) -> bool:
	if packed(stock) != quantity:
		return false
	for kind in needs:
		stock[kind] -= needs[kind]
	return true

func snapshot() -> Dictionary:
	return {"title": title, "needs": needs, "bonus": bonus, "customer": customer, "welcome": welcome}

static func restore(data: Dictionary) -> OrchardOrder:
	var requirements: Dictionary[StringName, int] = {}
	requirements.assign(data.needs)
	var order := OrchardOrder.new(data.title, requirements, data.bonus, false, data.customer)
	order.welcome = data.welcome
	order.reward += order.welcome
	return order
