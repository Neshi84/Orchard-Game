extends GutTest

const Gear = preload("res://scripts/assembly/RobotGear.gd")


func test_right_arm_replaces_only_the_current_tool() -> void:
	var parts := ["tracks", "bucket", "claw", "twin"]
	assert_eq(Gear.displaced(parts, "vacuum"), "claw")
	assert_eq(Gear.displaced(parts, "shaker"), "claw")
	assert_eq(parts, ["tracks", "bucket", "claw", "twin"], "Preview must leave gear intact")


func test_bucket_and_ground_tools_can_coexist() -> void:
	assert_eq(Gear.displaced(["vacuum", "experimental"], "bucket"), "")
	assert_eq(Gear.displaced(["bucket"], "shaker"), "")


func test_engines_are_mutually_exclusive() -> void:
	assert_eq(Gear.displaced(["tracks", "experimental"], "twin"), "experimental")
	assert_eq(Gear.displaced(["claw", "twin"], "experimental"), "twin")


func test_refitting_the_same_item_displaces_nothing() -> void:
	for item in ["claw", "shaker", "vacuum", "bucket", "twin", "experimental"]:
		assert_eq(Gear.displaced([item], item), "", item)


func test_tracks_use_an_independent_slot() -> void:
	assert_eq(Gear.displaced(["shaker", "bucket", "experimental"], "tracks"), "")
	assert_eq(Gear.displaced(["tracks"], "twin"), "")
