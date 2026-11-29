extends Node2D
## Niveau de test plateforme (1280x720) : sol enneigé, plateformes, corniche haute,
## fosse à franchir en saut long, cadeaux à ramasser.

const WORLD_W := 3000.0
const GROUND_Y := 640.0
const PIT := Vector2(1100, 1200)          # fosse : de x=1100 à x=1200 (100 px)
const RESPAWN := Vector2(1000, GROUND_Y)  # si on tombe dans la fosse
const CAMERA_ZOOM := 2.0                  # x2 : pixels nets (persos HD en échelle 0.5 -> 1:1 à l'écran)
const SNOW := Color("eef4f8")
const EARTH := Color("5b4636")
const WOOD := Color("8a5a3b")

# Plateformes traversables par le dessous (x, y, largeur)
const PLATFORMS := [
	[300, 585, 110], [470, 535, 110], [640, 480, 140],   # escalier -> corniche haute (test chute lourde)
	[1650, 570, 160], [1880, 515, 110],
	[2420, 400, 170],                                   # plateforme haute, accessible par échelle
]
# Échelles (x du centre, y du haut = plateforme, hauteur)
const LADDERS := [
	[740, 480, 160],     # sol -> corniche haute
	[1935, 515, 125],    # sol -> plateforme après la fosse
	[2505, 400, 240],    # sol -> plateforme haute
]
# Blocs pleins (x, y, largeur, hauteur)
const BLOCKS := [
	[860, 600, 56, 40],
	[1450, 600, 56, 40],
	[2150, 610, 40, 30], [2190, 580, 40, 60], [2230, 550, 40, 90],
]
# Objets PixelLab posés dans le niveau (dossiers de assets/objects)
const LEVEL_ITEMS := ["snowball", "pine_cone", "coal", "candy_cane", "evil_gift", "ice_crystal", "red_ornament"]
const TARGET_PATROL := Vector2(450, 820)  # la cible d'entraînement fait des allers-retours ici
const GIFT_SPAWNS := [Vector2(200, 630), Vector2(240, 630), Vector2(280, 630), Vector2(350, 560), Vector2(700, 460), Vector2(1000, 620), Vector2(1700, 550), Vector2(1920, 495), Vector2(2400, 620), Vector2(2600, 620)]

@onready var player: CharacterBody2D = $Player
var target: CharacterBody2D       # cible d'entraînement (un autre perso, non contrôlé)
var target_hits := 0
var hud: Label
var inventory: Array = []


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("1b2a4a"))
	_add_solid(Rect2(-200, GROUND_Y, PIT.x + 200, 160), EARTH, true)
	_add_solid(Rect2(PIT.y, GROUND_Y, WORLD_W - PIT.y + 200, 160), EARTH, true)
	_add_solid(Rect2(-32, -400, 32, 1200), EARTH, false)
	_add_solid(Rect2(WORLD_W, -400, 32, 1200), EARTH, false)
	for p in PLATFORMS:
		_add_platform(Rect2(p[0], p[1], p[2], 8))
	for l in LADDERS:
		var lad := Ladder.new()
		lad.position = Vector2(l[0], l[1])
		lad.height = l[2]
		add_child(lad)
	for b in BLOCKS:
		_add_solid(Rect2(b[0], b[1], b[2], b[3]), WOOD, true)
	for pos in GIFT_SPAWNS:
		var g := Item.create(LEVEL_ITEMS[GIFT_SPAWNS.find(pos) % LEVEL_ITEMS.size()])
		g.position = pos
		add_child(g)

	player.position = Vector2(120, GROUND_Y)
	player.collision_layer = 2
	player.collision_mask = 1
	var cam: Camera2D = player.get_node("Camera2D")
	cam.limit_left = 0
	cam.limit_right = int(WORLD_W)
	cam.limit_bottom = int(GROUND_Y + 80)
	cam.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	player.inventory_changed.connect(func(items): inventory = items.duplicate())
	_spawn_target()

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(10, 8)
	hud.add_theme_font_size_override("font_size", 14)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 4)
	layer.add_child(hud)


