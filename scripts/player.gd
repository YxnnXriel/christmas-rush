extends CharacterBody2D
## Contrôleur de plateforme 2D (vue de côté), clavier + manette PS4, pour n'importe quel
## personnage PixelLab décrit par un JSON (choisi dans le menu via GameState).
## Une animation absente est remplacée (FALLBACK) ou l'action se fait sans animation.

signal inventory_changed(items: Array)
signal slowed                       ## touché par un objet

@export_file("*.json") var character_config := "res://assets/characters/santa/santa.json"
@export var controlled := true          ## false = pas de manette/clavier (cible d'entraînement)
@export var patrol := Vector2.ZERO      ## si non contrôlé : va-et-vient entre x=patrol.x et x=patrol.y
var character_override := ""            ## force un perso (sinon celui choisi dans le menu)
var brain: Node = null                  ## AIBrain : si présent, c'est lui qui "tient la manette"
var frozen := false                     ## entrées bloquées (compte à rebours, fin de course)
@export var speed_mult := 1.0           ## multiplicateur de vitesse (difficulté des IA)
@export var size_mult := 1.0            ## agrandit le perso (sprite + collision), ex. arène

@export_group("Déplacement")
@export var slow_walk_speed := 45.0   ## stick à peine poussé
@export var walk_speed := 85.0
@export var run_speed := 155.0
@export var crouch_speed := 35.0
@export var ground_accel := 900.0
@export var ground_friction := 1200.0
@export var air_accel := 650.0

@export_group("Saut")
@export var gravity := 1100.0
@export var max_fall_speed := 520.0
@export var jump_velocity := -390.0
@export var long_jump_speed := 230.0     ## vitesse horizontale du saut long
@export var long_jump_velocity := -360.0 ## impulsion verticale du saut long
@export var jump_cut := 0.45         ## relâcher Croix tôt = saut plus court
@export var coyote_time := 0.10       ## on peut encore sauter juste après le bord
@export var jump_buffer := 0.12       ## appui mémorisé juste avant d'atterrir
@export var hard_fall_height := 140.0 ## au-delà : chute lourde -> se relève

@export_group("Échelle")
@export var climb_speed := 95.0        ## vitesse de grimpe (stick à fond)

@export_group("Objets")
@export var throw_velocity := Vector2(460, -50)  ## tir tendu, presque horizontal (on vise les joueurs)
@export var pick_range := 30.0

const STICK_SLOW := 0.55        # stick poussé à moins de 55 % : marche lente
const CROUCH_THRESHOLD := 0.6   # stick vers le bas à plus de 60 % : accroupi
const MOVE_EPSILON := 8.0

enum Action { NONE, TRANSITION, PICK_UP, THROW, GET_UP }

## Animation de remplacement quand un rôle n'existe pas pour ce personnage
const FALLBACK := {
	"run": "walk", "walk": "idle", "long_jump": "jump", "jump": "idle",
	"long_land": "land", "land": "idle",
}

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D

var cfg: Dictionary
var facing := "east"
var action := Action.NONE
var crouching := false
var long_jump := false
var coyote := 0.0
var buffer := 0.0
var fall_top_y := 0.0
var pad_launched := false       # éjecté par un tremplin : pas de "chute lourde" à l'atterrissage
var was_on_floor := true
var role := ""                  # rôle d'animation affiché (idle, walk...)
var inventory: Array[String] = []  # objets ramassés (le dernier ramassé est lancé en premier)
var slow_factor := 1.0              # < 1 quand on a été touché
var slow_timer := 0.0
var _patrol_dir := 1.0
var climbing := false
var _jump_cut_done := false
var ladder: Ladder = null
var body_size := Vector2.ZERO   # largeur/hauteur de la collision (capsule)


