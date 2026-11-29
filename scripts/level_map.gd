class_name LevelMap
extends Node2D
## Niveau construit depuis un export PixelLab (assets/maps/<nom>/) :
##  - terrain.png  : image du terrain (Map Workshop), posée à la ligne min_row
##  - cells.txt    : grille des cases (T/G = sol plein, L = planche traversable par dessous, . = vide)
##  - objects/     : décor + manifest.json (échelles, ponts, portail, pièges...)
## Fournit aussi la grille pour la navigation des IA et les emplacements possibles de la porte.

const TILE := 32
const SOLID := ["T", "G", "J"]   # J = tremplin (sol plein qui propulse)
const PLANK := ["L"]

@export_dir var folder := "res://assets/maps/grinch_village"

var cells := {}            # Vector2i -> lettre
var extra_floor := {}      # Vector2i -> true : ponts de corde (marchables, traversables par dessous)
var min_row := 0
var max_row := 0
var cols := 0
var ladders: Array[Ladder] = []
var traps: Array[Rect2] = []
var portal_texture: Texture2D
var bounds: Rect2
var pads := {}             # Vector2i (case J) -> JumpPad


func _ready() -> void:
	_parse_cells()
	bounds = Rect2(0, min_row * TILE, cols * TILE, (max_row - min_row + 1) * TILE)
	var terrain := Sprite2D.new()
	terrain.name = "Terrain"
	terrain.texture = load(folder.path_join("terrain.png"))
	terrain.centered = false
	terrain.position = Vector2(0, min_row * TILE)
	terrain.z_index = -5
	add_child(terrain)
	_build_collisions()
	_build_objects()
	for key in cells:
		if cells[key] == "J":
			var p := JumpPad.new()
			p.position = Vector2(key.x * TILE + TILE / 2.0, key.y * TILE)
			add_child(p)
			pads[key] = p


## Tremplin sous les pieds (position = pieds du perso), sinon null.
func pad_at(feet: Vector2) -> JumpPad:
	return pads.get(Vector2i(floori(feet.x / TILE), roundi(feet.y / TILE)))


# --- Grille ---

func _parse_cells() -> void:
	var text := FileAccess.get_file_as_string(folder.path_join("cells.txt"))
	min_row = 1 << 30
	for line in text.split("\n", false):
		var parts := line.strip_edges().split(" ", false)
		if parts.size() < 2:
			continue
		var r := int(parts[0])
		var row: String = parts[1]
		min_row = mini(min_row, r)
		max_row = maxi(max_row, r)
		cols = maxi(cols, row.length())
		for c in row.length():
			if row[c] != ".":
				cells[Vector2i(c, r)] = row[c].to_upper()


func is_solid(c: int, r: int) -> bool:
	return SOLID.has(cells.get(Vector2i(c, r), ""))


## On peut se tenir dessus (sol plein, planche ou pont).
func is_floor(c: int, r: int) -> bool:
	return is_solid(c, r) or PLANK.has(cells.get(Vector2i(c, r), "")) or extra_floor.has(Vector2i(c, r))


## Case où un perso peut se tenir debout : sol dessous, 2 cases libres au-dessus de la tête.
func is_standable(c: int, r: int) -> bool:
	if c < 0 or c >= cols:
		return false
	return is_floor(c, r) and not is_solid(c, r - 1) and not is_solid(c, r - 2) and not is_floor(c, r - 1)


func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), roundi(pos.y / TILE))


func stand_position(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE + TILE / 2.0, cell.y * TILE)


# --- Collisions : runs horizontaux de cases fusionnés en rectangles ---

func _build_collisions() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	add_child(body)
	for r in range(min_row, max_row + 1):
		var c := 0
		while c < cols:
			var kind := ""
			if is_solid(c, r):
				kind = "solid"
			elif PLANK.has(cells.get(Vector2i(c, r), "")):
				kind = "plank"
			if kind == "":
				c += 1
				continue
			var start := c
			while c < cols and ((kind == "solid" and is_solid(c, r)) or (kind == "plank" and PLANK.has(cells.get(Vector2i(c, r), "")))):
				c += 1
			var rect := Rect2(start * TILE, r * TILE, (c - start) * TILE, TILE if kind == "solid" else 8.0)
			_add_shape(body, rect, kind == "plank")


func _add_shape(body: StaticBody2D, rect: Rect2, one_way: bool) -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.get_center()
	shape.one_way_collision = one_way
	body.add_child(shape)


# --- Objets PixelLab ---

