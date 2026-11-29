class_name Item
extends RigidBody2D
## Objet physique (sprite PixelLab de assets/objects/<kind>/) qu'on ramasse puis qu'on lance
## sur les autres joueurs : en vol il est "armé" et ralentit le premier joueur touché.

const DIR := "res://assets/objects"
const PICKABLE_DELAY := 0.4
const DRAW_SCALE := 0.5          # caméra x2 -> l'image est affichée pixel pour pixel
const DEFAULT_SCREEN_PX := 20    # taille à l'écran (plus grand côté) si le JSON ne dit rien
const FLIGHT_GRAVITY := 0.35     # tir tendu : peu de gravité pendant le vol
const LAYER_WORLD := 1
const LAYER_CHARACTERS := 2
const LAYER_ITEMS := 4

static var _cache := {}
static var world_scale := 1.0           ## taille des objets dans le monde (arène : plus gros, mieux visibles)
static var vanish_after_throw := false  ## arène : un objet lancé disparaît à son premier impact

var kind := ""
var age := 0.0
var armed := false               # en vol après un lancer : peut toucher un joueur
var thrower: Node = null
var _info: Dictionary


static func create(k: String) -> Item:
	var it := Item.new()
	it.kind = k
	return it


static func kinds() -> PackedStringArray:
	return DirAccess.get_directories_at(DIR)


## Image réduite, nom, effet de ralentissement d'un objet (mis en cache).
static func info(k: String) -> Dictionary:
	var key := "%s@%s" % [k, world_scale]
	if _cache.has(key):
		return _cache[key]
	var folder := DIR.path_join(k)
	var cfg = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(k + ".json")))
	if not cfg is Dictionary:
		cfg = {}
	var src: Texture2D = load(folder.path_join("rotations").path_join(cfg.get("sprite", "south") + ".png"))
	var img := src.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img = img.get_region(img.get_used_rect())          # on enlève le vide autour
	var target := float(cfg.get("screen_px", DEFAULT_SCREEN_PX))
	var f := target / maxf(img.get_width(), img.get_height())
	if f < 1.0:
		img.resize(maxi(1, roundi(img.get_width() * f)), maxi(1, roundi(img.get_height() * f)), Image.INTERPOLATE_LANCZOS)
	var d := {
		"name": cfg.get("name", k),
		"tex": ImageTexture.create_from_image(img),
		"size": Vector2(img.get_size()) * DRAW_SCALE * world_scale,   # taille dans le monde
		"slow_factor": float(cfg.get("slow_factor", 0.45)),
		"slow_time": float(cfg.get("slow_time", 1.5)),
	}
	_cache[key] = d
	return d


func _ready() -> void:
	add_to_group("item")
	collision_layer = LAYER_ITEMS
	collision_mask = LAYER_WORLD | LAYER_ITEMS
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.25
	physics_material_override.friction = 1.0
	physics_material_override.rough = true
	linear_damp = 1.5      # rebondit puis s'immobilise vite
	angular_damp = 4.0
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY   # ne traverse pas un joueur à grande vitesse
	body_entered.connect(_on_body_entered)
	_info = Item.info(kind)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = maxf(maxf(_info.size.x, _info.size.y) * 0.45, 2.5)
	shape.shape = circle
	add_child(shape)
	queue_redraw()


## Lancer : à appeler après add_child.
func launch(from: Node, vel: Vector2) -> void:
	thrower = from
	armed = true
	age = 0.0
	gravity_scale = FLIGHT_GRAVITY
	linear_damp = 0.0
	collision_mask = LAYER_WORLD | LAYER_ITEMS | LAYER_CHARACTERS
	if from is PhysicsBody2D:
		add_collision_exception_with(from)
	linear_velocity = vel
	angular_velocity = signf(vel.x) * 12.0


func _physics_process(delta: float) -> void:
	age += delta
	if vanish_after_throw and armed and age > 2.5:   # n'a rien touché : disparaît aussi
		_disarm()
	elif global_position.y > 4000.0:                  # tombé hors de la carte
		queue_free()


func _on_body_entered(body: Node) -> void:
	if not armed:
		return
	_disarm()
	if body != thrower and body.has_method("apply_slow"):
		body.apply_slow(_info.slow_factor, _info.slow_time)
		linear_velocity = Vector2(-linear_velocity.x * 0.25, -120.0)   # rebondit sur la cible


## Après le premier impact : redevient un objet au sol, ramassable, qui ne gêne plus les joueurs.
func _disarm() -> void:
	armed = false
	if vanish_after_throw:
		_vanish()
		return
	gravity_scale = 1.0
	linear_damp = 1.5
	collision_mask = LAYER_WORLD | LAYER_ITEMS


## Petit "pouf" puis disparition (l'objet lancé est consommé).
func _vanish() -> void:
	set_deferred("freeze", true)
	collision_layer = 0
	collision_mask = 0
	remove_from_group("item")
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.6, 1.6), 0.18)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.18)
	tw.tween_callback(queue_free)


func can_be_picked() -> bool:
	return not armed and age >= PICKABLE_DELAY


func display_name() -> String:
	return _info.get("name", kind)


func _draw() -> void:
	if _info.is_empty():
		return
	var size: Vector2 = _info.size
	draw_texture_rect(_info.tex, Rect2(-size / 2.0, size), false)