func _ready() -> void:
	if character_override != "":
		character_config = character_override
	elif GameState.character_config != "":
		character_config = GameState.character_config
	add_to_group("character")
	cfg = JSON.parse_string(FileAccess.get_file_as_string(character_config))
	var folder := character_config.get_base_dir()
	sprite.sprite_frames = PixelLabLoader.build(folder, cfg)
	sprite.scale = Vector2.ONE * float(cfg.get("scale", 1.0)) * size_mult
	_fit_body(PixelLabLoader.used_rect(folder, facing), PixelLabLoader.foot_offset(folder, cfg))
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(_on_animation_finished)
	_play("idle")
	inventory_changed.emit.call_deferred(inventory)


## Origine du nœud = pieds du perso ; collision ajustée à la silhouette (échelle comprise).
## Capsule (bas arrondi) et non rectangle : au bord d'une plateforme le perso glisse et tombe
## dès que ses pieds sont dans le vide, au lieu de tenir sur 1 px de sa boîte.
func _fit_body(used: Rect2i, foot_offset: float) -> void:
	sprite.centered = true
	sprite.offset = Vector2(0, foot_offset)
	var k := sprite.scale.y
	body_size = Vector2(maxf(round(used.size.x * 0.55 * k), 16.0), round(used.size.y * 0.85 * k))
	var capsule := CapsuleShape2D.new()
	capsule.radius = body_size.x / 2.0
	capsule.height = maxf(body_size.y, body_size.x)
	body_shape.shape = capsule
	body_shape.position = Vector2(0, -capsule.height / 2.0)


func _physics_process(delta: float) -> void:
	_update_slow(delta)
	if climbing:
		_climb(delta)
		return
	var on_floor := is_on_floor()
	var axis := _axis()
	var locked := action in [Action.PICK_UP, Action.THROW, Action.GET_UP]

	# --- Échelle : haut devant une échelle = monter ; bas en haut d'une échelle = descendre ---
	var near: Ladder = _find_ladder() if has_role("climb") and not locked else null
	if near:
		var r := near.get_rect()
		var up := _strength("move_up") >= 0.5
		var down := _strength("crouch") >= CROUCH_THRESHOLD
		if (up and global_position.y > r.position.y + 2.0) or (down and on_floor and global_position.y <= r.position.y + 4.0):
			_start_climb(near)
			return
	# Croix / Espace, ou Z / ↑ au clavier quand il n'y a pas d'échelle
	var jump_pressed := _just("jump") or (near == null and _just("up_jump"))

	coyote = coyote_time if on_floor else maxf(coyote - delta, 0.0)
	buffer = jump_buffer if jump_pressed else maxf(buffer - delta, 0.0)

	if not on_floor:
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)

	# --- Accroupi ---
	var want_crouch := on_floor and not locked and has_role("crouch_walk") \
		and _strength("crouch") >= CROUCH_THRESHOLD
	if want_crouch and not crouching:
		crouching = true
		action = Action.NONE
	elif not want_crouch and crouching:
		crouching = false

	# --- Horizontal ---
	var target := 0.0
	if not locked and absf(axis) > 0.0:
		facing = "east" if axis > 0.0 else "west"
		var speed := walk_speed
		if crouching:
			speed = crouch_speed
		elif _held("run"):
			speed = run_speed
		elif absf(axis) < STICK_SLOW:
			speed = slow_walk_speed
		target = signf(axis) * speed * slow_factor * speed_mult
	# Saut long : l'élan est conservé en l'air (on peut seulement freiner en poussant à l'opposé)
	if long_jump and not on_floor and (axis == 0.0 or signf(axis) == signf(velocity.x)):
		target = signf(velocity.x) * long_jump_speed
	var accel := air_accel
	if on_floor:
		accel = ground_accel if target != 0.0 else ground_friction
	velocity.x = move_toward(velocity.x, target, accel * delta)

	# --- Saut ---
	if buffer > 0.0 and coyote > 0.0 and not locked:
		buffer = 0.0
		coyote = 0.0
		crouching = false
		action = Action.NONE
		# En pleine course -> saut long (Running_Jump), sinon saut normal (Jumping)
		_jump_cut_done = false
		long_jump = absf(velocity.x) > (walk_speed + run_speed) / 2.0
		if is_human():
			Sfx.play("jump", -4.0, 0.06)
		if long_jump:
			velocity.x = signf(velocity.x) * long_jump_speed
			velocity.y = long_jump_velocity
		else:
			velocity.y = jump_velocity
	# Saut normal : relâcher tôt = saut plus court. Le saut long, lui, va toujours au bout.
	var jump_released: bool = (brain != null and not brain.held("jump") and not brain.just("jump")) if brain else (controlled and Input.is_action_just_released("jump"))
	if jump_released and velocity.y < 0.0 and not long_jump and not _jump_cut_done:
		_jump_cut_done = true
		velocity.y *= jump_cut

	# --- Actions (au sol, debout) ---
	if on_floor and not locked and not crouching:
		if _just("throw") and not inventory.is_empty():
			_start_action(Action.THROW, "throw")
		elif _just("pick_up"):
			_start_action(Action.PICK_UP, "pick_up")

	move_and_slide()
	if is_human():   # bruits de pas du joueur
		var on := is_on_floor() and not frozen and absf(velocity.x) > MOVE_EPSILON
		Sfx.set_steps(("run" if role == "run" else "walk") if on and role in ["run", "walk", "crouch_walk"] else "")

	# --- Suivi de chute / atterrissage ---
	if not is_on_floor():
		fall_top_y = position.y if was_on_floor else minf(fall_top_y, position.y)
	elif not was_on_floor:
		_on_landed(position.y - fall_top_y, axis)
	was_on_floor = is_on_floor()

	_update_animation()


