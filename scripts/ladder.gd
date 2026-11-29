class_name Ladder
extends Node2D
## Échelle : la position est le HAUT de l'échelle (au niveau de la plateforme), elle descend de `height`.

@export var height := 160.0
@export var width := 22.0
@export var draw_rails := true   ## false si l'échelle est déjà dessinée (objet PixelLab)

const RAIL := Color("7a4a2a")
const RUNG := Color("a8703f")
const SNOW := Color("eef4f8")


func _ready() -> void:
	add_to_group("ladder")
	z_index = -1   # derrière les persos
	queue_redraw()


## Zone de l'échelle en coordonnées monde.
func get_rect() -> Rect2:
	return Rect2(global_position.x - width / 2.0, global_position.y, width, height)


func _draw() -> void:
	if not draw_rails:
		return
	var h := width / 2.0
	draw_rect(Rect2(-h, -6, 3, height + 6), RAIL)
	draw_rect(Rect2(h - 3, -6, 3, height + 6), RAIL)
	var y := 4.0
	while y < height:
		draw_rect(Rect2(-h + 3, y, width - 6, 3), RUNG)
		draw_rect(Rect2(-h + 3, y, width - 6, 1), SNOW.darkened(0.1))
		y += 14.0
