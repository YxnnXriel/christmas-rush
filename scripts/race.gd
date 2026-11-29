extends Node2D
## Course : le Père Noël (joueur) contre les IA. Une porte apparaît au hasard sur la carte ;
## le premier qui entre gagne. Les IA courent vers la porte et lapident le joueur pour le ralentir.

const PLAYER_CHAR := "res://assets/characters/santa/santa.json"
const AI_CHARS := [   # [perso, vitesse relative, agressivité]
	["res://assets/characters/grinch/grinch.json", 0.92, 1.2],
	["res://assets/characters/glitch/glitch.json", 0.95, 1.0],
	["res://assets/characters/frostina/frostina.json", 0.88, 0.9],
]
const ITEM_KINDS := ["snowball", "pine_cone", "coal", "candy_cane", "evil_gift", "ice_crystal", "red_ornament"]
const ITEM_COUNT := 14
const START_COL := 2
const DOOR_MIN_X := 900.0      # la porte apparaît loin du départ
const CAMERA_ZOOM := 2.0
const COUNTDOWN := 3.0
const TRAP_SLOW := 0.4
const TRAP_TIME := 2.0
# --- Mode arène (style Brawlhalla) ---
@export var doors_to_win := 3    ## arène : premier à passer N portes
const ARENA_ITEM_EVERY := 3.0
const FALL_SLOW := 0.5          # retomber du ciel : ralenti un instant (personne ne meurt)

@export_dir var map_folder := "res://assets/maps/grinch_village"
@export var arena := false
@export var spawn_cols: Array[int] = [10, 15, 24, 29]   ## arène : colonnes de départ
@export var min_zoom := 0.7      ## arène : dézoom max (voir toute l'arène)
@export var bg_scale := 2.2
@export var char_size := 1.0     ## arène : taille des persos (plus gros = mieux visibles)
@export var max_zoom := 1.3
@export var door_cols := Vector2i(-1, -1)   ## arène : la porte n'apparaît qu'entre ces colonnes
@export var item_scale := 1.0    ## arène : taille des objets
@export var ground_items := 10   ## arène : objets posés au sol (réapparaissent)
@export var box_every := 7.0     ## arène : une boîte mystère tombe toutes les N s
@export var max_boxes := 2
@export var slippery := false    ## sol de glace : on glisse (freine et accélère moins)
@export var pad_power := 720.0   ## tremplins (cases J) : vitesse d'éjection (~7 cases)
@export var pad_color := Color("d4af37")
@export var platform_tint := Color(0.6, 0.64, 0.8)   ## arène : teinte des plateformes (nuit)
@export var bg_tint := Color.WHITE                   ## arène : teinte du fond
@export var title := "Le village maudit du Grinch"
@export var level_number := 0                  ## arène : numéro du niveau (0 = hors campagne)
@export_file("*.tscn") var next_level := ""    ## niveau suivant si le joueur gagne ("" = dernier niveau)
var player_won := false
var game_menu: GameMenu

var level: LevelMap
var nav: NavGraph
var player: CharacterBody2D
var racers: Array[CharacterBody2D] = []
var door: Node2D
var door_cell := Vector2i(-1, -1)
var door_rect := Rect2()
var state := "countdown"       # countdown -> race -> over
var timer := COUNTDOWN
var race_time := 0.0
var trap_cd := {}              # perso -> temps avant de pouvoir être repiégé

var hud: Label
var center_label: Label
var arrow: Label
var cam: Camera2D
var scores := {}               # perso -> portes passées
var item_t := 0.0
var bg: Sprite2D
var box_t := 0.0


