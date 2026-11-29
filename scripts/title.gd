extends Control
## Écran d'accueil : titre du jeu, PLAY (lance le niveau 1) et CREDITS (carte).
## Fond : assets/ui/title_bg.png s'il existe (image d'accueil), sinon le village du Pôle Nord la nuit.

const TITLE_BG := "res://assets/ui/title_bg.png"
const FALLBACK_BG := "res://assets/maps/north_pole_arena/background.png"
const FIRST_LEVEL := "res://scenes/arena_north_pole.tscn"
## Crédits : [rubrique, [lignes...]]
const CREDITS := [
	["ÉQUIPE", [
		"Kouassi Yann Ariel  ·  yannariel13@gmail.com  ·  @yxnnxriel",
		"Fraichelene Nguegang  ·  betimmel@gmail.com",
		"linkedin.com/in/fraichelene-nguegang-0a113017a",
	]],
	["GRAPHISMES", ["L'équipe, avec PixelLab"]],
	["GAME DEVELOPMENT", ["Kouassi Yann Ariel"]],
	["MUSIQUE & BRUITAGES", ["Fraichelene Nguegang"]],
]
const PAD_ICON := preload("res://scripts/pad_icon.gd")
const HACKATHON_LOGO := "res://assets/ui/uottahack_logo.png"

var menu_layer: Control
var credits_layer: Control
var waiting_action := ""        # menu manette : action en attente d'un nouveau bouton
var waiting_button: Button
var rebind_buttons := {}        # action -> Button de la carte manette
var play_btn: Button


func _ready() -> void:
	get_tree().paused = false
	Sfx.play_music("theme", -3.0)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_snow()
	menu_layer = Control.new()
	menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu_layer)
	_build_menu()


func _build_background() -> void:
	var tex: Texture2D = load(TITLE_BG) if ResourceLoader.exists(TITLE_BG) else load(FALLBACK_BG)
	var bg := TextureRect.new()
	bg.texture = tex
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(bg)
	# voile sombre en bas pour que les boutons ressortent
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.03, 0.04, 0.1, 0.0))
	grad.set_color(1, Color(0.03, 0.04, 0.1, 0.8))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0.3)
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(shade)


func _build_snow() -> void:
	var snow := CPUParticles2D.new()
	snow.position = Vector2(640, -20)
	snow.amount = 140
	snow.lifetime = 9.0
	snow.preprocess = 9.0
	snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	snow.emission_rect_extents = Vector2(700, 10)
	snow.direction = Vector2(0.15, 1)
	snow.spread = 12.0
	snow.gravity = Vector2(0, 8)
	snow.initial_velocity_min = 40.0
	snow.initial_velocity_max = 80.0
	snow.scale_amount_min = 2.0
	snow.scale_amount_max = 4.0
	snow.color = Color(1, 1, 1, 0.85)
	add_child(snow)


func _build_menu() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	# à droite du Père Noël (qui occupe la gauche de l'image d'accueil)
	col.anchor_left = 0.42
	col.anchor_right = 0.94
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	menu_layer.add_child(col)

	# Titre : SANTA vs GRINCH
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", -18)
	title.add_child(UI.title_label("CHRISTMAS", 96, UI.RED))
	title.add_child(UI.title_label("RUSH", 128, UI.GREEN))
	col.add_child(title)
	var sub := UI.text_label("SANTA vs GRINCH", 32, UI.GOLD)
	col.add_child(sub)
	# le titre flotte doucement
	title.resized.connect(func(): title.pivot_offset = title.size / 2.0)
	var tw := title.create_tween().set_loops()
	tw.tween_property(title, "position:y", -6.0, 1.2).as_relative().set_trans(Tween.TRANS_SINE)
	tw.tween_property(title, "position:y", 6.0, 1.2).as_relative().set_trans(Tween.TRANS_SINE)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	col.add_child(spacer)

	var play := UI.button("PLAY", UI.RED, 340, 48)
	play.custom_minimum_size.y = 84
	play.pressed.connect(func(): get_tree().change_scene_to_file(FIRST_LEVEL))
	play_btn = play
	var credits := UI.button("CREDITS", UI.GREEN, 340, 32)
	credits.pressed.connect(_open_credits)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 18)
	col.add_child(buttons)
	var pad := UI.button("MANETTE", UI.BLUE, 340, 32)
	pad.pressed.connect(_open_controls)
	UI.add_buttons(buttons, [play, pad, credits])

	var hint := UI.text_label("Croix / Entrée : valider      Stick / ↑ ↓ : choisir", 16, Color("aab4d0"))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position = Vector2(0, 690)
	hint.size.x = 1280
	menu_layer.add_child(hint)

	# fait pour la uOttaHack x uOGDC Mini Hackathon : logo en bas à droite
	if ResourceLoader.exists(HACKATHON_LOGO):
		var logo := TextureRect.new()
		logo.texture = load(HACKATHON_LOGO)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		logo.size = Vector2(72, 72)
		logo.position = Vector2(1280 - 72 - 18, 720 - 72 - 30)
		menu_layer.add_child(logo)
		var tag := UI.text_label("uOttaHack x uOGDC", 16, Color("ffd59a"))
		tag.position = Vector2(1280 - 230, 720 - 28)
		tag.size.x = 230
		menu_layer.add_child(tag)


