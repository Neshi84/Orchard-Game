extends SceneTree

## Rebuild the rotating wheel with the original lighting and tooth overlap.
## Run from the project root with a graphics driver and reimport the output.
## godot --path . --script tools/BakeClockwork.gd
const Pieces = preload("res://scripts/robots/DomeParts.gd")
const INK := Color("#371408")
const OUTPUT := "res://assets/clockwork_wheel.png"

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Use a graphics driver to bake the wheel.")
		quit(1)
		return
	var target := SubViewport.new()
	target.size = Vector2i(Pieces.WHEEL_CELL) * Pieces.WHEEL_GRID
	target.transparent_bg = true
	target.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(target)
	var canvas := Node2D.new()
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	canvas.draw.connect(_draw_sheet.bind(canvas))
	target.add_child(canvas)
	await RenderingServer.frame_post_draw
	var image := target.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	# The viewport blends onto transparent black. PNG sprites use straight alpha.
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.a > 0.0 and pixel.a < 1.0:
				image.set_pixel(x,y,Color(pixel.r/pixel.a, pixel.g/pixel.a, pixel.b/pixel.a, pixel.a))
	var result := image.save_png(OUTPUT)
	print(OUTPUT, " ", image.get_size(), " ", error_string(result))
	quit(result)

func _draw_sheet(canvas: Node2D) -> void:
	for y in Pieces.WHEEL_GRID.y:
		for x in Pieces.WHEEL_GRID.x:
			var frame := y * Pieces.WHEEL_GRID.x + x
			var offset := (Vector2(x,y) + Vector2.ONE * 0.5) * Pieces.WHEEL_CELL
			var pose := Transform2D(0, Vector2.ONE * Pieces.WHEEL_SCALE, 0,
				offset - Pieces.WHEEL_CENTER * Pieces.WHEEL_SCALE)
			_wheel(canvas, pose, TAU * frame / Pieces.WHEEL_GRID.x / Pieces.WHEEL_GRID.y)

func _wheel(canvas: Node2D, pose: Transform2D, angle: float) -> void:
	var center := Vector2(298,88)
	# Project the top into the horizontal plane and extrude the front edges.
	# Their highlights depend on the face normal, not on the wheel's angle.
	var plane := Transform2D(0,Vector2(1,0.32),0,center)
	var spin := plane * Transform2D(angle,Vector2.ZERO) * plane.affine_inverse()
	var rim: PackedVector2Array = spin * Pieces.outlines.wheel
	var depth := Vector2(0,18)
	canvas.draw_set_transform_matrix(pose)
	for i in rim.size():
		canvas.draw_line(rim[i],rim[(i+1)%rim.size()],INK,11,true)
		canvas.draw_circle(rim[i],5.5,INK,true,-1,true)
	# Paint the nearest sides last where the teeth overlap in projection.
	var edges := []
	for i in rim.size():
		if rim[i].x > rim[(i+1)%rim.size()].x + 0.01:
			edges.append(i)
	edges.sort_custom(func(a, b):
		return rim[a].y + rim[(a+1)%rim.size()].y < rim[b].y + rim[(b+1)%rim.size()].y
	)
	for i: int in edges:
		var start := rim[i]
		var end := rim[(i+1) % rim.size()]
		var side := PackedVector2Array([start, end, end+depth, start+depth, start])
		for j in range(1,4):
			canvas.draw_line(side[j],side[j+1],INK,10,true)
			canvas.draw_circle(side[j],5,INK,true,-1,true)
		var shade := (start-end).normalized()
		var fill := Color("#9b4b07").lerp(Color("#ffb337"), 0.52+0.48*shade.y)
		canvas.draw_primitive(side.slice(0,4), PackedColorArray([
			fill,fill.lightened(0.12),fill,fill.darkened(0.22)]), PackedVector2Array())
		canvas.draw_line(end,end+depth,Color("#ffba48"),2.6,true)
	Pieces.draw(canvas, "wheel", pose * spin)
	Pieces.oval(canvas, center,Vector2(56,15),pose)