func _ready() -> void:
	randomize()
	Item.world_scale = item_scale if arena else 1.0
	Item.vanish_after_throw = arena
	RenderingServer.set_default_clear_color(Color("0e1424"))
	level = LevelMap.new()
	level.folder = map_folder
	add_child(level)
	if arena:
		level.modulate = platform_tint   # plateformes assombries pour la nuit
	nav = NavGraph.new(level)
	_build_background()
	_place_door(-1.0 if arena else DOOR_MIN_X)
	_spawn_items()

	var scene := preload("res://scenes/player.tscn")
	player = scene.instantiate()
	player.character_override = PLAYER_CHAR
	player.size_mult = char_size
	add_child(player)
	racers.append(player)
	for i in AI_CHARS.size():
		var ai: CharacterBody2D = scene.instantiate()
		ai.character_override = AI_CHARS[i][0]
		ai.controlled = false
		ai.speed_mult = AI_CHARS[i][1]
		ai.size_mult = char_size
		add_child(ai)
		ai.get_node("Camera2D").enabled = false
		var b := AIBrain.new()
		b.body = ai
		b.nav = nav
		b.rival = player
		b.aggression = AI_CHARS[i][2]
		b.set_goal(door_cell)
		ai.add_child(b)
		ai.brain = b
		racers.append(ai)
	for r in racers:   # les IA se battent contre tout le monde
		if r.brain:
			r.brain.rivals = racers.filter(func(o): return o != r)
	for i in racers.size():
		var r := racers[i]
		r.collision_layer = 2
		r.collision_mask = 1
		var col: int = spawn_cols[i % spawn_cols.size()] if arena else START_COL + i
		r.position = level.stand_position(Vector2i(col, _ground_row(col)))
		scores[r] = 0
		r.frozen = true
		r.z_index = 1 if r == player else 0

	cam = player.get_node("Camera2D")
	for r in racers:
		if slippery:
			r.ground_friction *= 0.28
			r.ground_accel *= 0.55
	for p in level.pads.values():
		p.color = pad_color
	if arena:
		cam.enabled = false
		cam = Camera2D.new()
		cam.position_smoothing_enabled = true
		cam.position_smoothing_speed = 4.0
		add_child(cam)
		cam.make_current()
	cam.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	cam.limit_left = 0
	cam.limit_right = int(level.bounds.end.x)
	cam.limit_top = int(level.bounds.position.y - 160)
	cam.limit_bottom = int(level.bounds.end.y)
	if arena:   # la caméra d'arène se cadre elle-même (_update_arena_camera)
		cam.limit_left = -100000
		cam.limit_right = 100000
		cam.limit_top = -100000
		cam.limit_bottom = 100000
	_build_hud()
	game_menu = GameMenu.new()
	add_child(game_menu)
	Sfx.play_music("theme", -12.0)
	Sfx.play("countdown", -2.0)


func _ground_row(c: int) -> int:
	if arena:   # arène : départ sur l'île principale (la plus basse), pas sur une plateforme haute
		for r in range(level.max_row, level.min_row - 1, -1):
			if level.is_standable(c, r):
				return r
	for r in range(level.min_row, level.max_row + 1):
		if level.is_standable(c, r):
			return r
	return level.max_row


# --- Mise en place ---

func _build_background() -> void:
	if arena:
		# fond PixelLab 16:9 posé dans le monde, léger parallaxe dans _process
		RenderingServer.set_default_clear_color(Color("070b1c"))
		bg = Sprite2D.new()
		bg.texture = load(level.folder.path_join("background.png"))
		bg.scale = Vector2(bg_scale, bg_scale)
		bg.z_index = -20
		bg.modulate = bg_tint
		bg.position = level.bounds.get_center()
		add_child(bg)
		return
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	var sky := ColorRect.new()
	sky.color = Color("7ec8f0")
	sky.size = Vector2(1280, 720)
	layer.add_child(sky)
	var hills := TextureRect.new()
	hills.name = "Hills"
	hills.texture = load(level.folder.path_join("background.png"))
	hills.stretch_mode = TextureRect.STRETCH_TILE
	hills.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hills.scale = Vector2(2, 2)
	hills.size = Vector2(1280 / 2.0 + 512.0, 288)
	hills.position = Vector2(0, 720 - 288 * 2)
	layer.add_child(hills)