func _open_credits() -> void:
	menu_layer.visible = false
	credits_layer = Control.new()
	credits_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(credits_layer)
	var box := UI.card(credits_layer, Vector2(820, 0))
	box.add_theme_constant_override("separation", 6)
	box.add_child(UI.title_label("CREDITS", 48, UI.GOLD, Color("5a3a08")))
	for section in CREDITS:
		var head := UI.text_label(section[0], 16, UI.GOLD)
		head.custom_minimum_size.y = 26
		box.add_child(head)
		for line in section[1]:
			box.add_child(UI.text_label(line, 16, UI.CREAM))
	# hackathon
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	if ResourceLoader.exists(HACKATHON_LOGO):
		var logo := TextureRect.new()
		logo.texture = load(HACKATHON_LOGO)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		logo.custom_minimum_size = Vector2(64, 64)
		row.add_child(logo)
	var hk := VBoxContainer.new()
	hk.alignment = BoxContainer.ALIGNMENT_CENTER
	var l1 := UI.text_label("Créé pour la uOttaHack x uOGDC Mini Hackathon", 16, Color("ffd59a"))
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var l2 := UI.text_label("itch.io/jam/uottahack-x-uogdc-mini-hackathon", 16, UI.CREAM)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hk.add_child(l1)
	hk.add_child(l2)
	row.add_child(hk)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 8
	box.add_child(spacer)
	box.add_child(row)
	var back := UI.button("RETOUR", UI.BLUE, 260)
	back.pressed.connect(_close_credits)
	UI.add_buttons(box, [back])


## Carte MANETTE : on choisit une action puis on appuie sur le bouton PS4 voulu (sauvegardé).
func _open_controls() -> void:
	menu_layer.visible = false
	credits_layer = Control.new()
	credits_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(credits_layer)
	var box := UI.card(credits_layer, Vector2(620, 0))
	box.add_theme_constant_override("separation", 10)
	box.add_child(UI.title_label("MANETTE PS4", 48, UI.GOLD, Color("5a3a08")))
	var pads := Input.get_connected_joypads()
	box.add_child(UI.text_label("Manette : " + (Input.get_joy_name(pads[0]) if not pads.is_empty() else "aucune détectée — branche-la !"), 16,
		Color("9fe6a8") if not pads.is_empty() else Color("ff9b9b")))
	box.add_child(UI.text_label("Choisis une action puis appuie sur le nouveau bouton.", 16, Color("c8d2f0")))
	var buttons := []
	rebind_buttons.clear()
	for action in InputSetup.REBINDABLE:
		var b := UI.button("", UI.GREEN, 480, 16, false)
		b.custom_minimum_size.y = 46
		b.add_theme_font_override("font", UI.ui_font)
		b.add_theme_font_size_override("font_size", 16)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func(): _wait_for_button(action, b))
		# icônes PS4 des boutons liés, dessinées à droite du bouton
		b.draw.connect(func():
			if waiting_action == action:
				return
			var x := b.size.x - 26.0
			var btns := InputSetup.pad_buttons(action)
			for i in range(btns.size() - 1, -1, -1):
				var w: float = PAD_ICON.width(btns[i], 14.0)
				PAD_ICON.draw(b, Vector2(x - w / 2.0, b.size.y / 2.0), btns[i], 14.0, UI.ui_font)
				x -= w + 10.0)
		rebind_buttons[action] = b
		buttons.append(b)
	var reset := UI.button("PAR DEFAUT", UI.RED, 480, 16, false)
	reset.custom_minimum_size.y = 46
	reset.add_theme_font_size_override("font_size", 32)
	reset.pressed.connect(func():
		InputSetup.reset_pad_bindings()
		_refresh_controls())
	var back := UI.button("RETOUR", UI.BLUE, 260)
	back.pressed.connect(_close_credits)
	buttons.append_array([reset, back])
	UI.add_buttons(box, buttons)
	box.add_child(UI.text_label("Stick / croix directionnelle : se déplacer  ·  ↑ : grimper  ·  ↓ : s'accroupir", 16, Color("aab4d0")))
	_refresh_controls()


func _refresh_controls() -> void:
	for action in rebind_buttons:
		rebind_buttons[action].text = InputSetup.REBINDABLE[action][0]
		rebind_buttons[action].queue_redraw()


func _wait_for_button(action: String, b: Button) -> void:
	waiting_action = action
	waiting_button = b
	b.text = "%s  :  appuie sur un bouton..." % InputSetup.REBINDABLE[action][0]
	b.queue_redraw()


func _input(event: InputEvent) -> void:
	if waiting_action == "":
		return
	# en attente : le prochain bouton manette devient celui de l'action (Échap annule)
	if event is InputEventJoypadButton and event.pressed:
		InputSetup.set_pad_button(waiting_action, event.button_index)
		Sfx.play("ui_select", -2.0)
	elif not (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		return
	waiting_action = ""
	_refresh_controls()
	get_viewport().set_input_as_handled()
	waiting_button.grab_focus()


func _close_credits() -> void:
	credits_layer.queue_free()
	credits_layer = null
	menu_layer.visible = true
	play_btn.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if credits_layer and waiting_action == "" and (event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel")):
		_close_credits()
		return
	UI.nav_input(event, self)
