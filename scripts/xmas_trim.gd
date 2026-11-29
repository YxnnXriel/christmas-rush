class_name XmasTrim
extends RefCounted
## Décor de Noël dessiné SUR un Control (carte, bouton), par son signal "draw" : il suit sa taille.
##  - neige qui coule sur le bord du haut
##  - houx (feuilles + baies) dans les coins du haut
##  - guirlande d'ampoules qui clignotent le long du bas (cartes)
## Usage : XmasTrim.attach(panel, true, true, true)

var snow := true
var holly := true
var lights := false
var radius := 18.0      # arrondi des coins du parent (la neige le suit)

const SNOW := Color("f4f8ff")
const SNOW_SHADE := Color("c9d6f0")
const LEAF := Color("2e8b3e")
const LEAF_DARK := Color("1d5e2a")
const BERRY := Color("e0262f")
const BULBS := [Color("ff4d4d"), Color("ffd23f"), Color("4dd96b"), Color("4db8ff")]


static func attach(c: Control, with_snow := true, with_holly := true, with_lights := false, corner := 18.0) -> XmasTrim:
	var t := XmasTrim.new()
	t.snow = with_snow
	t.holly = with_holly
	t.lights = with_lights
	t.radius = corner
	c.draw.connect(func(): t.paint(c))
	c.set_meta("xmas_trim", t)   # garde l'objet en vie avec le Control
	if with_lights:   # les ampoules clignotent : on redessine régulièrement
		var timer := Timer.new()
		timer.wait_time = 0.2
		timer.autostart = true
		timer.process_mode = Node.PROCESS_MODE_ALWAYS
		timer.timeout.connect(c.queue_redraw)
		c.add_child(timer)
	c.queue_redraw()
	return t


func paint(c: Control) -> void:
	var w := c.size.x
	if snow:
		_draw_snow(c, w)
	if holly:
		_draw_holly(c, Vector2(radius * 0.6, 4))
		_draw_holly(c, Vector2(w - radius * 0.6, 4), true)
	if lights:
		_draw_lights(c, w, c.size.y)


func _draw_snow(ci: CanvasItem, w: float) -> void:
	var top := -6.0
	ci.draw_rect(Rect2(radius * 0.5, top, w - radius, 12), SNOW)
	ci.draw_circle(Vector2(radius * 0.6, top + 6), 7, SNOW)
	ci.draw_circle(Vector2(w - radius * 0.6, top + 6), 7, SNOW)
	var x := radius
	var i := 0
	while x < w - radius:
		var r := 5.0 + float((i * 7) % 4)
		ci.draw_circle(Vector2(x, top + 10), r, SNOW)
		if i % 3 == 1:   # goutte qui pend
			ci.draw_circle(Vector2(x + 2, top + 16 + r), r * 0.55, SNOW)
		x += 14.0 + float((i * 5) % 7)
		i += 1
	ci.draw_line(Vector2(radius, top + 1), Vector2(w - radius, top + 1), SNOW_SHADE, 2.0)


func _draw_holly(ci: CanvasItem, at: Vector2, flip := false) -> void:
	var s := -1.0 if flip else 1.0
	for leaf in [[Vector2(-14, -2), -0.5], [Vector2(12, -6), 0.4], [Vector2(-2, -14), 1.4]]:
		var c: Vector2 = at + Vector2(leaf[0].x * s, leaf[0].y)
		_leaf(ci, c, leaf[1] * s)
	for b in [Vector2(-3, -4), Vector2(4, -3), Vector2(0, 3)]:
		ci.draw_circle(at + Vector2(b.x * s, b.y), 5.0, BERRY)
		ci.draw_circle(at + Vector2(b.x * s - 1.5, b.y - 1.5), 1.6, Color(1, 1, 1, 0.8))


func _leaf(ci: CanvasItem, c: Vector2, angle: float) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var t := TAU * k / 10.0
		var r := 12.0 if k % 5 == 0 else (7.0 if k % 2 == 0 else 8.5)
		pts.append(c + Vector2(cos(t) * r, sin(t) * r * 0.55).rotated(angle))
	ci.draw_colored_polygon(pts, LEAF)
	ci.draw_line(c - Vector2(9, 0).rotated(angle), c + Vector2(9, 0).rotated(angle), LEAF_DARK, 2.0)


## Guirlande : un fil ondulé et des ampoules qui clignotent à tour de rôle.
func _draw_lights(ci: CanvasItem, w: float, h: float) -> void:
	var y := h - 2.0
	var n := int((w - 2.0 * radius) / 34.0)
	var prev := Vector2(radius, y)
	var tick := int(Time.get_ticks_msec() / 400.0)
	for k in n + 1:
		var x := radius + k * (w - 2.0 * radius) / float(n)
		var p := Vector2(x, y + (6.0 if k % 2 == 1 else 0.0))
		ci.draw_line(prev, p, Color("2a2a2a"), 2.0)
		prev = p
		var col: Color = BULBS[k % BULBS.size()]
		var on := (k + tick) % 3 != 0
		if on:
			ci.draw_circle(p + Vector2(0, 7), 9.0, Color(col, 0.25))   # halo
		ci.draw_rect(Rect2(p + Vector2(-2, 0), Vector2(4, 3)), Color("8a8a8a"))
		ci.draw_circle(p + Vector2(0, 7), 4.5, col if on else col.darkened(0.55))