func _place_door(min_x: float) -> void:
	var cands := level.door_candidates(min_x)
	cands = cands.filter(func(c): return nav.edges.has(c) and c != door_cell)
	if door_cols.x >= 0:   # pas sur les petits rebords hors de l'île
		cands = cands.filter(func(c): return c.x >= door_cols.x and c.x <= door_cols.y)
	if arena and not racers.is_empty():
		# pas juste sous les pieds de quelqu'un
		cands = cands.filter(func(c): return racers.all(func(r): return r.global_position.distance_to(level.stand_position(c)) > 160.0))
	door_cell = cands[randi() % cands.size()]
	var p := level.stand_position(door_cell)
	if door:
		door.queue_free()
		Sfx.play("door_disappear", -2.0)
		Sfx.play("door_appear", -6.0)
	door = Sprite2D.new()
	door.texture = level.portal_texture
	door.centered = false
	var size := level.portal_texture.get_size()
	door.position = Vector2(p.x - size.x / 2.0, p.y - size.y + 6.0)
	door.z_index = -1
	add_child(door)
	door_rect = Rect2(p.x - 18.0, p.y - 60.0, 36.0, 64.0)
	var glow := door.create_tween().set_loops()
	glow.tween_property(door, "modulate", Color(1.3, 1.5, 1.3), 0.6)
	glow.tween_property(door, "modulate", Color.WHITE, 0.6)


func _spawn_items() -> void:
	var spots: Array = nav.edges.keys().filter(func(c): return arena or c.x > START_COL + 6)
	spots.shuffle()
	for i in mini(ground_items if arena else ITEM_COUNT, spots.size()):
		_spawn_item(spots[i], i)


func _spawn_item(cell: Vector2i, i: int) -> void:
	var it := Item.create(ITEM_KINDS[i % ITEM_KINDS.size()])
	it.position = level.stand_position(cell) + Vector2(0, -12)
	add_child(it)


## Arène : une boîte mystère descend en parachute sur une plateforme de l'île.
func _drop_boxes(delta: float) -> void:
	box_t += delta
	if box_t < box_every or get_tree().get_nodes_in_group("mystery_box").size() >= max_boxes:
		return
	box_t = 0.0
	var spots: Array = nav.edges.keys().filter(func(c): return door_cols.x < 0 or (c.x >= door_cols.x and c.x <= door_cols.y))
	var cell: Vector2i = spots[randi() % spots.size()]
	var kinds := MysteryBox.LOOT.keys()
	var box := MysteryBox.create(kinds[randi() % kinds.size()], level.stand_position(cell), level.bounds.position.y - 80.0)
	add_child(box)


## Arène : des objets retombent régulièrement pour qu'on ait toujours de quoi lancer.
func _refill_items(delta: float) -> void:
	item_t += delta
	if item_t < ARENA_ITEM_EVERY or get_tree().get_nodes_in_group("item").size() >= ground_items:
		return
	item_t = 0.0
	var spots: Array = nav.edges.keys()
	_spawn_item(spots[randi() % spots.size()], randi())


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = _label(Vector2(10, 8), 16, false)
	layer.add_child(hud)
	center_label = _label(Vector2(0, 250), 96, true)
	if UI.title_font:
		center_label.add_theme_font_override("font", UI.title_font)
	center_label.add_theme_color_override("font_color", UI.GOLD)
	center_label.add_theme_constant_override("outline_size", 14)
	layer.add_child(center_label)
	arrow = _label(Vector2.ZERO, 22, false)
	arrow.add_theme_color_override("font_color", Color("7dff6b"))
	layer.add_child(arrow)