func _on_landed(height: float, axis: float) -> void:
	if pad_launched:
		pad_launched = false
		height = 0.0
	var was_long := long_jump
	long_jump = false
	if height >= hard_fall_height:
		velocity.x = 0.0
		# Chute lourde : "fall" (perd l'équilibre, tombe, se relève) sinon "get_up"
		_start_action(Action.GET_UP, "fall" if has_role("fall") else "get_up")
		_rumble(0.8, 0.9, 0.3)
	elif axis == 0.0 and not crouching:
		action = Action.TRANSITION
		_play("long_land" if was_long else "land", true)
		_rumble(0.15, 0.3, 0.08)


func _update_animation() -> void:
	if action in [Action.PICK_UP, Action.THROW, Action.GET_UP]:
		return
	sprite.speed_scale = 1.0

	if not is_on_floor():
		action = Action.NONE
		var r := "long_jump" if long_jump and has_role("long_jump") else "jump"
		if not has_role(r) or not cfg.animations[r].has("air"):
			_play("idle")  # aucune anim de saut : pose de repos
			return
		var air: Array = cfg.animations[r].air
		var v0 := long_jump_velocity if long_jump else jump_velocity
		var t := clampf(inverse_lerp(v0, -v0 * 0.6, velocity.y), 0.0, 1.0)
		_hold(r, roundi(lerpf(air[0], air[1], t)))
		return

	var speed := absf(velocity.x)
	var moving := speed > MOVE_EPSILON

	# Accroupi : Walking_forward pour tout (en avançant = anim, à l'arrêt = pose basse fixe)
	if crouching:
		if moving:
			_play("crouch_walk")
		else:
			_hold("crouch_walk", 0)
		return

	if action == Action.TRANSITION:
		if not moving:
			return  # laisse finir la réception / le relevé
		action = Action.NONE

	if not moving:
		_play("idle")
	elif speed > (walk_speed + run_speed) / 2.0:
		_play("run")
		if has_role("run"):
			sprite.speed_scale = clampf(speed / run_speed, 0.6, 1.2)
		else:  # pas d'anim de course : la marche accélérée
			sprite.speed_scale = clampf(speed / walk_speed, 1.0, 2.0)
	else:
		_play("walk")
		sprite.speed_scale = clampf(speed / walk_speed, 0.5, 1.3)


