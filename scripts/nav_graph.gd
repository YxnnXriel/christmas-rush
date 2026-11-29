class_name NavGraph
extends RefCounted
## Graphe de déplacement d'un LevelMap pour les IA.
## Nœud = case où l'on tient debout. Arête = mouvement possible :
##   walk (marcher), jump (sauter : monter ou franchir un petit trou), long_jump (trou large, en courant),
##   drop (se laisser tomber), ladder_up / ladder_down (échelle).
## Portées calées sur la physique du joueur : saut ~69 px de haut (2 cases),
## ~2 cases en marchant, ~3 en courant, ~4-5 en saut long.

const T := LevelMap.TILE

var level: LevelMap
var edges := {}    # Vector2i -> Array[Dictionary] {to: Vector2i, type: String, cost: float, ladder: Ladder}


func _init(l: LevelMap) -> void:
	level = l
	_build()


func _build() -> void:
	var nodes: Array[Vector2i] = []
	for key in level.cells.keys() + level.extra_floor.keys():
		if level.is_standable(key.x, key.y) and not nodes.has(key):
			nodes.append(key)
	for n in nodes:
		edges[n] = []
	for n in nodes:
		_link(n)
	for l in level.ladders:
		var col := floori(l.position.x / T)
		var top := _nearest_node(Vector2i(col, roundi(l.position.y / T)))
		var bottom := _nearest_node(Vector2i(col, roundi((l.position.y + l.height) / T)))
		if top != Vector2i(-1, -1) and bottom != Vector2i(-1, -1) and top != bottom:
			var cost := (bottom.y - top.y) * 1.3
			edges[bottom].append({"to": top, "type": "ladder_up", "cost": cost, "ladder": l})
			edges[top].append({"to": bottom, "type": "ladder_down", "cost": cost, "ladder": l})


func _add(from: Vector2i, to: Vector2i, type: String, cost: float) -> void:
	for e in edges[from]:
		if e.to == to:
			if cost < e.cost:
				e.cost = cost
				e.type = type
			return
	edges[from].append({"to": to, "type": type, "cost": cost})


func _clear(c: int, r: int) -> bool:
	return not level.is_solid(c, r)


func _link(n: Vector2i) -> void:
	var c := n.x
	var r := n.y
	for d in [-1, 1]:
		# marcher / marche d'une case
		if level.is_standable(c + d, r):
			_add(n, Vector2i(c + d, r), "walk", 1.0)
		elif level.is_standable(c + d, r - 1) and _clear(c, r - 3):
			_add(n, Vector2i(c + d, r - 1), "jump", 2.5)
		elif level.is_standable(c + d, r + 1):
			_add(n, Vector2i(c + d, r + 1), "walk", 1.2)
		elif _clear(c + d, r) and _clear(c + d, r - 1):
			# bord : on se laisse tomber dans la colonne voisine
			for rr in range(r + 1, level.max_row + 1):
				if level.is_standable(c + d, rr):
					_add(n, Vector2i(c + d, rr), "drop", 1.0 + (rr - r) * 0.3)
					break
				if level.is_solid(c + d, rr):
					break
		# franchir un trou / sauter sur une plateforme plus loin
		for dx in range(2, 6):
			var tc: int = c + d * dx
			for dy in range(-2, 4):
				var t := Vector2i(tc, r + dy)
				if not level.is_standable(t.x, t.y):
					continue
				if dy < 0 and dx > 3:
					continue   # monter + loin : hors de portée
				var path_ok := true
				for k in range(1, dx + 1):
					var cc: int = c + d * k
					if level.is_solid(cc, r - 1) or level.is_solid(cc, r - 2) or (dy < 0 and level.is_solid(cc, r - 3)):
						path_ok = false
				if path_ok:
					_add(n, t, "long_jump" if dx >= 4 else "jump", 2.0 + dx + maxf(-dy, 0) * 1.5)
	# sauter tout droit sur une planche juste au-dessus (traversable par dessous)
	for dy in [1, 2]:
		for dx in [-1, 0, 1]:
			var t := Vector2i(c + dx, r - dy)
			if level.is_standable(t.x, t.y) and not level.is_solid(t.x, t.y) and _clear(c, r - dy - 2):
				_add(n, t, "jump", 2.5 + dy)


func _nearest_node(cell: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 99999.0
	for k in edges.keys():
		var d: float = Vector2(k - cell).length()
		if d < best_d and d <= 2.5:
			best = k
			best_d = d
	return best


## Case du graphe la plus proche d'une position du monde.
func node_at(pos: Vector2) -> Vector2i:
	var cell := level.cell_of(pos)
	if edges.has(cell):
		return cell
	return _nearest_node(cell)


## Plus court chemin (A*) : liste d'étapes {to, type, ladder?} jusqu'à goal.
func find_path(start: Vector2i, goal: Vector2i) -> Array:
	if not edges.has(start) or not edges.has(goal):
		return []
	var open := {start: 0.0}
	var g := {start: 0.0}
	var came := {}
	while not open.is_empty():
		var cur: Vector2i = open.keys()[0]
		var best: float = open[cur]
		for k in open:
			if open[k] < best:
				best = open[k]
				cur = k
		if cur == goal:
			var path := []
			while came.has(cur):
				path.push_front(came[cur].edge)
				cur = came[cur].from
			return path
		open.erase(cur)
		for e in edges[cur]:
			var ng: float = g[cur] + e.cost
			if not g.has(e.to) or ng < g[e.to]:
				g[e.to] = ng
				came[e.to] = {"from": cur, "edge": e}
				open[e.to] = ng + Vector2(e.to - goal).length() * 0.8
	return []
