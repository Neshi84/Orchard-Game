extends Node2D

## Keep the painted cutouts and drawing commands attached to the head. Only
## their poses, tints and the intermittent lightning path change during play.
const Pieces = preload("res://scripts/robots/DomeParts.gd")
const WHEEL = preload("res://assets/clockwork_wheel.png")
const FITTINGS := {
	"clockwork": "case", "signal": "speaker", "tesla": "cell",
	"steam": "grille", "beacon": "stud", "vane": "ear",
}
static var _glow: GradientTexture2D
# Each builder captures only its own moving parts in a function of elapsed time.
var pose: Callable

static func _static_init() -> void:
	_glow = GradientTexture2D.new()
	_glow.gradient = Gradient.new()
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0)])
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)

func _init(style: String) -> void:
	_cut(FITTINGS[style])
	match style:
		"clockwork": pose = _clockwork()
		"signal": pose = _signal_post()
		"tesla": pose = _tesla()
		"steam": pose = _stacks()
		"beacon": pose = _beacon()
		"vane": pose = _vane()

func _cut(key: String) -> Polygon2D:
	var part := Polygon2D.new()
	part.polygon = Pieces.outlines[key]
	part.uv = part.polygon
	part.texture = Pieces.SHEET
	add_child(part)
	return part

func _layer(paint: Callable) -> Node2D:
	var layer := Node2D.new()
	layer.draw.connect(paint.bind(layer))
	add_child(layer)
	return layer

func _oval(center: Vector2, radius: Vector2) -> void:
	_layer(func(canvas: Node2D): Pieces.oval(canvas, center, radius, Transform2D.IDENTITY))

func _halo(color: Color) -> Sprite2D:
	var light := Sprite2D.new()
	light.texture = _glow
	light.modulate = color
	add_child(light)
	return light

func _light(light: Sprite2D, at: Vector2, radius: float, intensity: float) -> void:
	light.position = at
	light.scale = Vector2.ONE * (2.0 * radius / _glow.get_width())
	light.modulate.a = intensity

func _clockwork() -> Callable:
	var well := Polygon2D.new()
	well.polygon = Pieces.outlines.well
	well.color = Color("#411a08")
	add_child(well)
	var large := Vector2(183,317)
	var small := Vector2(225,359)
	var gear := _layer(_teeth.bind(large, 79.0))
	_oval(large, Vector2(42,43))
	var pinion := _layer(_teeth.bind(small, 36.0))
	_oval(small, Vector2(16,16))
	_cut("guard")
	_cut("axle")
	var wheel := Sprite2D.new()
	wheel.name = "Wheel"
	wheel.texture = WHEEL
	wheel.hframes = Pieces.WHEEL_GRID.x
	wheel.vframes = Pieces.WHEEL_GRID.y
	wheel.position = Pieces.WHEEL_CENTER
	wheel.scale = Vector2.ONE / Pieces.WHEEL_SCALE
	add_child(wheel)
	var frames := wheel.hframes * wheel.vframes
	return func(phase: float):
		var angle := phase * 0.88
		gear.transform = Pieces.pivot(large, angle)
		pinion.transform = Pieces.pivot(small, -angle * 2)
		wheel.frame = roundi(phase * 1.14 / TAU * frames) % frames

# Sample the opposite teeth in the quadrants hidden behind the small gear and guard.
func _teeth(canvas: Node2D, hub: Vector2, radius: float) -> void:
	for quadrant in 4:
		var points := PackedVector2Array([hub])
		var coords := PackedVector2Array([hub / Pieces.SHEET.get_size()])
		for j in 13:
			var offset := Vector2.from_angle((quadrant+j/12.0) * PI/2) * radius
			points.append(hub+offset)
			coords.append((hub-offset if quadrant == 0 else hub+offset) / Pieces.SHEET.get_size())
		canvas.draw_colored_polygon(points, Color.WHITE, coords, Pieces.SHEET)

