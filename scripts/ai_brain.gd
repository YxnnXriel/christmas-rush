class_name AIBrain
extends Node
## Cerveau d'un adversaire : fournit au joueur (player.gd) des entrées "virtuelles" comme une manette.
## Il suit le plus court chemin vers la porte (NavGraph), ramasse des objets et lapide le rival.

const T := LevelMap.TILE

var body: CharacterBody2D          # le perso piloté
var nav: NavGraph
var goal := Vector2i(-1, -1)       # case de la porte
var rival: CharacterBody2D         # le joueur humain (cible préférée des lancers)
var rivals: Array = []             # tous les autres persos (on se bat aussi entre IA)
var door_goal := Vector2i(-1, -1)  # la porte (goal peut devenir un objet le temps d'aller le chercher)
var _hunt_t := 0.0                 # temps passé à chercher des munitions
var _hunt_cd := 0.0
var _dodge_cd := 0.0
var aggression := 1.0              # plus haut = lance plus souvent

var path: Array = []
var step := 0
var _axis := 0.0
var _just := {}
var _held := {}
var _strength := {}
var _repath_t := 0.0
var _stuck_t := 0.0
var _last_x := 0.0
var _throw_cd := 0.0
var _jumping := false


func _ready() -> void:
	process_physics_priority = -10   # décide avant que le perso bouge
	_throw_cd = randf_range(0.8, 2.0)


# --- Interface lue par player.gd ---
func axis() -> float: return _axis
func just(a: String) -> bool: return _just.get(a, false)
func held(a: String) -> bool: return _held.get(a, false)
func strength(a: String) -> float: return _strength.get(a, 0.0)


func set_goal(cell: Vector2i) -> void:
	door_goal = cell
	goal = cell
	_hunt_t = 0.0
	path = []


func _physics_process(delta: float) -> void:
	_axis = 0.0
	_just.clear()
	_held.clear()
	_strength.clear()
	if body == null or nav == null or body.frozen or goal.x < 0:
		return
	if body.action in [2, 3, 4]:   # ramasse / lance / se relève : on attend
		return
	_throw_cd -= delta
	_repath_t -= delta
	_hunt_cd -= delta
	_dodge_cd -= delta

	if body.climbing:
		_drive_ladder()
		return

	if body.is_on_floor():
		if _try_dodge() or _try_harass() or _try_pickup():
			return
		_update_hunt(delta)
		var here := nav.node_at(body.global_position)
		if path.is_empty() or _repath_t <= 0.0:
			_repath(here)
		elif step < path.size() and here == path[step].to:
			step += 1
		elif step > 0 and step < path.size() and here != path[step - 1].to and here != path[step].to:
			_repath(here)    # sorti du chemin (poussé, tombé...)
		_jumping = false
	if step >= path.size():
		return
	_drive(path[step], delta)


func _repath(here: Vector2i) -> void:
	path = nav.find_path(here, goal)
	step = 0
	_repath_t = 1.5


func _drive(e: Dictionary, delta: float) -> void:
	var pos := body.global_position
	var tx: float = e.to.x * T + T / 2.0
	var dx := tx - pos.x
	var type: String = e.type
	# On court partout... sauf juste avant un saut vers le haut : en pleine course le jeu
	# fait un saut long (plus plat) qui n'atteint pas la plateforme du dessus.
	var run: bool = type in ["walk", "drop", "long_jump"] or (type == "jump" and e.to.y >= _cell_y())
	for k in range(step, mini(step + 3, path.size())):
		var nk: Dictionary = path[k]
		if nk.type in ["ladder_up", "ladder_down"]:
			run = false
			break
		if nk.type == "jump" and nk.to.y < (path[k - 1].to.y if k > 0 else _cell_y()):
			var from_x: float = (path[k - 1].to.x if k > 0 else floori(pos.x / T)) * T + T / 2.0
			if absf(from_x - pos.x) < T * 1.6 or k == step:
				run = false
			break
	_held["run"] = run

	match type:
		"ladder_up", "ladder_down":
			var lx: float = e.ladder.position.x
			if absf(lx - pos.x) > 5.0:
				_axis = signf(lx - pos.x)
				_held["run"] = false
			else:
				_strength["move_up" if type == "ladder_up" else "crouch"] = 1.0
		"jump", "long_jump":
			if body.is_on_floor():
				var from_x := pos.x
				if step > 0:
					from_x = path[step - 1].to.x * T + T / 2.0
				var dir := signf(tx - from_x)
				if dir == 0.0 or absf(dx) < 6.0:
					# sauter tout droit (planche au-dessus)
					if absf(dx) > 4.0:
						_axis = signf(dx)
					else:
						_just["jump"] = true
						_jumping = true
				else:
					_axis = dir
					var takeoff := from_x + dir * 10.0
					if (pos.x - takeoff) * dir >= 0.0 or absf(dx) < T * 1.2:
						_just["jump"] = true
						_jumping = true
			else:
				_axis = signf(dx) if absf(dx) > 3.0 else 0.0
				_held["jump"] = true
		_:  # walk, drop
			_axis = signf(dx) if absf(dx) > 3.0 else 0.0
	if not body.is_on_floor():
		_axis = signf(dx) if absf(dx) > 3.0 else 0.0
		if _jumping:
			_held["jump"] = true   # garder le bouton : saut à pleine hauteur

	# coincé : petit saut, puis recalcul du chemin
	if body.is_on_floor() and _axis != 0.0 and absf(pos.x - _last_x) < 0.5:
		_stuck_t += delta
		if _stuck_t > 0.6:
			_just["jump"] = true
			_jumping = true
		if _stuck_t > 2.0:
			_stuck_t = 0.0
			_repath_t = 0.0
	else:
		_stuck_t = 0.0
	_last_x = pos.x


