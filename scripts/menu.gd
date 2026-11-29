extends Control
## Menu de sélection du personnage (manette PS4 + clavier).
## Le perso sélectionné joue en boucle toutes ses animations pour les vérifier.

const ROLES := ["idle", "walk", "run", "jump", "long_jump", "crouch_walk", "climb", "pick_up", "throw", "fall", "get_up"]
const ROLE_LABELS := {
	"idle": "Repos", "walk": "Marche", "run": "Course", "jump": "Saut", "long_jump": "Saut long",
	"crouch_walk": "Accroupi", "climb": "Grimpe", "pick_up": "Ramasser", "throw": "Lancer", "fall": "Chute", "get_up": "Se relever",
}
const SPACING := 230.0
const DEMO_TIME := 1.8

var characters: Array[Dictionary] = []
var sprites: Array[AnimatedSprite2D] = []
var names: Array[Label] = []
var index := 0
var demo_roles: Array[String] = []
var demo_i := 0
var demo_t := 0.0

var info: Label
var demo_label: Label
var cursor: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("141d33")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	add_child(_label("CHOISIS TON PERSONNAGE", Vector2(0, 40), 32, Color("f5c542"), true))

	characters = GameState.list_characters()
	index = clampi(GameState.character_index, 0, maxi(characters.size() - 1, 0))
	var start_x := 640.0 - SPACING * (characters.size() - 1) / 2.0
	for i in characters.size():
		var c: Dictionary = characters[i]
		var folder: String = c.path.get_base_dir()
		var s := AnimatedSprite2D.new()
		s.sprite_frames = PixelLabLoader.build(folder, c.cfg)
		s.scale = Vector2.ONE * float(c.cfg.get("scale", 1.0)) * 2.0
		# pieds alignés sur une même ligne
		s.offset = Vector2(0, PixelLabLoader.foot_offset(folder, c.cfg))
		s.position = Vector2(start_x + SPACING * i, 330)
		s.animation_finished.connect(func(): s.play())  # rejoue les anims non bouclées
		add_child(s)
		sprites.append(s)
		var n := _label(c.cfg.get("name", "?"), Vector2(s.position.x - 110, 350), 20, Color.WHITE)
		n.size.x = 220
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		names.append(n)
		add_child(n)

	cursor = _label("▼", Vector2(0, 160), 28, Color("f5c542"))
	add_child(cursor)
	demo_label = _label("", Vector2(0, 385), 16, Color("9fd3ff"), true)
	add_child(demo_label)
	info = _label("", Vector2(140, 430), 15, Color("dfe6f0"))
	info.size = Vector2(1000, 220)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(info)
	add_child(_label("▶ JOUER — 3 niveaux : Pôle Nord → Palais de Frostina → Usine de Glitch :  Rond / A", Vector2(0, 600), 22, Color("7dff6b"), true))
	add_child(_label("▶ COURSE — Le village maudit du Grinch :  Triangle / E", Vector2(0, 636), 18, Color("7dff6b"), true))
	add_child(_label("Entraînement :  ◀ ▶ choisir un perso (stick / croix / Q D)   ·   Croix / Entrée : tester", Vector2(0, 672), 16, Color("8a97ad"), true))
	_select(index)


func _process(delta: float) -> void:
	if characters.is_empty():
		return
	if Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("ui_left"):
		_select(wrapi(index - 1, 0, characters.size()))
	elif Input.is_action_just_pressed("move_right") or Input.is_action_just_pressed("ui_right"):
		_select(wrapi(index + 1, 0, characters.size()))
	elif Input.is_action_just_pressed("throw"):
		get_tree().change_scene_to_file("res://scenes/arena_north_pole.tscn")   # niveau 1 (puis 2, puis 3)
		return
	elif Input.is_action_just_pressed("pick_up"):
		get_tree().change_scene_to_file("res://scenes/race.tscn")   # course : Père Noël contre les IA
		return
	elif Input.is_action_just_pressed("confirm"):
		GameState.character_config = characters[index].path
		GameState.character_index = index
		get_tree().change_scene_to_file("res://scenes/main.tscn")
		return

	demo_t += delta
	if demo_t >= DEMO_TIME and not demo_roles.is_empty():
		demo_t = 0.0
		demo_i = (demo_i + 1) % demo_roles.size()
		_play_demo()


func _select(i: int) -> void:
	index = i
	for k in sprites.size():
		var selected := k == index
		sprites[k].modulate = Color.WHITE if selected else Color(0.45, 0.5, 0.6)
		names[k].modulate = Color("f5c542") if selected else Color(0.6, 0.65, 0.75)
		if not selected:
			_play_on(sprites[k], "idle")
	cursor.position = Vector2(sprites[index].position.x - 10, 160)

	var c: Dictionary = characters[index]
	var anims: Dictionary = c.cfg.animations
	demo_roles.clear()
	var have: PackedStringArray = []
	var missing: PackedStringArray = []
	for r in ROLES:
		if anims.has(r):
			have.append(ROLE_LABELS[r])
			demo_roles.append(r)
		else:
			missing.append(ROLE_LABELS[r])
	var txt := "Animations : %s" % ", ".join(have)
	if not missing.is_empty():
		txt += "\nManquantes : %s" % ", ".join(missing)
	for note in c.cfg.get("notes", []):
		txt += "\n• " + str(note)
	info.text = txt
	demo_i = 0
	demo_t = 0.0
	_play_demo()


func _play_demo() -> void:
	var r: String = demo_roles[demo_i]
	demo_label.text = "Démo : %s" % ROLE_LABELS[r]
	_play_on(sprites[index], r)


func _play_on(s: AnimatedSprite2D, r: String) -> void:
	for anim in [r + "_east", r + "_west", r + "_north"]:
		if s.sprite_frames.has_animation(anim):
			s.flip_h = anim.ends_with("_west")
			s.play(anim)
			return


func _label(text: String, pos: Vector2, size: int, col: Color, centered := false) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if centered:
		l.size.x = 1280
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
