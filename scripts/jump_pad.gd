class_name JumpPad
extends Node2D
## Tremplin (case "J" de cells.txt) : un ressort posé sur le sol qui propulse le perso vers le haut.
## La position est le dessus de la case (là où le perso pose les pieds).

@export var color := Color("d4af37")     ## couleur du plateau (thème de la map)
@export var glow := Color("ffe9a3")
var _squash := 0.0


func _ready() -> void:
	z_index = -3
	queue_redraw()


## Petit écrasement + rebond quand quelqu'un est propulsé.
func bounce() -> void:
	_squash = 1.0
	var tw := create_tween()
	tw.tween_property(self, "_squash", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(_v): queue_redraw(), 0.0, 1.0, 0.35)


func _draw() -> void:
	var h := 12.0 - 6.0 * _squash       # hauteur du ressort
	# ressort en zigzag
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(Vector2(-7.0 if i % 2 == 0 else 7.0, -i * h / 6.0))
	draw_polyline(pts, Color("9aa3b5"), 2.0)
	# plateau
	draw_rect(Rect2(-14, -h - 5, 28, 5), color)
	draw_rect(Rect2(-14, -h - 5, 28, 1), glow)
	# flèches lumineuses qui invitent à sauter dessus
	var a := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)
	var arrow := Color(glow, 0.35 + 0.5 * a)
	for k in 2:
		var y := -h - 12.0 - k * 7.0
		draw_colored_polygon(PackedVector2Array([Vector2(-5, y), Vector2(5, y), Vector2(0, y - 5)]), arrow)


func _process(_d: float) -> void:
	queue_redraw()
