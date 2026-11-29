extends Node
## Déclare les actions d'entrée au démarrage : clavier + manette PS4 (DualShock 4).
## Touches clavier "physiques" : mêmes positions en AZERTY et en QWERTY.
##
## Boutons PS4 dans Godot : Croix = JOY_BUTTON_A, Rond = JOY_BUTTON_B,
## Carré = JOY_BUTTON_X, Triangle = JOY_BUTTON_Y, L1 = JOY_BUTTON_LEFT_SHOULDER, R1 = JOY_BUTTON_RIGHT_SHOULDER.

const DEADZONE := 0.2


func _ready() -> void:
	# Codes "physiques" = position QWERTY. Sur un clavier AZERTY ça donne :
	#   KEY_A -> Q   KEY_W -> Z   KEY_Q -> A   (S, D, E, F identiques)
	_add("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)      # Q / ←
	_add("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)    # D / →
	_add("crouch", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)          # S / ↓
	_add("jump", [KEY_SPACE], [JOY_BUTTON_A])                                # Espace — Croix
	_add("move_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)  # Z / ↑ — haut (grimper)
	_add("up_jump", [KEY_W, KEY_UP], [])                                     # Z / ↑ hors échelle = sauter
	_add("run", [KEY_SHIFT], [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER])      # Shift — Carré / R1
	_add("throw", [KEY_Q, KEY_F, KEY_J], [JOY_BUTTON_B])                     # A / F / J — Rond
	_add("pick_up", [KEY_E, KEY_K], [JOY_BUTTON_Y])                          # E / K — Triangle
	_add("menu", [KEY_ESCAPE, KEY_TAB], [JOY_BUTTON_START, JOY_BUTTON_BACK])   # Échap / Tab — Options / Share
	_add("confirm", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE], [JOY_BUTTON_A])     # Entrée / Espace — Croix


	load_pad_bindings()


# --- Manette : boutons modifiables depuis le menu "MANETTE", sauvegardés dans user:// ---

const SAVE_PATH := "user://controls.cfg"
## Actions qu'on peut réassigner, avec leur bouton PS4 par défaut (le 1er de la liste)
const REBINDABLE := {
	"jump": ["SAUTER", [JOY_BUTTON_A]],
	"run": ["COURIR", [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER]],
	"throw": ["LANCER", [JOY_BUTTON_B]],
	"pick_up": ["RAMASSER", [JOY_BUTTON_Y]],
	"menu": ["PAUSE", [JOY_BUTTON_START, JOY_BUTTON_BACK]],
}
const PS4_NAMES := {
	JOY_BUTTON_A: "Croix", JOY_BUTTON_B: "Rond", JOY_BUTTON_X: "Carré", JOY_BUTTON_Y: "Triangle",
	JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_START: "Options", JOY_BUTTON_BACK: "Share", JOY_BUTTON_GUIDE: "PS",
	JOY_BUTTON_TOUCHPAD: "Pavé tactile",
	JOY_BUTTON_DPAD_UP: "Croix ↑", JOY_BUTTON_DPAD_DOWN: "Croix ↓", JOY_BUTTON_DPAD_LEFT: "Croix ←", JOY_BUTTON_DPAD_RIGHT: "Croix →",
}


static func button_name(b: int) -> String:
	return PS4_NAMES.get(b, "Bouton %d" % b)


## Boutons manette actuellement liés à une action.
static func pad_buttons(action: String) -> Array[int]:
	var out: Array[int] = []
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			out.append(e.button_index)
	return out


## Remplace les boutons manette d'une action par un seul bouton.
func set_pad_button(action: String, button: int) -> void:
	_set_pad(action, [button])
	save_pad_bindings()


func reset_pad_bindings() -> void:
	for a in REBINDABLE:
		_set_pad(a, REBINDABLE[a][1])
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _set_pad(action: String, buttons: Array) -> void:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			InputMap.action_erase_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)


func save_pad_bindings() -> void:
	var cfg := ConfigFile.new()
	for a in REBINDABLE:
		cfg.set_value("pad", a, pad_buttons(a))
	cfg.save(SAVE_PATH)


func load_pad_bindings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	for a in REBINDABLE:
		if cfg.has_section_key("pad", a):
			_set_pad(a, cfg.get_value("pad", a))


func _add(action: String, keys: Array, buttons: Array, axis := -1, axis_value := 0.0) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, DEADZONE)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	if axis >= 0:
		var e := InputEventJoypadMotion.new()
		e.axis = axis
		e.axis_value = axis_value
		InputMap.action_add_event(action, e)