func _start_action(a: Action, r: String) -> void:
	if not has_role(r):
		# Pas d'animation pour cette action : effet immédiat, sans bloquer le joueur
		match a:
			Action.THROW: _throw_item()
			Action.PICK_UP: _grab_item()
		return
	action = a
	sprite.speed_scale = 1.0
	_play(r, true)


func _on_frame_changed() -> void:
	if action == Action.THROW and sprite.frame == int(cfg.animations.throw.release_frame):
		_throw_item()
	elif action == Action.PICK_UP and sprite.frame == int(cfg.animations.pick_up.grab_frame):
		_grab_item()


func _on_animation_finished() -> void:
	if action != Action.NONE:
		action = Action.NONE


func _throw_item() -> void:
	if inventory.is_empty():
		return
	var it := Item.create(inventory.pop_back())
	inventory_changed.emit(inventory)
	var dir := 1.0 if facing == "east" else -1.0
	var h: float = body_size.y
	it.position = global_position + Vector2(dir * 12.0, -h * 0.65)  # à hauteur de poitrine
	get_parent().add_child(it)
	it.launch(self, Vector2(throw_velocity.x * dir + velocity.x * 0.5, throw_velocity.y))
	Sfx.play("throw", 0.0 if is_human() else -8.0, 0.08)
	_rumble(0.2, 0.5, 0.1)


func _grab_item() -> void:
	var dir := 1.0 if facing == "east" else -1.0
	var hand := global_position + Vector2(dir * 10.0, -6.0)
	var best: Item = null
	var best_d := pick_range
	for node in get_tree().get_nodes_in_group("item"):
		var it := node as Item
		var d := it.global_position.distance_to(hand)
		if d < best_d and it.can_be_picked():
			best = it
			best_d = d
	if best:
		inventory.append(best.kind)
		best.queue_free()
		Sfx.play("pickup", 0.0 if is_human() else -10.0, 0.05)
		inventory_changed.emit(inventory)
		_rumble(0.3, 0.2, 0.08)


# --- Échelle ---

func _find_ladder() -> Ladder:
	for node in get_tree().get_nodes_in_group("ladder"):
		var l := node as Ladder
		var r := l.get_rect()
		if absf(global_position.x - r.get_center().x) <= r.size.x * 0.5 + 14.0 \
				and global_position.y >= r.position.y - 2.0 and global_position.y <= r.end.y + 2.0:
			return l
	return null


func _start_climb(l: Ladder) -> void:
	climbing = true
	ladder = l
	velocity = Vector2.ZERO
	action = Action.NONE
	crouching = false
	long_jump = false
	global_position.x = l.get_rect().get_center().x
	sprite.flip_h = false
	sprite.speed_scale = 1.0
	sprite.play("climb_north")
	role = "climb"


func _climb(delta: float) -> void:
	var r := ladder.get_rect()
	# analogique : plus le stick est poussé, plus on grimpe vite
	var v := _strength("crouch") - _strength("move_up")
	if absf(v) < 0.2:
		v = 0.0
	global_position.y += v * climb_speed * slow_factor * delta
	if v == 0.0:
		sprite.pause()
	else:
		sprite.speed_scale = absf(v)
		if not sprite.is_playing():
			sprite.play()
	if _just("jump"):   # sauter de l'échelle
		var axis := _axis()
		_stop_climb()
		velocity = Vector2(axis * walk_speed, jump_velocity * 0.7)
		if axis != 0.0:
			facing = "east" if axis > 0.0 else "west"
	elif global_position.y <= r.position.y:     # arrivé en haut : sur la plateforme
		global_position.y = r.position.y
		_stop_climb()
	elif global_position.y >= r.end.y:          # arrivé en bas : au sol
		global_position.y = r.end.y
		_stop_climb()