func _signal_post() -> Callable:
	var glow := _halo(Color(1,0.65,0.10))
	var rings: Array[Node2D] = []
	var mast: Node2D
	# Each ring passes behind the antenna, then back across its front.
	for front in [false, true]:
		if front:
			mast = _cut("post")
		for i in 2:
			rings.append(_ring(i, front))
	var bulb := _halo(Color(1,0.94,0.26))
	return func(phase: float):
		var time := phase * 3.9
		var post := Pieces.pivot(Vector2(761,212), 0.035 * sin(time))
		var tip := post * Vector2(789,57)
		var power := 0.5 + 0.5 * cos(time)
		mast.transform = post
		_light(glow, tip, 79 + 21 * power, 0.18 * power)
		_light(bulb, tip, 40, 0.27 * power)
		for i in 2:
			var travel := 3.4 * sin(time - i * 0.8)
			var slide := post * Transform2D(0, Vector2(-0.16 * travel, travel))
			rings[i].transform = slide
			rings[i + 2].transform = slide

func _ring(i: int, front: bool) -> Polygon2D:
	var center := Vector2(778,114) if i == 0 else Vector2(767,161)
	var extent := Vector2(59,20) if i == 0 else Vector2(74,23)
	var points := PackedVector2Array()
	for j in 50:
		var inner := j >= 25
		var t := (49-j if inner else j)/24.0
		var angle: float = t * PI + (0 if front else PI)
		var radius := extent - (Vector2(17,13) if inner else Vector2.ZERO)
		points.append(center + (Vector2.from_angle(angle)*radius).rotated(0.112))
	var ring := Polygon2D.new()
	ring.polygon = points
	ring.uv = points
	ring.texture = Pieces.SHEET
	add_child(ring)
	return ring

const TIPS := [Vector2(1135,126), Vector2(1407,123)]
const ARC := [Vector2(0,0),Vector2(34,-34),Vector2(48,-64),Vector2(65,-58),
	Vector2(82,-59),Vector2(108,-32),Vector2(137,-46),Vector2(158,-81),
	Vector2(184,-64),Vector2(218,-69),Vector2(229,-42),Vector2(256,-24),Vector2(272,0)]
const BANDS := [[34,Color(0.10,0.53,1,0.10)],[23,Color(0.14,0.64,1,0.26)],
	[17,Color(0.30,0.83,1,0.7)],[9,Color.WHITE]]
var _flicker := -1.0

func _tesla() -> Callable:
	_cut("far_cell")
	var cells := [_halo(Color(0.07,0.74,1)), _halo(Color(0.07,0.74,1))]
	_cut("left_pole")
	_cut("right_pole")
	var sparks: Array[Sprite2D] = []
	for i in ARC.size():
		sparks.append(_halo(Color(0.12,0.62,1)))
	var lines: Array[Line2D] = []
	for band in BANDS:
		var line := Line2D.new()
		line.default_color = band[1]
		line.antialiased = true
		add_child(line)
		lines.append(line)
	for tip in TIPS:
		sparks.append(_halo(Color(0.08,0.66,1)))
		_oval(tip,Vector2(26,25))
	return func(phase: float):
		var intensity := 0.23 + 0.08 * sin(phase * 9)
		_light(cells[0], Vector2(1104,314), 87, intensity)
		_light(cells[1], Vector2(1457,315), 87, intensity)
		# The arc changes shape at 10 Hz. Its glow still pulses every frame.
		var flicker := floorf(phase * 10.0)
		if _flicker != flicker:
			_flicker = flicker
			var arc := PackedVector2Array()
			for i in ARC.size():
				var t: float = ARC[i].x / 272.0
				var point: Vector2 = TIPS[0].lerp(TIPS[1], t)
				var noise := sin(flicker*9.7+i*17.7)*sin(PI*t)*sin(flicker*1.1)
				point += Vector2(6*noise, ARC[i].y+12*noise)
				arc.append(point)
				_light(sparks[i], point, 85, 0.32)
			for line in lines:
				line.points = arc
		var pulse := 0.86 + 0.12 * cos(phase * 30)
		for i in ARC.size():
			sparks[i].modulate.a = 0.32 * pulse
		for i in lines.size():
			lines[i].width = BANDS[i][0] * pulse
		for i in 2:
			_light(sparks[ARC.size()+i], TIPS[i], 86, 0.38 * pulse)