## Cible d'entraînement : le perso suivant du menu, qui patrouille et qu'on peut ralentir.
func _spawn_target() -> void:
	var chars := GameState.list_characters()
	if chars.size() < 2:
		return
	var mine: String = GameState.character_config if GameState.character_config != "" else chars[0].path
	var idx := 0
	for i in chars.size():
		if chars[i].path == mine:
			idx = i
	target = preload("res://scenes/player.tscn").instantiate()
	target.controlled = false
	target.patrol = TARGET_PATROL
	target.character_override = chars[(idx + 1) % chars.size()].path
	target.position = Vector2(TARGET_PATROL.y, GROUND_Y)
	target.collision_layer = 2
	target.collision_mask = 1
	add_child(target)
	target.get_node("Camera2D").enabled = false
	target.slowed.connect(func(): target_hits += 1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_tree().change_scene_to_file("res://scenes/title.tscn")


func _physics_process(_dt: float) -> void:
	if player.position.y > GROUND_Y + 250:   # tombé dans la fosse
		player.position = RESPAWN
		player.velocity = Vector2.ZERO


func _process(_dt: float) -> void:
	var pads := Input.get_connected_joypads()
	var pad := "Aucune manette détectée" if pads.is_empty() else "Manette : " + Input.get_joy_name(pads[0])
	hud.text = "%s — %s\nObjets : %d %s   Anim : %s   Vitesse : %d\n" % [player.cfg.get("name", "?"), pad, inventory.size(), _inventory_text(), player.debug_state(), int(absf(player.velocity.x))] \
		+ "PS4      Stick : bouger   ↑ : grimper   ↓ : s'accroupir   Croix : sauter   Carré/R1 : courir   Rond : lancer   Triangle : ramasser\n" \
		+ "AZERTY   Q D : bouger   Z : grimper (sinon sauter)   S : s'accroupir   Espace : sauter   Shift : courir   A : lancer   E : ramasser\n" \
		+ "Échelle : haut pour monter, bas pour descendre, Croix/Espace pour sauter      Fosse : courir + sauter = saut long      Options / Échap : changer de personnage\n" \
		+ _target_text()


func _target_text() -> String:
	if target == null:
		return ""
	return "Cible : %s — touchée %d fois%s" % [target.cfg.get("name", "?"), target_hits, "   RALENTIE !" if target.is_slowed() else ""]


func _inventory_text() -> String:
	if inventory.is_empty():
		return ""
	return "(prochain : %s)" % Item.info(inventory.back()).name


func _draw() -> void:
	# Décor de fond : collines et sapins
	for i in range(0, int(WORLD_W) + 300, 260):
		draw_circle(Vector2(i, GROUND_Y + 60), 170.0, Color("22355c"))
	for i in range(60, int(WORLD_W), 150):
		if i > PIT.x - 30 and i < PIT.y + 30:
			continue
		var x := float(i)
		draw_colored_polygon(PackedVector2Array([Vector2(x, GROUND_Y - 80), Vector2(x - 24, GROUND_Y), Vector2(x + 24, GROUND_Y)]), Color("1f4d3a"))
		draw_colored_polygon(PackedVector2Array([Vector2(x, GROUND_Y - 80), Vector2(x - 11, GROUND_Y - 44), Vector2(x + 11, GROUND_Y - 44)]), SNOW.darkened(0.15))
	# Fond de la fosse
	draw_rect(Rect2(PIT.x, GROUND_Y, PIT.y - PIT.x, 200), Color("0d1424"))


func _add_solid(r: Rect2, col: Color, snowy: bool) -> void:
	var body := _body(r, false)
	_visual(body, r, col)
	if snowy:
		_visual(body, Rect2(r.position, Vector2(r.size.x, 4)), SNOW)


func _add_platform(r: Rect2) -> void:
	var body := _body(r, true)
	_visual(body, r, WOOD)
	_visual(body, Rect2(r.position, Vector2(r.size.x, 3)), SNOW)


func _body(r: Rect2, one_way: bool) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = r.position
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	shape.position = r.size / 2.0
	shape.one_way_collision = one_way
	body.add_child(shape)
	add_child(body)
	return body


func _visual(body: StaticBody2D, r: Rect2, col: Color) -> void:
	var v := ColorRect.new()
	v.color = col
	v.position = r.position - body.position
	v.size = r.size
	body.add_child(v)