func _build_objects() -> void:
	var man = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("objects/manifest.json")))
	var ladder_boxes: Array[Rect2] = []
	var body := StaticBody2D.new()
	add_child(body)
	for o in man.objects:
		var name: String = o.name
		var box := Rect2(o.boundingBox.x, o.boundingBox.y, o.boundingBox.width, o.boundingBox.height)
		var ground := Rect2(o.groundBounds.x, o.groundBounds.y, o.groundBounds.width, o.groundBounds.height)
		var tex: Texture2D = load(folder.path_join("objects").path_join(o.filename))
		if name.contains("Portal"):
			portal_texture = tex      # la porte est placée au hasard par la course
			_erase_from_terrain(tex, box.position)   # l'image du terrain PixelLab contient déjà le portail
			continue
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		s.position = box.position
		# décor derrière les persos ; plus le calque PixelLab est haut, plus il est devant le décor
		s.z_index = -4 + int(o.layer)
		add_child(s)
		if name.contains("Ladder"):
			ladder_boxes.append(box)
		elif name.contains("Bridge"):
			# pont de corde : marchable, traversable par dessous
			# couvre des cases entières pour coller à la grille (sinon petit trou au bout du pont)
			var row := roundi(ground.position.y / TILE)
			var c0 := floori(box.position.x / TILE)
			var c1 := floori((box.end.x - 1.0) / TILE)
			while c0 > 0 and not is_floor(c0 - 1, row) and not is_solid(c0 - 1, row - 1) and c0 * TILE > box.position.x - TILE:
				c0 -= 1
			while not is_floor(c1 + 1, row) and c1 < cols - 1 and (c1 + 1) * TILE < box.end.x + TILE:
				c1 += 1
			_add_shape(body, Rect2(c0 * TILE, row * TILE, (c1 - c0 + 1) * TILE, 8.0), true)
			for c in range(c0, c1 + 1):
				if not is_floor(c, row):
					extra_floor[Vector2i(c, row)] = true
		elif name.contains("Trap"):
			traps.append(ground.grow(4.0))
	_build_ladders(ladder_boxes)


## L'image du terrain exportée par Map Workshop contient les objets déjà dessinés :
## on y efface un objet (pixels couverts par son sprite) pour pouvoir le placer ailleurs.
func _erase_from_terrain(tex: Texture2D, world_pos: Vector2) -> void:
	var terrain: Sprite2D = get_node("Terrain")
	var img := terrain.texture.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var obj := tex.get_image()
	obj.decompress()
	obj.convert(Image.FORMAT_RGBA8)
	var origin := Vector2i(world_pos - terrain.position)
	for y in obj.get_height():
		for x in obj.get_width():
			var p := origin + Vector2i(x, y)
			if obj.get_pixel(x, y).a > 0.05 and p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
				img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
	terrain.texture = ImageTexture.create_from_image(img)


## Les échelles PixelLab sont des morceaux de 96 px empilés : on les fusionne, puis on cale le haut
## sur la plateforme qu'elles atteignent et le bas sur le sol.
func _build_ladders(boxes: Array[Rect2]) -> void:
	boxes.sort_custom(func(a, b): return a.position.x < b.position.x or (a.position.x == b.position.x and a.position.y < b.position.y))
	var merged: Array[Rect2] = []
	for b in boxes:
		if not merged.is_empty() and absf(merged[-1].position.x - b.position.x) < 4.0 and b.position.y <= merged[-1].end.y + 4.0:
			merged[-1] = merged[-1].merge(b)
		else:
			merged.append(b)
	for m in merged:
		var col := floori(m.get_center().x / TILE)
		var top := m.position.y
		for r in range(floori(m.position.y / TILE), roundi(m.end.y / TILE)):
			if is_floor(col, r) or is_floor(col - 1, r) or is_floor(col + 1, r):
				top = r * TILE
				break
		var l := Ladder.new()
		l.draw_rails = false   # le dessin vient de l'objet PixelLab
		l.position = Vector2(m.get_center().x, top)
		l.height = roundi(m.end.y / TILE) * TILE - top
		l.width = m.size.x
		add_child(l)
		ladders.append(l)


## Emplacements possibles pour la porte : 3 cases de large, 3 de haut, loin du départ, hors échelles.
func door_candidates(min_x: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for key in cells.keys() + extra_floor.keys():
		var c: int = key.x
		var r: int = key.y
		if c * TILE < min_x:
			continue
		var ok := true
		for dc in [-1, 0, 1]:
			if not is_standable(c + dc, r) or is_floor(c + dc, r - 3) or is_solid(c + dc, r - 3):
				ok = false
		for l in ladders:
			if absf(l.position.x - (c * TILE + TILE / 2.0)) < TILE * 1.5:
				ok = false
		if ok and not out.has(Vector2i(c, r)):
			out.append(Vector2i(c, r))
	return out
