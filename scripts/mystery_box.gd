class_name MysteryBox
extends Node2D
## Boîte mystère (sprites PixelLab de assets/mystery_boxes/<kind>/) : descend du ciel en parachute,
## se pose sur une plateforme, et donne des munitions (objets à lancer) au premier perso qui la touche
## — même en plein vol. Disparaît si personne ne la prend.

const DIR := "res://assets/mystery_boxes"
## Objets donnés par chaque boîte (dossiers de assets/objects)
const LOOT := {
	"christmas": ["candy_cane", "red_ornament", "snowball"],
	"mechanical": ["coal", "evil_gift", "pine_cone"],
	"frozen": ["ice_crystal", "snowball", "ice_crystal"],
	"sinister": ["evil_gift", "coal", "pine_cone"],
}
const AMMO := 3              # objets donnés par boîte
const MAX_INVENTORY := 6     # on ne porte pas plus
const FALL_SPEED := 70.0
const SWAY := 14.0           # balancement du parachute
const LIFETIME := 12.0       # durée au sol avant de disparaître
const BLINK_TIME := 3.0
const SCALE := 0.75          # 48 px -> 36 px dans le monde
const PICK_RADIUS := 30.0

var kind := "christmas"
var target := Vector2.ZERO   # point de pose (pieds de la boîte)
var landed := false
var life := LIFETIME
var _t := 0.0
var _sprite: Sprite2D


static func create(k: String, land_at: Vector2, start_y: float) -> MysteryBox:
	var b := MysteryBox.new()
	b.kind = k
	b.target = land_at
	b.position = Vector2(land_at.x, start_y)
	return b


func _ready() -> void:
	add_to_group("mystery_box")
	z_index = 2
	_sprite = Sprite2D.new()
	_sprite.texture = load(DIR.path_join(kind).path_join("rotations/south.png"))
	_sprite.scale = Vector2(SCALE, SCALE)
	_sprite.offset = Vector2(0, -_sprite.texture.get_height() / 2.0)   # origine = bas de la boîte
	add_child(_sprite)
	var glow := _sprite.create_tween().set_loops()
	glow.tween_property(_sprite, "modulate", Color(1.35, 1.3, 1.1), 0.5)
	glow.tween_property(_sprite, "modulate", Color.WHITE, 0.5)


func _physics_process(delta: float) -> void:
	_t += delta
	if not landed:
		position.y += FALL_SPEED * delta
		position.x = target.x + sin(_t * 2.2) * SWAY
		rotation = cos(_t * 2.2) * 0.12
		if position.y >= target.y:
			position = target
			rotation = 0.0
			landed = true
		queue_redraw()
	else:
		life -= delta
		if life < BLINK_TIME:
			visible = fmod(life, 0.3) > 0.12
		if life <= 0.0:
			queue_free()
			return
	_check_pickup()


func _check_pickup() -> void:
	var center := global_position + Vector2(0, -18)
	for node in get_tree().get_nodes_in_group("character"):
		var c := node as CharacterBody2D
		var body_mid: Vector2 = c.global_position + Vector2(0, -c.body_size.y * 0.5)
		if body_mid.distance_to(center) > PICK_RADIUS + c.body_size.y * 0.4:
			continue
		if c.inventory.size() >= MAX_INVENTORY:
			continue
		_give(c)
		return


func _give(c: CharacterBody2D) -> void:
	var loot: Array = LOOT.get(kind, LOOT.christmas)
	var n := mini(AMMO, MAX_INVENTORY - c.inventory.size())
	for i in n:
		c.inventory.append(loot[randi() % loot.size()])
	c.inventory_changed.emit(c.inventory)
	Sfx.play("pickup", 0.0 if c.is_human() else -8.0)
	# petit "+3" qui monte
	var label := Label.new()
	label.text = "+%d" % n
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("ffd86b"))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.position = global_position + Vector2(-10, -60)
	label.z_index = 10
	get_parent().add_child(label)
	var tw := label.create_tween()
	tw.tween_property(label, "position:y", label.position.y - 30.0, 0.7)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.7)
	tw.tween_callback(label.queue_free)
	queue_free()


func _draw() -> void:
	if landed:
		return
	# parachute rouge et blanc au-dessus de la boîte
	var top := Vector2(0, -62)
	var r := 22.0
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		pts.append(top + Vector2(cos(a) * r, sin(a) * r * 0.6))
	pts.append(top)
	draw_colored_polygon(pts, Color("c8102e"))
	for i: int in [3, 9]:
		var a := PI + PI * i / 12.0
		draw_line(top, top + Vector2(cos(a) * r, sin(a) * r * 0.6), Color("f4f4f4"), 3.0)
	draw_line(top + Vector2(-r, 0), Vector2(-10, -30), Color("e8e0c8"), 1.0)
	draw_line(top + Vector2(r, 0), Vector2(10, -30), Color("e8e0c8"), 1.0)
	draw_line(top, Vector2(0, -34), Color("e8e0c8"), 1.0)
