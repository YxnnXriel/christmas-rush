class_name GameMenu
extends CanvasLayer
## Menus pendant une partie (cartes de Noël, manette + clavier) :
##  - PAUSE (Options / Échap) : Reprendre, Recommencer, Menu principal
##  - fin de niveau : titre, sous-titre et boutons fournis par la partie
## Fonctionne jeu en pause (process_mode ALWAYS).

signal closed

const TITLE_SCENE := "res://scenes/title.tscn"

var root: Control
var is_open := false
var is_result := false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


## Pause : fige le jeu et montre la carte.
func open_pause() -> void:
	if is_open:
		return
	get_tree().paused = true
	var box := _open()
	box.add_child(UI.title_label("PAUSE", 64, UI.GOLD, Color("5a3a08")))
	box.add_child(UI.text_label("Le Père Noël reprend son souffle...", 16, Color("c8d2f0")))
	var resume := UI.button("REPRENDRE", UI.GREEN)
	resume.pressed.connect(close)
	var restart := UI.button("RECOMMENCER", UI.BLUE)
	restart.pressed.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene())
	var quit := UI.button("MENU PRINCIPAL", UI.RED)
	quit.pressed.connect(func(): go_to(TITLE_SCENE))
	UI.add_buttons(box, [resume, restart, quit])


## Fin de niveau : actions = [[texte, couleur, Callable], ...]
func open_result(title: String, title_color: Color, subtitle: String, actions: Array) -> void:
	_close_now()
	is_result = true
	var box := _open()
	box.add_child(UI.title_label(title, 48, title_color))
	if subtitle != "":
		box.add_child(UI.text_label(subtitle, 16, UI.CREAM))
	var buttons := []
	for a in actions:
		var b := UI.button(a[0], a[1])
		b.pressed.connect(a[2])
		buttons.append(b)
	UI.add_buttons(box, buttons)


func close() -> void:
	if not is_open or is_result:
		return
	_close_now()
	get_tree().paused = false
	closed.emit()


func go_to(scene: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(scene)


func _open() -> VBoxContainer:
	is_open = true
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.09, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	dim.create_tween().tween_property(dim, "color:a", 0.6, 0.15)
	return UI.card(root)


func _close_now() -> void:
	if root:
		root.queue_free()
		root = null
	is_open = false
	is_result = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if not is_open:
			open_pause()
		elif not is_result:
			close()
		get_viewport().set_input_as_handled()
		return
	if is_open:
		if event.is_action_pressed("ui_cancel") and not is_result:
			close()
			get_viewport().set_input_as_handled()
			return
		UI.nav_input(event, root)