func _label(pos: Vector2, size: int, centered: bool) -> Label:
	var l := Label.new()
	l.position = pos
	if UI.ui_font:
		l.add_theme_font_override("font", UI.ui_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	if centered:
		l.size.x = 1280
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


# --- Boucle de jeu ---

func _physics_process(delta: float) -> void:
	match state:
		"countdown":
			timer -= delta
			center_label.text = str(ceili(timer)) if timer > 0.0 else "PARTEZ !"
			if timer <= 0.0:
				state = "race"
				for r in racers:
					r.frozen = false
				get_tree().create_timer(0.8).timeout.connect(func():
					Sfx.stop("countdown")
					if state == "race": center_label.text = "")
		"race":
			race_time += delta
			for r in racers:
				_check_traps(r, delta)
				_check_pad(r)
				if r.position.y > level.bounds.end.y + 200.0 or (arena and absf(r.position.x - level.bounds.get_center().x) > level.bounds.size.x * 0.5 + 300.0):
					_respawn(r)
				if door_rect.has_point(r.global_position) and r.is_on_floor():
					if not arena:
						_finish(r)
						break
					scores[r] += 1
					if scores[r] >= doors_to_win:
						_finish(r)
						break
					_place_door(-1.0)
					for o in racers:
						if o.brain:
							o.brain.set_goal(door_cell)
					break
			if arena:
				_refill_items(delta)
				_drop_boxes(delta)


## Tombé de l'arène : on retombe du ciel au centre, un peu ralenti (personne ne meurt).
func _respawn(r: CharacterBody2D) -> void:
	r.velocity = Vector2.ZERO
	if not arena:
		r.position = level.stand_position(Vector2i(START_COL, _ground_row(START_COL)))
		return
	var col: int = spawn_cols[randi() % spawn_cols.size()]
	r.position = Vector2(col * LevelMap.TILE + 16.0, level.bounds.position.y + 40.0)
	r.apply_slow(FALL_SLOW, 1.2)


## Tremplin : propulse le perso qui marche dessus.
func _check_pad(r: CharacterBody2D) -> void:
	if not r.is_on_floor() or r.velocity.y < 0.0:
		return
	var pad := level.pad_at(r.global_position)
	if pad == null:
		return
	r.velocity.y = -pad_power
	r.long_jump = false
	r._jump_cut_done = true          # pas de saut écourté pendant l'éjection
	r.pad_launched = true            # pas de "chute lourde" à l'atterrissage
	pad.bounce()


func _check_traps(r: CharacterBody2D, delta: float) -> void:
	trap_cd[r] = maxf(trap_cd.get(r, 0.0) - delta, 0.0)
	if trap_cd[r] > 0.0:
		return
	for t in level.traps:
		if t.has_point(r.global_position):
			r.apply_slow(TRAP_SLOW, TRAP_TIME)
			trap_cd[r] = TRAP_TIME + 1.0


func _finish(winner: CharacterBody2D) -> void:
	state = "over"
	for r in racers:
		r.frozen = true
	player_won = winner == player
	center_label.text = ""
	Sfx.set_steps("")
	Sfx.duck_music(-26.0)
	Sfx.play("win" if player_won else "lose")
	var retry := ["REJOUER", UI.BLUE, func(): get_tree().reload_current_scene()]
	var quit := ["MENU PRINCIPAL", UI.RED, func(): game_menu.go_to(GameMenu.TITLE_SCENE)]
	if player_won and level_number > 0 and next_level != "":
		game_menu.open_result("NIVEAU %d REUSSI !" % level_number, UI.GREEN,
			"Bravo ! %s t'attend au niveau suivant." % title,
			[["NIVEAU SUIVANT", UI.GREEN, func(): game_menu.go_to(next_level)], retry, quit])
	elif player_won and level_number > 0:
		game_menu.open_result("JOYEUX NOEL !", UI.GOLD,
			"Tu as battu tous les niveaux : Noël est sauvé !",
			[["MENU PRINCIPAL", UI.GREEN, func(): game_menu.go_to(GameMenu.TITLE_SCENE)], retry])
	elif player_won:
		game_menu.open_result("TU AS GAGNE !", UI.GREEN, "", [retry, quit])
	else:
		game_menu.open_result("RATE...", UI.RED,
			"%s est entré en premier dans la porte." % winner.cfg.get("name", "?"),
			[["REESSAYER", UI.GREEN, func(): get_tree().reload_current_scene()], quit])


func _process(_delta: float) -> void:
	if arena:
		_update_arena_camera()
		bg.position = level.bounds.get_center() + (cam.get_screen_center_position() - level.bounds.get_center()) * 0.25
		hud.text = ("Niveau %d/3 — " % level_number if level_number > 0 else "") + "%s   —   %d:%04.1f   —   %s   —   Objets : %d%s" % [title, int(race_time / 60.0), fmod(race_time, 60.0),
			"   ".join(PackedStringArray(racers.map(func(r): return "%s %d/%d" % [r.cfg.get("name", "?"), scores[r], doors_to_win]))),
			player.inventory.size(), "   —   RALENTI !" if player.is_slowed() else ""]
		_update_arrow(cam)
		return
	for c in get_children():
		if c is CanvasLayer and c.layer == -10:
			var h: TextureRect = c.get_node("Hills")
			h.position.x = -fmod(cam.get_screen_center_position().x * 0.4, 1024.0)
	# HUD
	var rank := 1
	var my_d := player.global_position.distance_to(door_rect.get_center())
	for r in racers:
		if r != player and r.global_position.distance_to(door_rect.get_center()) < my_d:
			rank += 1
	hud.text = "Le village maudit du Grinch   —   %d:%04.1f   —   Position : %d / %d   —   Objets : %d%s" % [
		int(race_time / 60.0), fmod(race_time, 60.0), rank, racers.size(), player.inventory.size(),
		"   —   RALENTI !" if player.is_slowed() else ""]
	_update_arrow(cam)


## Caméra Brawlhalla : cadre tous les persos, zoome quand ils sont proches, reste dans l'arène.
func _update_arena_camera() -> void:
	var box := Rect2(racers[0].global_position, Vector2.ZERO)
	for r in racers:
		box = box.expand(r.global_position.clamp(level.bounds.position, level.bounds.end))
	box = box.expand(door_rect.get_center())
	box = box.grow_individual(120, 150, 120, 80)
	var z := clampf(minf(1280.0 / box.size.x, 720.0 / box.size.y), min_zoom, max_zoom)
	cam.zoom = cam.zoom.lerp(Vector2(z, z), 0.06)
	var half := Vector2(640, 360) / cam.zoom.x
	var b := level.bounds.grow_individual(0, 16, 0, 16)
	var c := box.get_center()
	# vue plus grande que l'arène : on centre, sinon on reste dans l'arène
	c.x = b.get_center().x if half.x * 2.0 >= b.size.x else clampf(c.x, b.position.x + half.x, b.end.x - half.x)
	c.y = b.get_center().y if half.y * 2.0 >= b.size.y else clampf(c.y, b.position.y + half.y, b.end.y - half.y)
	cam.global_position = c


## Flèche au bord de l'écran vers la porte quand elle n'est pas visible.
func _update_arrow(cam: Camera2D) -> void:
	var center := cam.get_screen_center_position()
	var to_door := door_rect.get_center() - center
	var half := Vector2(640, 360) / cam.zoom
	if absf(to_door.x) < half.x - 20 and absf(to_door.y) < half.y - 20:
		arrow.text = ""
		return
	var dir := to_door.normalized()
	var screen := Vector2(640, 360) + dir * Vector2(600, 320)
	arrow.position = screen - Vector2(40, 14)
	var symbol := "▶" if absf(dir.x) >= absf(dir.y) and dir.x > 0 else ("◀" if absf(dir.x) >= absf(dir.y) else ("▼" if dir.y > 0 else "▲"))
	arrow.text = "%s PORTE %dm" % [symbol, int(to_door.length() / 32.0)]