func _cell_y() -> int:
	return roundi(body.global_position.y / T)


func _straight_ahead() -> int:
	var n := 0
	var dir := 0
	for k in range(step, path.size()):
		if path[k].type != "walk":
			break
		var d: int = signi(path[k].to.x - (path[k - 1].to.x if k > 0 else path[k].to.x - 1))
		if dir == 0:
			dir = d
		elif d != dir:
			break
		n += 1
	return n


func _drive_ladder() -> void:
	if step < path.size() and path[step].type == "ladder_down":
		_strength["crouch"] = 1.0
	else:
		_strength["move_up"] = 1.0


## Combat : vise l'adversaire le plus proche à peu près à notre hauteur (le joueur en priorité).
func _try_harass() -> bool:
	if body.inventory.is_empty() or _throw_cd > 0.0:
		return false
	var best: CharacterBody2D = null
	var best_score := INF
	for r in rivals:
		var o := r as CharacterBody2D
		if o == null or not is_instance_valid(o) or o.climbing:
			continue
		var d := o.global_position - body.global_position
		if absf(d.y) > 40.0 or absf(d.x) > 380.0 or absf(d.x) < 18.0:
			continue
		var score := absf(d.x) * (0.6 if o == rival else 1.0)
		if o.is_slowed():
			score *= 1.6   # déjà ralenti : on préfère quelqu'un d'autre
		if score < best_score:
			best_score = score
			best = o
	if best == null:
		return false
	body.facing = "east" if best.global_position.x > body.global_position.x else "west"
	_just["throw"] = true
	_throw_cd = randf_range(0.7, 1.5) / aggression
	return true


## Esquive : un objet lancé arrive droit sur nous -> on saute.
func _try_dodge() -> bool:
	if _dodge_cd > 0.0:
		return false
	for node in body.get_tree().get_nodes_in_group("item"):
		var it := node as Item
		if not it.armed or it.thrower == body:
			continue
		var rel := body.global_position + Vector2(0, -20) - it.global_position
		if absf(rel.y) < 40.0 and absf(rel.x) < 120.0 and signf(it.linear_velocity.x) == signf(rel.x) and randf() < 0.65 * aggression:
			_just["jump"] = true
			_jumping = true
			_dodge_cd = 1.2
			return true
	_dodge_cd = 0.15   # pas de menace : on revérifie bientôt
	return false


## Munitions : sans objet, on fait un détour vers un objet ou une boîte mystère proche,
## puis on reprend la course vers la porte.
func _update_hunt(delta: float) -> void:
	if goal != door_goal:
		_hunt_t += delta
		if not body.inventory.is_empty() or _hunt_t > 4.0:
			goal = door_goal
			path = []
			_hunt_cd = 2.0
		return
	if not body.inventory.is_empty() or _hunt_cd > 0.0:
		return
	_hunt_cd = 0.8
	var best := Vector2i(-1, -1)
	var best_d := 280.0
	for node in body.get_tree().get_nodes_in_group("item") + body.get_tree().get_nodes_in_group("mystery_box"):
		var n := node as Node2D
		if n is Item and not (n as Item).can_be_picked():
			continue
		if n is MysteryBox and not (n as MysteryBox).landed:
			continue
		var d := n.global_position.distance_to(body.global_position)
		if d < best_d:
			var cell := nav.node_at(n.global_position)
			if cell != Vector2i(-1, -1):
				best = cell
				best_d = d
	if best != Vector2i(-1, -1):
		goal = best
		_hunt_t = 0.0
		path = []


## Ramasse un objet tout proche (on en garde jusqu'à 3).
func _try_pickup() -> bool:
	if body.inventory.size() >= 3:
		return false
	for node in body.get_tree().get_nodes_in_group("item"):
		var it := node as Item
		var d := it.global_position - body.global_position
		if absf(d.x) < 24.0 and absf(d.y) < 28.0 and it.can_be_picked() and it.linear_velocity.length() < 20.0:
			body.facing = "east" if d.x >= 0.0 else "west"
			_just["pick_up"] = true
			return true
	return false