func _stacks() -> Callable:
	var clouds: Array[Node2D] = []
	var wisps: Array[Node2D] = []
	for left in [false,true]:
		_cut("left_stack" if left else "right_stack")
		for puff in 5:
			clouds.append(_layer(_cloud))
			wisps.append(_layer(_wisp))
	return func(phase: float):
		for i in clouds.size():
			var left := i >= 5
			var puff := i % 5
			var vent := Vector2(141,595) if left else Vector2(295,581)
			var d := -1.0 if left else 1.0
			var t := fposmod(phase*0.75 + puff/5.0 + 0.13*d,1)
			var drift := Vector2((44+32*d)*t - 13*sin(t*TAU), -85*t-5)
			drift.x += t * sin(phase*4 + d + puff) * 10
			var at := vent + drift
			var opacity := smoothstep(0,0.15,t)*(1-smoothstep(0.71,1,t))
			var radius := (9+19*t) * (1.0 + 0.15*sin(phase*2 + puff))
			clouds[i].position = at
			clouds[i].scale = Vector2.ONE * radius / 20
			clouds[i].modulate.a = opacity
			wisps[i].position = at + Vector2(13,-4)
			wisps[i].scale = clouds[i].scale
			wisps[i].modulate.a = opacity

func _cloud(canvas: Node2D) -> void:
	canvas.draw_texture_rect(_glow, Rect2(-50,-50,100,100), false, Color(1,0.85,0.71,0.32))
	canvas.draw_circle(Vector2.ZERO, 20, Color(1,0.92,0.85,0.91), true,-1,true)

func _wisp(canvas: Node2D) -> void:
	canvas.draw_circle(Vector2.ZERO, 15.8, Color(1,0.95,0.89,0.93), true,-1,true)

func _beacon() -> Callable:
	var center := Vector2(758,611)
	var glow := _halo(Color(1,0.71,0.07))
	var bulb := _halo(Color(1,1,0.67))
	var lamps: Array[Sprite2D] = []
	var rays: Array[Node2D] = []
	for side in [-1,1]:
		lamps.append(_halo(Color(1,0.68,0.13)))
		for ray: Vector2 in [Vector2(0.76,-0.66),Vector2(0.95,-0.31),Vector2(0.98,0.21)]:
			var beam := _layer(_ray)
			var direction := ray * Vector2(side,1)
			beam.position = center + Vector2(0,6) + direction * 107 + Vector2(0,17) * maxf(0,-ray.y/0.66)
			beam.rotation = direction.angle()
			rays.append(beam)
	return func(phase: float):
		var a := phase * 3.8
		var pulse := 0.5 + 0.5*cos(a)
		var light := center + Vector2(42*sin(a),0)
		_light(glow, light, 155+44*pulse, 0.20+0.16*pulse)
		_light(bulb, light, 58, 0.53*pulse)
		for i in 2:
			var side := 2*i - 1
			var brightness := 0.6 + 0.4*cos(a-side*0.88)
			_light(lamps[i], center+Vector2(128*side,0), 102, 0.38*brightness)
			for j in 3:
				var beam := rays[i*3+j]
				beam.scale.x = (38+16*brightness)/46
				beam.modulate.a = brightness

func _ray(canvas: Node2D) -> void:
	var gold := Color(1,0.77,0.16)
	canvas.draw_line(Vector2.ZERO, Vector2(46,0), gold, 8, true)
	canvas.draw_circle(Vector2.ZERO, 4, gold)
	canvas.draw_circle(Vector2(46,0), 5, gold)

func _vane() -> Callable:
	var left := _cut("left_leaf")
	var right := _cut("right_leaf")
	_cut("shaft")
	_cut("tail")
	_oval(Vector2(1255,611), Vector2(22,20))
	var hub := Vector2(1345,578)
	var fan := _cut("fan")
	_oval(hub, Vector2(22,22))
	return func(phase: float):
		left.transform = Pieces.pivot(Vector2(1145,766), 0.035*sin(phase*2.6))
		right.transform = Pieces.pivot(Vector2(1390,746), 0.035*sin(phase*2.6+1))
		fan.transform = Pieces.pivot(hub, phase*3.7)