func _stop_climb() -> void:
	climbing = false
	ladder = null
	velocity = Vector2.ZERO
	sprite.speed_scale = 1.0
	fall_top_y = global_position.y   # pas de "chute lourde" en quittant l'échelle
	was_on_floor = false
	_play("idle", true)


# --- Ralentissement (touché par un objet) ---

func apply_slow(factor: float, duration: float) -> void:
	slow_factor = minf(slow_factor, factor)
	slow_timer = maxf(slow_timer, duration)
	Sfx.play("hit_" + character_config.get_base_dir().get_file(), 0.0 if is_human() else -4.0, 0.04)
	sprite.modulate = Color(0.55, 0.75, 1.35)   # teinte glacée pendant le ralentissement
	slowed.emit()
	_rumble(0.6, 0.6, 0.2)


## Le joueur humain (pas une IA ni une cible d'entraînement) : lui seul a les pas et le saut sonores.
func is_human() -> bool:
	return controlled and brain == null


func _exit_tree() -> void:
	if is_human():
		Sfx.set_steps("")


func is_slowed() -> bool:
	return slow_timer > 0.0


func _update_slow(delta: float) -> void:
	if slow_timer <= 0.0:
		return
	slow_timer -= delta
	if slow_timer <= 0.0:
		slow_factor = 1.0
		sprite.modulate = Color.WHITE


# --- Entrées : manette/clavier si contrôlé, sinon petite IA de patrouille ---

func _axis() -> float:
	if frozen:
		return 0.0
	if brain:
		return brain.axis()
	if controlled:
		return Input.get_axis("move_left", "move_right")
	if patrol == Vector2.ZERO:
		return 0.0
	if position.x <= patrol.x:
		_patrol_dir = 1.0
	elif position.x >= patrol.y:
		_patrol_dir = -1.0
	return _patrol_dir


func _just(a: String) -> bool:
	if frozen:
		return false
	if brain:
		return brain.just(a)
	return controlled and Input.is_action_just_pressed(a)


func _held(a: String) -> bool:
	if frozen:
		return false
	if brain:
		return brain.held(a)
	return controlled and Input.is_action_pressed(a)


func _strength(a: String) -> float:
	if frozen:
		return 0.0
	if brain:
		return brain.strength(a)
	return Input.get_action_strength(a) if controlled else 0.0


# --- Animation helpers ---

## Nom d'animation pour la direction actuelle ; à défaut, l'autre côté retourné.
func _resolve(r: String) -> String:
	if not has_role(r) and FALLBACK.has(r):
		return _resolve(FALLBACK[r])
	var anim := r + "_" + facing
	if sprite.sprite_frames.has_animation(anim):
		sprite.flip_h = false
		return anim
	var other := r + "_" + ("west" if facing == "east" else "east")
	if sprite.sprite_frames.has_animation(other):
		sprite.flip_h = true
		return other
	return ""


func has_role(r: String) -> bool:
	var f := sprite.sprite_frames
	return f.has_animation(r + "_east") or f.has_animation(r + "_west") or f.has_animation(r + "_north")


func _play(r: String, restart := false) -> void:
	var anim := _resolve(r)
	if anim == "":
		return
	role = r
	if restart or sprite.animation != anim:
		sprite.play(anim)
	elif not sprite.is_playing() and sprite.sprite_frames.get_animation_loop(anim):
		sprite.play(anim)


func _hold(r: String, frame: int) -> void:
	var anim := _resolve(r)
	if anim == "":
		return
	role = r
	if sprite.animation != anim or sprite.is_playing():
		sprite.stop()
		sprite.animation = anim
	sprite.frame = frame


func _rumble(weak: float, strong: float, duration: float) -> void:
	if not controlled:
		return
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, weak, strong, duration)


func debug_state() -> String:
	if climbing:
		return "grimpe"
	if not is_on_floor():
		return "saut long" if long_jump else "saut"
	return role
