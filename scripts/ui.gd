extends Node
## Style du jeu (autoload "UI") : polices pixel PixelLab, cartes et gros boutons "jeu web" (façon Friv).
## Le thème est posé sur la fenêtre : tous les Label/Button du jeu prennent la police UI.

const TITLE_FONT := "res://assets/ui/fonts/title.ttf"
const UI_FONT := "res://assets/ui/fonts/ui.ttf"

const GOLD := Color("f5c542")
const RED := Color("e23b3b")
const GREEN := Color("3fbf5a")
const BLUE := Color("3b7be2")
const NIGHT := Color("141b3a")
const CREAM := Color("fff6e0")

var title_font: Font
var ui_font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	title_font = _pixel_font(TITLE_FONT)
	ui_font = _pixel_font(UI_FONT)
	var t := Theme.new()
	if ui_font:
		t.default_font = ui_font
	t.default_font_size = 16   # multiple de 16 px (taille native de la police) = net
	get_tree().root.theme = t
	if ui_font:
		ThemeDB.fallback_font = ui_font   # police par défaut de TOUS les textes (HUD compris)
		ThemeDB.fallback_font_size = 16


## Police pixel nette (pas d'anticrénelage), avec repli système pour les lettres accentuées.
func _pixel_font(path: String) -> Font:
	if not ResourceLoader.exists(path):
		return null
	var f: FontFile = load(path).duplicate()
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var fb := SystemFont.new()
	fb.font_names = PackedStringArray(["Arial Rounded MT Bold", "Arial Black", "Helvetica Neue"])
	fb.font_weight = 800
	f.fallbacks = [fb]
	return f


# --- Textes ---

## Gros titre : couleur + contour épais + ombre portée.
func title_label(text: String, size: int, color: Color, outline := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if title_font:
		l.add_theme_font_override("font", title_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", outline)
	l.add_theme_constant_override("outline_size", maxi(4, size / 7))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", maxi(3, size / 14))
	return l


func text_label(text: String, size := 16, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ui_font:
		l.add_theme_font_override("font", ui_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("0b1024"))
	l.add_theme_constant_override("outline_size", 6)
	return l


# --- Boutons ---

## Gros bouton arrondi en relief : grossit au survol / focus manette, s'enfonce quand on appuie.
func button(text: String, color: Color, min_width := 320.0, font_size := 32, snow := true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 64)
	b.focus_mode = Control.FOCUS_ALL
	if title_font:
		b.add_theme_font_override("font", title_font)
	b.add_theme_font_size_override("font_size", font_size)
	for st in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, Color.WHITE)
	b.add_theme_color_override("font_outline_color", color.darkened(0.55))
	b.add_theme_constant_override("outline_size", 8)
	b.add_theme_stylebox_override("normal", _btn_box(color, 7))
	b.add_theme_stylebox_override("hover", _btn_box(color.lightened(0.15), 7, true))
	b.add_theme_stylebox_override("focus", _btn_box(color.lightened(0.15), 7, true))
	b.add_theme_stylebox_override("pressed", _btn_box(color.darkened(0.1), 2, true))
	b.add_theme_stylebox_override("hover_pressed", _btn_box(color.darkened(0.1), 2, true))
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	if snow:
		XmasTrim.attach(b, true, false, false, 18)   # neige sur le bouton
	b.mouse_entered.connect(func(): b.grab_focus())
	b.focus_entered.connect(func(): Sfx.play("ui_move", -6.0))
	b.pressed.connect(func(): Sfx.play("ui_select", -2.0))
	b.focus_entered.connect(func(): _pop(b, 1.08))
	b.focus_exited.connect(func(): _pop(b, 1.0))
	return b


func _btn_box(color: Color, depth: int, lit := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(18)
	s.border_color = GOLD if lit else color.darkened(0.35)
	s.set_border_width_all(4)
	s.border_width_bottom = 4 + depth       # le "relief" du bouton
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.content_margin_top = 10 + (7 - depth)  # le texte descend quand on appuie
	s.content_margin_bottom = 8
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, depth)
	return s


func _pop(c: Control, to: float) -> void:
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2(to, to), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Cartes ---

## Carte : fond nuit, bord doré, coins ronds, grosse ombre. Renvoie le VBox où mettre le contenu.
func card(parent: Control, min_size := Vector2(520, 0)) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_size
	var s := StyleBoxFlat.new()
	s.bg_color = Color(NIGHT, 0.97)
	s.set_corner_radius_all(26)
	s.border_color = GOLD
	s.set_border_width_all(5)
	s.shadow_color = Color(0, 0, 0, 0.6)
	s.shadow_size = 18
	s.shadow_offset = Vector2(0, 10)
	s.set_content_margin_all(34)
	s.content_margin_top = 44      # place pour la neige et le houx
	s.content_margin_bottom = 48   # place pour la guirlande
	panel.add_theme_stylebox_override("panel", s)
	center.add_child(panel)
	XmasTrim.attach(panel, true, true, true, 26)   # neige, houx, guirlande lumineuse
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	# entrée de la carte : petit rebond
	panel.resized.connect(func(): panel.pivot_offset = panel.size / 2.0)
	panel.scale = Vector2(0.85, 0.85)
	panel.modulate.a = 0.0
	var tw := panel.create_tween().set_parallel()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)
	return box


## Boutons centrés dans une carte, navigables à la manette (haut/bas) ; le premier prend le focus.
func add_buttons(box: VBoxContainer, buttons: Array) -> void:
	for b: Button in buttons:
		var row := CenterContainer.new()
		row.add_child(b)
		box.add_child(row)
	for i in buttons.size():
		var b: Button = buttons[i]
		b.focus_neighbor_top = b.get_path_to(buttons[wrapi(i - 1, 0, buttons.size())])
		b.focus_neighbor_bottom = b.get_path_to(buttons[wrapi(i + 1, 0, buttons.size())])
	if not buttons.is_empty():
		(buttons[0] as Button).call_deferred("grab_focus")


## Le stick et les touches du jeu (Z/S, ↑/↓) déplacent aussi le focus des menus.
func nav_input(event: InputEvent, root: Node) -> void:
	var f := root.get_viewport().gui_get_focus_owner()
	if f == null:
		return
	# (les flèches / la croix directionnelle / Entrée passent déjà par ui_up, ui_down, ui_accept)
	if event.is_action_pressed("move_up") and not event.is_action("ui_up"):
		var n := f.find_valid_focus_neighbor(SIDE_TOP)
		if n: n.grab_focus()
	elif event.is_action_pressed("crouch") and not event.is_action("ui_down"):
		var n := f.find_valid_focus_neighbor(SIDE_BOTTOM)
		if n: n.grab_focus()
	elif event.is_action_pressed("confirm") and not event.is_action("ui_accept") and f is Button:
		(f as Button).pressed.emit()
