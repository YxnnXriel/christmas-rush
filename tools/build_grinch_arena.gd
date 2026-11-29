extends SceneTree
## Generates "The Grinch's Cursed Arena" — a spacious, deeply vertical,
## Brawlhalla-inspired 5-player 2D pixel-art platform arena (84x40 tiles = 2688x1280 px).
## Pure environment & architecture ONLY (zero characters, items, doorways, traps, HUD, or text).

const COLS := 84
const ROWS := 40
const T := 32
const W := COLS * T   # 2688
const H := ROWS * T   # 1280

const SRC_OBJ_DIR := "res://assets/levels/grinch_arena/objects"
const SRC_TILE_DIR := "res://assets/levels/grinch_arena/tilesets"
const OUT_DIR := "res://assets/maps/grinch_cursed_arena"

# Platform visual styles for 'L' one-way cells
# "timber" (beams/mezzanine/bridge), "roof" (snowy gable deck), "moss" (cavern stone ledge), "branch" (pine bough deck)
var grid: Array = []          # [r][c] -> ".", "T", "G", "L"
var plat_style: Dictionary = {}  # Vector2i(c, r) -> String
var ladders_def: Array = []   # {col, top_row, bot_row}
var bridges_def: Array = []   # {c0, c1, row}
var supports_def: Array = []  # {type: "post"|"chain"|"tree_trunk"|"garland", ...}
var objects_out: Array = []   # manifest entries
var lights_out: Array = []    # {x, y, color, radius, energy}

# Palette (Grinch Cursed Christmas Night — crisp 32-bit pixel art)
const COL_OUTLINE      := Color("080b18")
const COL_ROCK_DARK    := Color("14192e")
const COL_ROCK_MID     := Color("212a4a")
const COL_ROCK_LIGHT   := Color("34416b")
const COL_ROCK_HI      := Color("4c5e8f")
const COL_ROCK_CRACK   := Color("0d1122")

const COL_CAVE_BG0     := Color("070c18")
const COL_CAVE_BG1     := Color("0d1629")
const COL_CAVE_BG2     := Color("15223b")
const COL_CAVE_ARCH    := Color("1d2e4c")
const COL_CAVE_GLOW0   := Color("103d2e")
const COL_CAVE_GLOW1   := Color("1d6e42")
const COL_CAVE_GLOW2   := Color("3fb850")
const COL_CAVE_GLOW3   := Color("84f55b")

const COL_SNOW_HI      := Color("ffffff")
const COL_SNOW_MID     := Color("dff0ff")
const COL_SNOW_SHAD    := Color("98bee3")
const COL_SNOW_DEEP    := Color("5c80ad")
const COL_ICE_HI       := Color("c9f2ff")
const COL_ICE_MID      := Color("6eb3de")
const COL_ICE_DARK     := Color("365f8c")

const COL_MOSS_HI      := Color("c6ff7a")
const COL_MOSS_BRIGHT  := Color("76f04a")
const COL_MOSS_MID     := Color("2da843")
const COL_MOSS_DARK    := Color("135432")

const COL_WOOD_DARK    := Color("26140e")
const COL_WOOD_MID     := Color("4f2d1e")
const COL_WOOD_LIGHT   := Color("7d4930")
const COL_WOOD_HI      := Color("a36645")
const COL_CRIMSON_DARK := Color("5e1422")
const COL_CRIMSON      := Color("9c2335")
const COL_PINE_DARK    := Color("0c2b22")
const COL_PINE_MID     := Color("184f38")
const COL_PINE_LIGHT   := Color("2b7d4c")
const COL_IRON_DARK    := Color("171c2b")
const COL_IRON_MID     := Color("333d57")
const COL_IRON_HI      := Color("5f6f91")

var rng := RandomNumberGenerator.new()
var snow_tile_tex: Image
var cave_tile_tex: Image
var wood_tile_tex: Image


func _init() -> void:
	rng.seed = 20261225
	print("[ArenaBuilder] Building The Grinch's Cursed Arena (%dx%d tiles = %dx%d px)..." % [COLS, ROWS, W, H])
	_ensure_dirs()
	_load_base_textures()
	_init_grid()
	_design_arena_layout()
	_copy_and_prepare_objects()
	_write_cells_txt()
	var terrain := _render_terrain()
	terrain.save_png(ProjectSettings.globalize_path(OUT_DIR.path_join("terrain.png")))
	var bg_layers := _render_parallax_layers()
	_write_manifest_and_lights()
	_render_full_preview(terrain, bg_layers)
	print("[ArenaBuilder] Done! Assets written to %s" % OUT_DIR)
	quit()


func _ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR.path_join("objects")))


func _load_base_textures() -> void:
	snow_tile_tex = Image.load_from_file(ProjectSettings.globalize_path(SRC_TILE_DIR.path_join("snow_ground.png")))
	cave_tile_tex = Image.load_from_file(ProjectSettings.globalize_path(SRC_TILE_DIR.path_join("cave_rock.png")))
	wood_tile_tex = Image.load_from_file(ProjectSettings.globalize_path(SRC_TILE_DIR.path_join("wood_platform.png")))


func _init_grid() -> void:
	grid.clear()
	for r in ROWS:
		var row: Array = []
		row.resize(COLS)
		row.fill(".")
		grid.append(row)


func _fill_rect(c0: int, r0: int, c1: int, r1: int, ch: String, style := "timber") -> void:
	for r in range(maxi(0, r0), mini(ROWS - 1, r1) + 1):
		for c in range(maxi(0, c0), mini(COLS - 1, c1) + 1):
			grid[r][c] = ch
			if ch == "L":
				plat_style[Vector2i(c, r)] = style


func _clear_rect(c0: int, r0: int, c1: int, r1: int) -> void:
	for r in range(maxi(0, r0), mini(ROWS - 1, r1) + 1):
		for c in range(maxi(0, c0), mini(COLS - 1, c1) + 1):
			grid[r][c] = "."
			plat_style.erase(Vector2i(c, r))


func _set_cell(c: int, r: int, ch: String, style := "timber") -> void:
	if c < 0 or c >= COLS or r < 0 or r >= ROWS:
		return
	grid[r][c] = ch
	if ch == "L":
		plat_style[Vector2i(c, r)] = style
	else:
		plat_style.erase(Vector2i(c, r))


func _cell(c: int, r: int) -> String:
	if c < 0 or c >= COLS or r < 0 or r >= ROWS:
		return "."
	return grid[r][c]


func _is_solid(c: int, r: int) -> bool:
	var ch := _cell(c, r)
	return ch == "T" or ch == "G"


# =============================================================================
# GAME DESIGN — HAND-CRAFTED INTERCONNECTED 5-TIER MULTIPLAYER ARENA
# =============================================================================
func _design_arena_layout() -> void:
	# -------------------------------------------------------------------------
	# TIER 0: SAFE LOWER RECOVERY FLOOR & THE GLOWING EMERALD CAVERN (Rows 31..39)
	# Zero death pits. Continuous safe ground across all 84 columns.
	# -------------------------------------------------------------------------
	# West Snow Basin (row 35)
	_fill_rect(0, 35, 19, 39, "T")
	# Gentle rocky step-down into the cavern
	_fill_rect(20, 36, 21, 39, "G")
	# Glowing Emerald Cavern Floor (row 37, 40 tiles wide!)
	_fill_rect(22, 37, 61, 39, "G")
	# Gentle rocky step-up out of the cavern
	_fill_rect(62, 36, 63, 39, "G")
	# East Frozen Ravine (row 35)
	_fill_rect(64, 35, 83, 39, "T")

	# Cavern Multi-Level Mossy Islands & Central Emerald Arch Bridge
	# (37 -> 35 = 2 tiles jump, 35 -> 33 = 2 tiles jump!)
	_fill_rect(28, 35, 34, 35, "L", "moss")   # West Mossy Island
	_fill_rect(37, 33, 46, 33, "L", "moss")   # Central Emerald Stone Arch Bridge
	_fill_rect(49, 35, 55, 35, "L", "moss")   # East Mossy Island
	supports_def.append({"type": "cavern_arch", "c0": 37, "c1": 46, "r": 33, "bot": 37})
	supports_def.append({"type": "moss_pillar", "c0": 29, "c1": 33, "r": 35, "bot": 37})
	supports_def.append({"type": "moss_pillar", "c0": 50, "c1": 54, "r": 35, "bot": 37})

	# West Cavern Shaft Parkour Ascent (2-tile steps, Angel-friendly!) + Ladder C1
	_fill_rect(23, 33, 26, 33, "L", "moss")
	_fill_rect(27, 31, 30, 31, "L", "timber")
	_fill_rect(23, 29, 26, 29, "L", "timber")
	_fill_rect(25, 27, 29, 27, "L", "timber")
	ladders_def.append({"col": 24, "top_row": 25, "bot_row": 37})

	# East Cavern Shaft Parkour Ascent (asymmetrical stagger) + Ladder C2
	_fill_rect(57, 33, 60, 33, "L", "moss")
	_fill_rect(53, 31, 56, 31, "L", "timber")
	_fill_rect(57, 29, 60, 29, "L", "timber")
	_fill_rect(54, 27, 58, 27, "L", "timber")
	ladders_def.append({"col": 59, "top_row": 25, "bot_row": 37})

	# Far-West Snow Basin Recovery Steps + Ladder W1
	_fill_rect(5, 33, 9, 33, "L", "moss")
	_fill_rect(10, 31, 14, 31, "L", "timber")
	_fill_rect(5, 29, 9, 29, "L", "timber")
	_fill_rect(10, 27, 14, 27, "L", "timber")
	supports_def.append({"type": "post", "col": 6, "top_r": 29, "bot_r": 35})
	supports_def.append({"type": "post", "col": 13, "top_r": 27, "bot_r": 35})
	ladders_def.append({"col": 18, "top_row": 25, "bot_row": 35})

	# Far-East Ravine Recovery Steps + Ladder E1
	_fill_rect(74, 33, 78, 33, "L", "moss")
	_fill_rect(69, 31, 73, 31, "L", "timber")
	_fill_rect(74, 29, 78, 29, "L", "timber")
	_fill_rect(69, 27, 73, 27, "L", "timber")
	supports_def.append({"type": "post", "col": 77, "top_r": 29, "bot_r": 35})
	supports_def.append({"type": "post", "col": 70, "top_r": 27, "bot_r": 35})
	ladders_def.append({"col": 65, "top_row": 25, "bot_row": 35})

	# -------------------------------------------------------------------------
	# TIER 1: THE CURSED VILLAGE PLAZA & GRAND CROSSROADS (Rows 25..29)
	# Wide open lanes for sprinting, chasing, throwing, and dodging!
	# -------------------------------------------------------------------------
	# West Crooked Cottage Row (row 25, solid crust rows 25..26, plank shaft at 17..19)
	_fill_rect(0, 25, 16, 26, "T")
	_fill_rect(1, 27, 15, 27, "T")   # sculpted rocky underside belly
	_fill_rect(17, 25, 19, 25, "L", "timber")   # Ladder W1 hatch bridge
	_fill_rect(20, 25, 23, 26, "T")
	_fill_rect(21, 27, 22, 27, "T")

	# West Cavern Timber Bridge (cols 24..29, row 25 — jump-through over West Shaft!)
	_fill_rect(24, 25, 29, 25, "L", "timber")
	supports_def.append({"type": "bracket", "c0": 24, "c1": 29, "r": 25})

	# Central Grand Crossroads — Thick Cavern Roof & Main Brawlhalla Battle Hub!
	# Smooth 1-tile step-downs at col 30 and col 53 (25 -> 26 -> 27)
	_fill_rect(30, 26, 30, 28, "T")
	_fill_rect(31, 27, 52, 28, "T")
	_fill_rect(31, 29, 52, 29, "G")   # rocky cavern ceiling slab
	_fill_rect(53, 26, 53, 28, "T")
	# Tapered cavern ceiling shoulders
	_set_cell(30, 29, "G")
	_set_cell(53, 29, "G")

	# East Cavern Timber Bridge (cols 54..59, row 25 — jump-through over East Shaft!)
	_fill_rect(54, 25, 59, 25, "L", "timber")
	supports_def.append({"type": "bracket", "c0": 54, "c1": 59, "r": 25})

	# East Abandoned Sleigh Yard & Cliffside Cabins (row 25)
	_fill_rect(60, 25, 63, 26, "T")
	_fill_rect(61, 27, 62, 27, "T")
	_fill_rect(64, 25, 66, 25, "L", "timber")   # Ladder E1 hatch bridge
	_fill_rect(67, 25, 83, 26, "T")
	_fill_rect(68, 27, 82, 27, "T")

	# -------------------------------------------------------------------------
	# TIER 2: ROOFTOPS, SUSPENDED MEZZANINE & CLIFF TERRACES (Rows 17..23)
	# -------------------------------------------------------------------------
	# West Cottage Walkable Rooftops & Balcony Decks (25 -> 23 -> 22)
	_fill_rect(2, 23, 6, 23, "L", "roof")     # House Red snow roof deck
	_fill_rect(9, 23, 13, 23, "L", "roof")    # Christmas Kiosk roof deck
	_fill_rect(15, 22, 23, 22, "L", "roof")   # House Cursed roof + scaffold
	supports_def.append({"type": "post", "col": 16, "top_r": 22, "bot_r": 25})
	supports_def.append({"type": "post", "col": 23, "top_r": 22, "bot_r": 25})

	# Far-West Mountain Overlook (asymmetrical cliff steps!)
	_fill_rect(6, 21, 9, 21, "L", "timber")   # balcony 23 -> 21 -> 19
	supports_def.append({"type": "post", "col": 7, "top_r": 21, "bot_r": 25})
	_fill_rect(0, 19, 5, 20, "T")             # Western Rocky Overlook
	_fill_rect(0, 21, 3, 21, "T")             # tapered crag underside
	_fill_rect(1, 17, 5, 17, "L", "timber")   # High West Pine Perch (19 -> 17)
	supports_def.append({"type": "post", "col": 2, "top_r": 17, "bot_r": 19})
	supports_def.append({"type": "post", "col": 4, "top_r": 17, "bot_r": 19})

	# West Crag Mid-Terrace (row 19, reached via Ladder W2 or rooftop parkour!)
	_fill_rect(11, 21, 14, 21, "L", "timber") # stepped eave 23 -> 21 -> 19
	_fill_rect(15, 19, 22, 20, "T")           # solid rocky crag ledge
	_fill_rect(16, 21, 21, 21, "T")           # sculpted rock belly
	_fill_rect(23, 18, 25, 18, "L", "timber") # cantilevered timber lookout (19 -> 18 -> 16 catwalk!)
	supports_def.append({"type": "bracket", "c0": 23, "c1": 25, "r": 18})
	ladders_def.append({"col": 22, "top_row": 19, "bot_row": 25})

	# Central Suspended Timber Mezzanine (row 22 — iconic Brawlhalla battle deck!)
	_fill_rect(35, 22, 48, 22, "L", "timber")
	supports_def.append({"type": "chain", "col": 36, "top_r": 19, "bot_r": 22})
	supports_def.append({"type": "chain", "col": 47, "top_r": 19, "bot_r": 22})
	supports_def.append({"type": "post", "col": 38, "top_r": 22, "bot_r": 27})
	supports_def.append({"type": "post", "col": 45, "top_r": 22, "bot_r": 27})
	# Flanking entry balconies (25 -> 23 -> 22 silky flow!)
	_fill_rect(30, 23, 33, 23, "L", "timber")
	_fill_rect(50, 23, 53, 23, "L", "timber")
	supports_def.append({"type": "post", "col": 31, "top_r": 23, "bot_r": 26})
	supports_def.append({"type": "post", "col": 52, "top_r": 23, "bot_r": 26})
	ladders_def.append({"col": 41, "top_row": 22, "bot_row": 27})

	# Central Spire Lower Spur (row 18 — rocky buttress beneath the Canopy Spire!)
	_fill_rect(34, 20, 37, 20, "L", "timber") # West rafter step (22 -> 20 -> 18)
	_fill_rect(46, 20, 49, 20, "L", "timber") # East rafter step (22 -> 20 -> 18)
	_fill_rect(38, 18, 45, 19, "T")           # solid rocky spire buttress
	_fill_rect(39, 20, 44, 20, "T")           # tapered crag underside
	supports_def.append({"type": "chain", "col": 35, "top_r": 15, "bot_r": 20})
	supports_def.append({"type": "chain", "col": 48, "top_r": 15, "bot_r": 20})
	ladders_def.append({"col": 45, "top_row": 18, "bot_row": 22})

	# East Crag Mid-Terrace & East Rooftops (asymmetrical vs West!)
	_fill_rect(71, 23, 76, 23, "L", "roof")   # East House Cursed roof deck
	_fill_rect(78, 22, 82, 22, "L", "roof")   # East House Red gable porch
	_fill_rect(67, 21, 70, 21, "L", "timber") # stepped scaffold 23 -> 21 -> 19
	supports_def.append({"type": "post", "col": 68, "top_r": 21, "bot_r": 25})
	_fill_rect(61, 19, 68, 20, "T")           # solid rocky East Crag Mid-Terrace
	_fill_rect(62, 21, 67, 21, "T")           # tapered rock belly
	_fill_rect(58, 18, 60, 18, "L", "timber") # cantilevered lookout (19 -> 18 -> 16 catwalk!)
	supports_def.append({"type": "bracket", "c0": 58, "c1": 60, "r": 18})
	ladders_def.append({"col": 61, "top_row": 19, "bot_row": 25})

	# Far-East Pine Cliff Terrace (row 17 — asymmetrical cliff height vs West's 19!)
	_fill_rect(73, 20, 77, 20, "L", "timber") # 22 -> 20 -> 18 -> 17
	_fill_rect(76, 17, 83, 18, "T")           # Eastern Mountain Terrace
	_fill_rect(78, 19, 83, 19, "T")           # tapered underside
	_fill_rect(73, 18, 75, 18, "L", "timber") # cliff step 20 -> 18 -> 17

	# -------------------------------------------------------------------------
	# TIER 3: HIGH CRAGS, BELFRY BASE & SUSPENSION ROPE BRIDGES (Rows 14..16)
	# -------------------------------------------------------------------------
	# Parkour rock-step from West Overlook (17 -> 15 -> 14)
	_fill_rect(6, 15, 10, 15, "L", "timber")
	supports_def.append({"type": "post", "col": 8, "top_r": 15, "bot_r": 21})

	# Western Crag Summit — Base of The Grinch's Belfry Watchtower (row 14)
	_fill_rect(11, 14, 22, 15, "T")
	_fill_rect(13, 16, 20, 16, "T")   # jagged crag belly
	_fill_rect(15, 17, 18, 17, "T")   # rocky peak underside
	ladders_def.append({"col": 17, "top_row": 14, "bot_row": 19})

	# West Suspension Rope Bridge (cols 23..34, row 14) + Hanging Lantern Catwalk below (row 16)
	bridges_def.append({"c0": 23, "c1": 34, "row": 14})
	_fill_rect(26, 16, 31, 16, "L", "timber")
	supports_def.append({"type": "chain", "col": 27, "top_r": 14, "bot_r": 16})
	supports_def.append({"type": "chain", "col": 30, "top_r": 14, "bot_r": 16})

	# Central Spire Summit Plateau — Ancient Pine Canopy Base (row 14)
	_fill_rect(35, 14, 48, 15, "T")
	_fill_rect(37, 16, 46, 16, "T")
	_fill_rect(39, 17, 44, 17, "T")   # merges gracefully into Spire Lower Spur!
	# Flanking Spire balconies (18 -> 16 -> 14!)
	_fill_rect(33, 16, 36, 16, "L", "timber")
	_fill_rect(47, 16, 50, 16, "L", "timber")
	ladders_def.append({"col": 39, "top_row": 14, "bot_row": 18})

	# East Suspension Rope Bridge (cols 49..59, row 14) + Hanging Lantern Catwalk below (row 16)
	bridges_def.append({"c0": 49, "c1": 59, "row": 14})
	_fill_rect(52, 16, 57, 16, "L", "timber")
	supports_def.append({"type": "chain", "col": 53, "top_r": 14, "bot_r": 16})
	supports_def.append({"type": "chain", "col": 56, "top_r": 14, "bot_r": 16})

	# Eastern Observatory Crag (row 14) + parkour step from Far-East Terrace (17 -> 15 -> 14)
	_fill_rect(60, 14, 71, 15, "T")
	_fill_rect(62, 16, 69, 16, "T")
	_fill_rect(64, 17, 67, 17, "T")
	_fill_rect(72, 15, 75, 15, "L", "timber")
	supports_def.append({"type": "post", "col": 74, "top_r": 15, "bot_r": 18})
	ladders_def.append({"col": 65, "top_row": 14, "bot_row": 19})

	# -------------------------------------------------------------------------
	# TIER 4: THE SKY SUMMITS — VERY HIGH CROWN (Rows 8..12)
	# Silhouetted right in front of the glowing cursed green full moon!
	# -------------------------------------------------------------------------
	# West Summit: Belfry Clock-Deck (row 10, 4 tiles above Belfry Base)
	_fill_rect(12, 10, 19, 10, "L", "roof")
	_fill_rect(19, 12, 22, 12, "L", "timber") # stepped eave (14 -> 12 -> 10)
	supports_def.append({"type": "post", "col": 13, "top_r": 10, "bot_r": 14})
	supports_def.append({"type": "post", "col": 18, "top_r": 10, "bot_r": 14})
	ladders_def.append({"col": 13, "top_row": 10, "bot_row": 14})

	# High West Sky-Rafters (linking Belfry Deck <-> Canopy Aerie!)
	_fill_rect(22, 10, 26, 10, "L", "timber") # 19 -> 22 = 2-tile gap
	_fill_rect(29, 10, 34, 10, "L", "branch") # outer west pine bough (26 -> 29 = 2-tile gap)
	supports_def.append({"type": "chain", "col": 23, "top_r": 10, "bot_r": 14})
	supports_def.append({"type": "chain", "col": 25, "top_r": 10, "bot_r": 14})

	# CENTER SKY CROWN: Mount Crumpit Canopy Aerie (HIGHEST POINT — Row 8!)
	_fill_rect(34, 12, 37, 12, "L", "branch") # West lower pine branch (14 -> 12 -> 10 -> 8)
	_fill_rect(46, 12, 49, 12, "L", "branch") # East lower pine branch (14 -> 12 -> 10 -> 8)
	_fill_rect(49, 10, 54, 10, "L", "branch") # outer east pine bough
	_fill_rect(37, 8, 46, 8, "L", "branch")   # THE CROWN TREEHOUSE DECK (Row 8!)
	supports_def.append({"type": "tree_trunk", "col": 41, "top_r": 8, "bot_r": 14})
	ladders_def.append({"col": 41, "top_row": 8, "bot_row": 14})

	# High East Sky-Rafters (asymmetrical 1-tile step to Observatory Roof at row 11!)
	_fill_rect(57, 11, 60, 11, "L", "timber") # 54 -> 57 = 2-tile gap, 10 -> 11
	supports_def.append({"type": "chain", "col": 58, "top_r": 11, "bot_r": 14})

	# East Summit: Frost-Spire Observatory Roof-Deck (row 11 — asymmetrical vs West's 10!)
	_fill_rect(62, 11, 69, 11, "L", "roof")
	_fill_rect(69, 13, 72, 13, "L", "timber") # stepped gable (14 -> 13 -> 11!)
	supports_def.append({"type": "post", "col": 63, "top_r": 11, "bot_r": 14})
	supports_def.append({"type": "post", "col": 68, "top_r": 11, "bot_r": 14})
	ladders_def.append({"col": 68, "top_row": 11, "bot_row": 14})

	# Festive Corrupted Garland Swags strung across architectural spaces (pure background storytelling!)
	supports_def.append({"type": "garland", "x0": 6 * T, "y0": 23 * T + 6, "x1": 9 * T, "y1": 23 * T + 6})
	supports_def.append({"type": "garland", "x0": 13 * T, "y0": 23 * T + 4, "x1": 16 * T, "y1": 22 * T + 6})
	supports_def.append({"type": "garland", "x0": 33 * T, "y0": 23 * T + 4, "x1": 36 * T, "y1": 22 * T + 8})
	supports_def.append({"type": "garland", "x0": 47 * T, "y0": 22 * T + 8, "x1": 50 * T, "y1": 23 * T + 4})
	supports_def.append({"type": "garland", "x0": 63 * T, "y0": 23 * T + 6, "x1": 71 * T, "y1": 23 * T + 4})
	supports_def.append({"type": "garland", "x0": 19 * T, "y0": 10 * T + 8, "x1": 22 * T, "y1": 10 * T + 8})
	supports_def.append({"type": "garland", "x0": 54 * T, "y0": 10 * T + 8, "x1": 57 * T, "y1": 11 * T + 8})


# =============================================================================
# ENVIRONMENTAL OBJECTS (CURATED, GROUNDED, STORYTELLING — ZERO AI SPAM!)
# =============================================================================
func _copy_and_prepare_objects() -> void:
	var obj_out_dir := ProjectSettings.globalize_path(OUT_DIR.path_join("objects"))
	var to_copy := [
		"house_red.png", "house_cursed.png", "christmas_kiosk.png",
		"watchtower.png", "treehouse_canopy.png", "christmas_tree_lit.png",
		"twisted_tree.png", "christmas_garland_arch.png", "snowman_fence.png",
		"abandoned_sleigh.png", "candy_cane.png", "green_lantern.png",
		"wooden_ladder.png"
	]
	var meta := {}  # filename -> {w, h, bottom_pad}
	for fname in to_copy:
		var src := ProjectSettings.globalize_path(SRC_OBJ_DIR.path_join(fname))
		var img := Image.load_from_file(src)
		img.save_png(obj_out_dir.path_join(fname))
		var used := img.get_used_rect()
		meta[fname] = {"w": img.get_width(), "h": img.get_height(), "bottom_pad": img.get_height() - used.end.y}

	# Helper to place a ground-aligned environmental prop flush on a tile row
	var place_prop := func(name: String, fname: String, center_col: float, ground_row: int, layer: int, sink_px := 2, flip_h := false) -> void:
		var m: Dictionary = meta[fname]
		var w: int = m.w
		var h: int = m.h
		var bx := roundi(center_col * T - w * 0.5)
		var by := ground_row * T - h + int(m.bottom_pad) + sink_px
		objects_out.append({
			"name": name,
			"filename": fname,
			"boundingBox": {"x": bx, "y": by, "width": w, "height": h},
			"groundBounds": {"x": bx, "y": ground_row * T, "width": w, "height": 8},
			"layer": layer,
			"flip_h": flip_h,
		})

	var place_lantern := func(center_col: float, ground_row: int, layer := 2, flip_h := false) -> void:
		place_prop.call("Green Magical Lantern", "green_lantern.png", center_col, ground_row, layer, 2, flip_h)
		var lx := center_col * T + (-6.0 if not flip_h else 6.0)
		var ly := ground_row * T - 38.0
		lights_out.append({"x": lx, "y": ly, "color": "7eff57", "radius": 88.0, "energy": 0.95})

	# --- TIER 0: Safe Lower Recovery & Glowing Emerald Cavern ---
	place_prop.call("Twisted Basin Pine", "twisted_tree.png", 2.0, 35, 0, 4, false)
	place_prop.call("Snowman Holly Fence", "snowman_fence.png", 6.2, 35, 1, 3, false)
	place_lantern.call(14.5, 35, 2, false)
	place_prop.call("Crooked Candy Cane", "candy_cane.png", 16.2, 35, 1, 2, true)
	# Cavern glowing emerald lanterns (framing the vaulted arches!)
	place_lantern.call(22.5, 37, 2, false)
	place_lantern.call(36.0, 37, 2, true)
	place_lantern.call(47.5, 37, 2, false)
	place_lantern.call(60.5, 37, 2, true)
	# East Frozen Ravine
	place_prop.call("Crooked Candy Cane", "candy_cane.png", 67.2, 35, 1, 2, false)
	place_lantern.call(72.5, 35, 2, true)
	place_prop.call("Twisted Ravine Pine", "twisted_tree.png", 80.5, 35, 0, 4, true)

	# --- TIER 1: The Cursed Village Plaza & Grand Crossroads ---
	# West Crooked Cottage Row (roofs align cleanly with row 23 & row 22 walkable decks!)
	place_prop.call("Crooked Red Christmas Cottage", "house_red.png", 4.2, 25, 0, 3, false)
	place_lantern.call(7.2, 25, 2, false)
	place_prop.call("Snowy Christmas Market Kiosk", "christmas_kiosk.png", 11.2, 25, 0, 4, false)
	place_prop.call("Crooked Candy Cane", "candy_cane.png", 14.3, 25, 1, 2, false)
	place_prop.call("Snowman Fence", "snowman_fence.png", 15.8, 25, 1, 3, true)
	place_prop.call("Cursed Grinch Cottage West", "house_cursed.png", 21.5, 25, 0, 3, false)

	# Central Grand Crossroads (iconic centerpiece + garland arches!)
	place_prop.call("West Garland Gateway", "christmas_garland_arch.png", 32.5, 27, 1, 2, false)
	place_lantern.call(35.8, 27, 2, false)
	place_prop.call("Grand Glowing Christmas Tree", "christmas_tree_lit.png", 41.8, 27, 0, 5, false)
	lights_out.append({"x": 41.8 * T, "y": 27 * T - 68.0, "color": "ffd266", "radius": 110.0, "energy": 0.75})
	place_lantern.call(47.8, 27, 2, true)
	place_prop.call("East Garland Gateway", "christmas_garland_arch.png", 51.0, 27, 1, 2, true)

	# East Abandoned Sleigh Yard & Cliffside Cabins
	place_prop.call("Abandoned Crooked Sleigh", "abandoned_sleigh.png", 61.8, 25, 1, 2, false)
	place_lantern.call(68.2, 25, 2, true)
	place_prop.call("Crooked Candy Cane", "candy_cane.png", 70.0, 25, 1, 2, true)
	place_prop.call("Cursed Grinch Cabin East", "house_cursed.png", 73.5, 25, 0, 3, true)
	place_prop.call("Twisted Village Pine", "twisted_tree.png", 77.2, 25, 0, 4, false)
	place_prop.call("Cliffside Red Cottage", "house_red.png", 80.5, 25, 0, 3, true)

	# --- TIER 2: Cliff Terraces & Mezzanine Accents ---
	place_prop.call("West Overlook Pine", "twisted_tree.png", 1.8, 19, 0, 4, false)
	place_lantern.call(4.6, 19, 2, false)
	place_lantern.call(19.5, 19, 2, false)
	place_lantern.call(36.2, 22, 2, false)
	place_lantern.call(47.2, 22, 2, true)
	place_lantern.call(64.5, 19, 2, true)
	place_prop.call("East Terrace Pine", "twisted_tree.png", 81.0, 17, 0, 4, true)
	place_lantern.call(77.5, 17, 2, true)

	# --- TIER 3 & 4: High Crags, Belfry Watchtower, Canopy Aerie & Frost-Spire Observatory ---
	# West Summit: The Grinch's Crooked Belfry Watchtower!
	place_prop.call("Grinch Belfry Watchtower", "watchtower.png", 15.5, 14, 0, 4, false)
	lights_out.append({"x": 14.7 * T, "y": 14 * T - 74.0, "color": "7eff57", "radius": 96.0, "energy": 1.0})
	place_lantern.call(20.6, 14, 2, false)
	place_prop.call("Belfry Candy Cane", "candy_cane.png", 11.8, 14, 1, 2, false)

	# Center Sky Crown: Mount Crumpit Ancient Pine Treehouse Canopy!
	place_prop.call("Mount Crumpit Canopy Treehouse", "treehouse_canopy.png", 41.5, 14, 0, 3, false)
	place_lantern.call(36.2, 14, 2, false)
	place_lantern.call(47.0, 14, 2, true)
	place_lantern.call(38.0, 8, 2, false)
	place_lantern.call(45.2, 8, 2, true)

	# East Summit: Frost-Spire Observatory Manor!
	place_prop.call("Frost-Spire Observatory Cabin", "house_cursed.png", 65.5, 14, 0, 3, true)
	place_prop.call("Observatory Garland Arch", "christmas_garland_arch.png", 61.8, 14, 1, 2, false)
	place_prop.call("Observatory Twisted Pine", "twisted_tree.png", 70.2, 14, 0, 4, true)
	place_lantern.call(63.2, 11, 2, false)
	lights_out.append({"x": 65.5 * T, "y": 14 * T - 52.0, "color": "7eff57", "radius": 92.0, "energy": 0.9})

	# --- CUSTOM FULL-SPAN CATENARY SUSPENSION ROPE BRIDGES ---
	for i in bridges_def.size():
		var b: Dictionary = bridges_def[i]
		var span_cols: int = b.c1 - b.c0 + 1
		var bw := span_cols * T
		var bh := 48
		var bimg := _draw_custom_rope_bridge(bw, bh)
		var bfile := "suspension_bridge_%d.png" % i
		bimg.save_png(obj_out_dir.path_join(bfile))
		var bx: int = b.c0 * T
		var by: int = b.row * T - 24   # posts rise above deck, planks align right at b.row * T!
		objects_out.append({
			"name": "Suspension Rope Bridge %d" % (i + 1),
			"filename": bfile,
			"boundingBox": {"x": bx, "y": by, "width": bw, "height": bh},
			"groundBounds": {"x": bx, "y": b.row * T, "width": bw, "height": 8},
			"layer": 2,
		})

	# --- WOODEN LADDERS (Stacked crisp 32x96 segments, auto-merged by LevelMap!) ---
	for i in ladders_def.size():
		var ld: Dictionary = ladders_def[i]
		var lx: int = ld.col * T
		var top_y: int = ld.top_row * T
		var bot_y: int = ld.bot_row * T
		var lh: int = bot_y - top_y
		var limg := _draw_custom_ladder(T, lh)
		var lfile := "ladder_%d.png" % i
		limg.save_png(obj_out_dir.path_join(lfile))
		objects_out.append({
			"name": "Wooden Ladder %d" % (i + 1),
			"filename": lfile,
			"boundingBox": {"x": lx, "y": top_y, "width": T, "height": lh},
			"groundBounds": {"x": lx, "y": bot_y - 4, "width": T, "height": 8},
			"layer": 2,
		})

	# Add subtle cavern crystal ambient lights inside the Emerald Cavern
	for cx in [29.0, 34.5, 41.5, 48.5, 54.0]:
		lights_out.append({"x": cx * T, "y": 34.0 * T, "color": "5aff62", "radius": 135.0, "energy": 0.65})


func _draw_custom_ladder(w: int, h: int) -> Image:
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC_OBJ_DIR.path_join("wooden_ladder.png")))
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var sh := src.get_height()
	var y := 0
	while y < h:
		var slice_h := mini(sh, h - y)
		out.blit_rect(src, Rect2i(0, 0, mini(w, src.get_width()), slice_h), Vector2i(0, y))
		y += slice_h
	return out


func _draw_custom_rope_bridge(bw: int, bh: int) -> Image:
	var img := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	var deck_y := 24.0
	var sag_max := 6.0

	# End wooden anchor posts (left & right)
	for post_x in [4, bw - 12]:
		_img_rect(img, post_x, 4, 8, 30, COL_WOOD_MID)
		_img_rect(img, post_x + 1, 5, 2, 28, COL_WOOD_LIGHT)
		_img_rect(img, post_x + 6, 5, 2, 28, COL_WOOD_DARK)
		# Snow cap on post
		_img_rect(img, post_x - 1, 2, 10, 4, COL_SNOW_MID)
		_img_rect(img, post_x, 1, 8, 2, COL_SNOW_HI)
		_img_rect(img, post_x - 1, 5, 10, 1, COL_SNOW_SHAD)
		# Outline
		_img_hline(img, post_x - 1, post_x + 8, 0, COL_OUTLINE)

	# Upper handrail hemp rope (catenary curve)
	for x in range(8, bw - 8):
		var u := float(x - 8) / maxf(1.0, float(bw - 16))
		var sag := sin(u * PI) * (sag_max + 4.0)
		var ry := roundi(10.0 + sag)
		_px(img, x, ry - 1, COL_OUTLINE)
		_px(img, x, ry, COL_WOOD_HI)
		_px(img, x, ry + 1, COL_WOOD_DARK)
		# Vertical rope ties every 18 px
		if (x - 8) % 18 == 9:
			var by := roundi(deck_y + sin(u * PI) * sag_max)
			for yy in range(ry + 1, by):
				_px(img, x, yy, COL_WOOD_MID)
				_px(img, x + 1, yy, COL_WOOD_DARK)

	# Lower support rope & individual snow-frosted planks
	var plank_x := 10
	var p_idx := 0
	while plank_x < bw - 14:
		var pw := 12 + (p_idx % 3)
		if plank_x + pw > bw - 10:
			pw = bw - 10 - plank_x
		var u := (float(plank_x) + pw * 0.5 - 8.0) / maxf(1.0, float(bw - 16))
		var py := roundi(deck_y + sin(u * PI) * sag_max)
		# Dark outline
		_img_rect(img, plank_x - 1, py - 1, pw + 2, 9, COL_OUTLINE)
		# Plank body
		_img_rect(img, plank_x, py, pw, 7, COL_WOOD_MID)
		_img_hline(img, plank_x, plank_x + pw - 1, py + 1, COL_WOOD_LIGHT)
		_img_hline(img, plank_x, plank_x + pw - 1, py + 5, COL_WOOD_DARK)
		_img_hline(img, plank_x, plank_x + pw - 1, py + 6, COL_WOOD_DARK)
		# Crisp snow tufts on top of planks (strong readability!)
		_img_hline(img, plank_x, plank_x + pw - 1, py, COL_SNOW_HI)
		_img_hline(img, plank_x + 1, plank_x + pw - 2, py + 1, COL_SNOW_MID)
		# Iron nails
		_px(img, plank_x + 2, py + 3, COL_IRON_HI)
		_px(img, plank_x + pw - 3, py + 3, COL_IRON_HI)
		plank_x += pw + 2
		p_idx += 1

	return img


# =============================================================================
# TERRAIN & ARCHITECTURAL RENDERER (2688x1280 CRISP 32-BIT PIXEL ART)
# =============================================================================
func _render_terrain() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)

	# PASS 1: Recessed Glowing Emerald Cavern Backdrop (clearly darker/softer than playable rock!)
	_paint_cavern_backdrop(img)

	# PASS 2: Architectural Supports (Tree trunk & boughs, pillars, beams, chains, garlands)
	_paint_architectural_supports(img)

	# PASS 3: Sculpted Solid Terrain (Snowy Crags 'T' & Emerald Cavern Rock 'G')
	_paint_solid_terrain(img)

	# PASS 4: Contextual Walkable Platforms ('L' — timber, roofs, mossy ledges, pine branches)
	_paint_platforms(img)

	return img


func _paint_cavern_backdrop(img: Image) -> void:
	# Spans under Grand Crossroads & Shafts (cols 18..65, rows 27..38)
	var x0 := 19 * T
	var x1 := 65 * T
	var y0 := 28 * T
	var y1 := 39 * T

	# Recessed stone wall with subtle arch-vault shading & radial emerald bioluminescence
	var glow_centers := [
		Vector2(28.0 * T, 34.5 * T),
		Vector2(41.5 * T, 33.8 * T),
		Vector2(55.0 * T, 34.5 * T),
	]
	for y in range(y0, y1):
		for x in range(x0, x1):
			# Organic jagged side openings at cols 19..21 and cols 63..65
			var edge_l := x0 + roundi(sin(float(y) * 0.045) * 14.0 + cos(float(y) * 0.11) * 6.0)
			var edge_r := x1 - roundi(sin(float(y) * 0.04 + 1.2) * 14.0 + cos(float(y) * 0.1) * 6.0)
			if x < edge_l or x > edge_r:
				continue
			# Don't cover open drop shafts at the very top (leave dark arch openings!)
			var in_w_shaft := x >= 24 * T and x < 30 * T and y < 29 * T + 8
			var in_e_shaft := x >= 54 * T and x < 60 * T and y < 29 * T + 8
			if in_w_shaft or in_e_shaft:
				continue

			# Subtle brick/rock stone noise pattern
			var bx := (x / 12 + (y / 8) * 3)
			var by := y / 8
			var hval := ((bx * 73856093) ^ (by * 19349663)) & 255
			var col := COL_CAVE_BG0 if hval < 95 else (COL_CAVE_BG1 if hval < 200 else COL_CAVE_BG2)

			# Radial glowing emerald mist inside the cavern chambers
			var g_strength := 0.0
			for gc in glow_centers:
				var d := Vector2(x, y).distance_to(gc)
				var s := clampf(1.0 - d / 195.0, 0.0, 1.0)
				g_strength = maxf(g_strength, s * s)

			# Ordered Bayer 2x2 pixel-art dithering for emerald glow!
			var bayer := ((((x & 1) * 2) + (y & 1)) * 0.25)
			if g_strength > 0.62 + bayer * 0.15:
				col = COL_CAVE_GLOW2.darkened(0.28)
			elif g_strength > 0.34 + bayer * 0.18:
				col = COL_CAVE_GLOW1.darkened(0.25)
			elif g_strength > 0.14 + bayer * 0.18:
				col = COL_CAVE_GLOW0
			img.set_pixel(x, y, col)

	# Sculpted Recessed Gothic Stone Vault Arches & Ribbed Pillars inside Cavern!
	var pillar_xs: Array[int] = [22 * T + 8, 34 * T + 16, 48 * T + 16, 60 * T + 24]
	for px_c: int in pillar_xs:
		for y in range(29 * T, 38 * T):
			var pw := 16 + roundi(sin(float(y) * 0.03) * 2.0)
			for dx in range(-pw, pw + 1):
				var xx := px_c + dx
				if xx < x0 or xx >= x1:
					continue
				var c := COL_CAVE_BG1
				if abs(dx) > pw - 2:
					c = COL_CAVE_BG0
				elif dx < -pw / 3:
					c = COL_CAVE_ARCH
				elif ((y / 14) + (dx / 10)) % 2 == 0:
					c = COL_CAVE_BG2
				img.set_pixel(xx, y, c)

	# Pointed cavern arch ribs connecting adjacent pillars
	for i in range(pillar_xs.size() - 1):
		var ax0: int = pillar_xs[i]
		var ax1: int = pillar_xs[i + 1]
		var mid_x := (ax0 + ax1) * 0.5
		var half_span := (ax1 - ax0) * 0.5
		for x in range(ax0, ax1):
			var u := absf(float(x) - mid_x) / half_span
			var arch_y := roundi(29.6 * T + u * u * 72.0)
			for dy in range(-10, 8):
				var yy := arch_y + dy
				if yy >= 29 * T and yy < 38 * T:
					var c := COL_CAVE_ARCH if dy < 0 else COL_CAVE_BG1
					if dy == -10 or dy == 7:
						c = COL_CAVE_BG0
					img.set_pixel(x, yy, c)

	# Glowing Emerald Crystal Clusters nestled along the cavern floor background
	var crystal_spots := [
		Vector2i(26 * T, 37 * T), Vector2i(32 * T, 37 * T),
		Vector2i(39 * T, 37 * T), Vector2i(43 * T, 37 * T),
		Vector2i(51 * T, 37 * T), Vector2i(57 * T, 37 * T),
	]
	for cs in crystal_spots:
		_draw_crystal_cluster(img, cs.x, cs.y)

	# Hanging Dark-Emerald Stalactites from Cavern Ceiling
	for sx in range(31 * T + 12, 53 * T - 12, 22):
		var sh := 16 + ((sx * 37) % 34)
		var sw := 5 + ((sx * 13) % 5)
		for dy in range(sh):
			var frac := 1.0 - float(dy) / float(sh)
			var hw := maxi(1, roundi(sw * frac))
			for dx in range(-hw, hw + 1):
				var col := COL_CAVE_ARCH if dx < 0 else COL_CAVE_BG1
				if dy > sh - 8 and abs(dx) <= 1:
					col = COL_CAVE_GLOW2
				if abs(dx) == hw:
					col = COL_CAVE_BG0
				_px(img, sx + dx, 29 * T + 28 + dy, col)


func _draw_crystal_cluster(img: Image, cx: int, base_y: int) -> void:
	var shards := [[-12, 26, 5, -0.25], [-4, 38, 6, -0.08], [5, 32, 6, 0.12], [13, 22, 4, 0.28]]
	for s in shards:
		var ox: int = s[0]
		var sh: int = s[1]
		var sw: int = s[2]
		var lean: float = s[3]
		for dy in range(sh):
			var frac := float(dy) / float(sh)
			var hw := maxi(1, roundi(sw * (1.0 - frac * 0.78)))
			var rx := cx + ox + roundi(dy * lean)
			var ry := base_y - dy
			for dx in range(-hw, hw + 1):
				var col := COL_CAVE_GLOW1
				if dx < 0:
					col = COL_CAVE_GLOW2
				if dx == -hw + 1 or dy > sh - 6:
					col = COL_CAVE_GLOW3
				if abs(dx) == hw:
					col = COL_CAVE_BG0
				_px(img, rx + dx, ry, col)


func _paint_architectural_supports(img: Image) -> void:
	for s in supports_def:
		match s.type:
			"post":
				var x: int = s.col * T + T / 2 - 4
				var y0: int = s.top_r * T + 8
				var y1: int = s.bot_r * T
				_img_rect(img, x - 1, y0, 10, y1 - y0, COL_OUTLINE)
				_img_rect(img, x, y0, 8, y1 - y0, COL_WOOD_MID)
				_img_rect(img, x + 1, y0, 2, y1 - y0, COL_WOOD_LIGHT)
				_img_rect(img, x + 6, y0, 2, y1 - y0, COL_WOOD_DARK)
				# Diagonal wooden cross-braces near top!
				for k in range(18):
					_img_rect(img, x - k, y0 + 2 + k, 4, 4, COL_WOOD_DARK)
					_img_rect(img, x - k + 1, y0 + 3 + k, 2, 2, COL_WOOD_LIGHT)
					_img_rect(img, x + 5 + k, y0 + 2 + k, 4, 4, COL_WOOD_DARK)
					_img_rect(img, x + 6 + k, y0 + 3 + k, 2, 2, COL_WOOD_LIGHT)
			"bracket":
				var x0: int = s.c0 * T + 4
				var x1: int = (s.c1 + 1) * T - 4
				var y0: int = s.r * T + 10
				for k in range(22):
					_img_rect(img, x0 + k, y0 + 22 - k, 5, 4, COL_WOOD_DARK)
					_img_rect(img, x0 + k + 1, y0 + 23 - k, 2, 2, COL_WOOD_LIGHT)
					_img_rect(img, x1 - k - 5, y0 + 22 - k, 5, 4, COL_WOOD_DARK)
					_img_rect(img, x1 - k - 4, y0 + 23 - k, 2, 2, COL_WOOD_LIGHT)
			"chain":
				var cx: int = s.col * T + T / 2
				var y0: int = s.top_r * T + 6
				var y1: int = s.bot_r * T + 2
				var yy := y0
				var link_i := 0
				while yy < y1:
					if link_i % 2 == 0:
						_img_rect(img, cx - 3, yy, 6, 7, COL_OUTLINE)
						_img_rect(img, cx - 2, yy + 1, 4, 5, COL_IRON_MID)
						_img_rect(img, cx - 1, yy + 2, 2, 3, COL_OUTLINE)
						_px(img, cx - 2, yy + 1, COL_IRON_HI)
					else:
						_img_rect(img, cx - 2, yy, 4, 6, COL_OUTLINE)
						_img_rect(img, cx - 1, yy + 1, 2, 4, COL_IRON_HI)
					yy += 5
					link_i += 1
			"moss_pillar":
				var x0: int = s.c0 * T + 6
				var x1: int = (s.c1 + 1) * T - 6
				var y0: int = s.r * T + 8
				var y1: int = s.bot * T
				for y in range(y0, y1):
					var pinch := roundi(sin(float(y - y0) / maxf(1.0, float(y1 - y0)) * PI) * 14.0)
					for x in range(x0 + pinch, x1 - pinch):
						var c := COL_ROCK_MID if ((x / 6 + y / 6) % 2 == 0) else COL_ROCK_DARK
						if x == x0 + pinch or x == x1 - pinch - 1:
							c = COL_OUTLINE
						elif x < x0 + pinch + 5:
							c = COL_ROCK_LIGHT
						img.set_pixel(x, y, c)
			"cavern_arch":
				var x0: int = s.c0 * T + 4
				var x1: int = (s.c1 + 1) * T - 4
				var y0: int = s.r * T + 10
				var y1: int = s.bot * T
				var mid := (x0 + x1) * 0.5
				var half := (x1 - x0) * 0.5
				for y in range(y0, y1):
					for x in range(x0, x1):
						var u := absf(float(x) - mid) / half
						var arch_open_y := y0 + 18.0 + (1.0 - u * u) * 78.0
						if y > arch_open_y and u < 0.72:
							continue
						var c := COL_ROCK_MID if ((x / 8 + y / 8) % 2 == 0) else COL_ROCK_DARK
						if absf(float(y) - arch_open_y) < 3.0 and u < 0.75:
							c = COL_CAVE_GLOW2
						elif x < x0 + 3 or x > x1 - 4:
							c = COL_OUTLINE
						img.set_pixel(x, y, c)
			"tree_trunk":
				# Monumental gnarled ancient pine trunk & spreading limbs anchoring the Canopy Aerie!
				var cx: int = s.col * T + T / 2
				var y0: int = s.top_r * T + 4
				var y1: int = s.bot_r * T + 6
				# Main gnarled trunk
				for y in range(y0, y1):
					var t_f := float(y - y0) / maxf(1.0, float(y1 - y0))
					var hw := roundi(20.0 + t_f * 18.0 + sin(t_f * 9.0) * 4.0)
					var sway := roundi(sin(t_f * 4.5) * 6.0)
					for dx in range(-hw, hw + 1):
						var xx := cx + sway + dx
						var c := COL_WOOD_MID
						if abs(dx) >= hw - 1:
							c = COL_OUTLINE
						elif dx < -hw / 2:
							c = COL_WOOD_LIGHT
						elif ((xx + y / 3) % 7) == 0:
							c = COL_WOOD_DARK
						_px(img, xx, y, c)
				# Massive spreading boughs out to rows 10 & 12 branch platforms
				var boughs := [
					[cx - 10, 10 * T + 18, 29 * T + 16, 10 * T + 10],
					[cx + 10, 10 * T + 18, 54 * T + 16, 10 * T + 10],
					[cx - 12, 12 * T + 18, 34 * T + 8, 12 * T + 12],
					[cx + 12, 12 * T + 18, 49 * T + 24, 12 * T + 12],
					[cx - 8, 8 * T + 20, 37 * T + 8, 8 * T + 10],
					[cx + 8, 8 * T + 20, 46 * T + 24, 8 * T + 10],
				]
				for b in boughs:
					_draw_pine_bough(img, b[0], b[1], b[2], b[3])
			"garland":
				_draw_garland_swag(img, s.x0, s.y0, s.x1, s.y1)


func _draw_pine_bough(img: Image, x0: int, y0: int, x1: int, y1: int) -> void:
	var steps := maxi(abs(x1 - x0), abs(y1 - y0))
	for i in range(steps + 1):
		var u := float(i) / maxf(1.0, float(steps))
		var px_i := roundi(lerpf(x0, x1, u))
		var py_i := roundi(lerpf(y0, y1, u) + sin(u * PI) * 8.0)
		var r := roundi(lerpf(9.0, 4.0, u))
		# Dark pine needles hanging underneath the bough
		for dy in range(-r, r + 5):
			for dx in range(-r, r + 1):
				if dx * dx + dy * dy <= r * r:
					var c := COL_WOOD_MID if dy < 2 else COL_WOOD_DARK
					if dy < -r + 2:
						c = COL_WOOD_LIGHT
					_px(img, px_i + dx, py_i + dy, c)
		if i % 8 == 0:
			for ny in range(r, r + 11):
				var nw := maxi(1, (r + 11 - ny) / 2)
				for nx in range(-nw, nw + 1):
					_px(img, px_i + nx, py_i + ny, COL_PINE_MID if nx < 0 else COL_PINE_DARK)


func _draw_garland_swag(img: Image, x0: int, y0: int, x1: int, y1: int) -> void:
	var span := absf(float(x1 - x0))
	var sag := clampf(span * 0.16, 10.0, 26.0)
	var steps := int(span)
	for i in range(steps + 1):
		var u := float(i) / maxf(1.0, float(steps))
		var x := roundi(lerpf(x0, x1, u))
		var y := roundi(lerpf(y0, y1, u) + sin(u * PI) * sag)
		_img_rect(img, x - 1, y - 1, 3, 4, COL_PINE_DARK)
		_px(img, x, y, COL_PINE_MID)
		if i % 5 == 0:
			_px(img, x, y - 1, COL_PINE_LIGHT)
		if i % 16 == 8:
			# Tiny glowing cursed-lime or Christmas-crimson fairy bulb!
			var bulb := COL_MOSS_BRIGHT if ((i / 16) % 2 == 0) else Color("ff4455")
			var core := COL_SNOW_HI if ((i / 16) % 2 == 0) else Color("ffbb99")
			_img_rect(img, x - 1, y + 2, 3, 3, bulb)
			_px(img, x, y + 3, core)


func _paint_solid_terrain(img: Image) -> void:
	# Sample organic interior rock pixels from the PixelLab tileset centers
	var snow_fill := snow_tile_tex.get_region(Rect2i(32, 32, 32, 32))
	var cave_fill := cave_tile_tex.get_region(Rect2i(32, 32, 32, 32))

	# Step 3A: Fill sculpted organic rock bodies (beveled outer corners so ZERO boxy grid look!)
	for r in ROWS:
		for c in COLS:
			var ch := _cell(c, r)
			if ch != "T" and ch != "G":
				continue
			var up := _is_solid(c, r - 1)
			var dn := _is_solid(c, r + 1)
			var lf := _is_solid(c - 1, r)
			var rt := _is_solid(c + 1, r)
			var src_tex := snow_fill if ch == "T" else cave_fill
			var ox := c * T
			var oy := r * T

			for ty in T:
				for tx in T:
					# Sculpt organic corner bevels & jagged undersides
					if not up and not lf and tx + ty < 6:
						continue
					if not up and not rt and (T - 1 - tx) + ty < 6:
						continue
					if not dn and not lf and tx + (T - 1 - ty) < 11:
						continue
					if not dn and not rt and (T - 1 - tx) + (T - 1 - ty) < 11:
						continue
					# Jagged rocky overhang bottom edge when air is below!
					if not dn and ty >= T - 6:
						var jag := roundi(sin(float(ox + tx) * 0.16) * 3.0 + cos(float(ox + tx) * 0.37) * 2.5)
						if ty > T - 4 + jag:
							continue

					# Sample PixelLab stone texture with subtle macro rock stratification
					var p := src_tex.get_pixel((tx + (c % 3) * 11) % 32, (ty + (r % 3) * 13) % 32)
					if p.a < 0.5:
						p = COL_ROCK_MID
					# Subtle depth darkening deeper underground / lower inside masses
					if up and dn and lf and rt:
						p = p.darkened(0.18)
					elif not dn and ty > T - 10:
						p = p.darkened(0.28)
					# Side bevel rim lighting
					if not lf and tx < 4:
						p = p.lightened(0.12)
					elif not rt and tx >= T - 4:
						p = p.darkened(0.22)
					img.set_pixel(ox + tx, oy + ty, p)

	# Step 3B: Crisp 1px dark silhouette outlines on exposed rock faces
	var outline_pts: Array[Vector2i] = []
	for r in ROWS:
		for c in COLS:
			if not _is_solid(c, r):
				continue
			var ox := c * T
			var oy := r * T
			for ty in T:
				for tx in T:
					var x := ox + tx
					var y := oy + ty
					if img.get_pixel(x, y).a < 0.5:
						continue
					var edge := false
					var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
					for d: Vector2i in dirs:
						var nx: int = x + d.x
						var ny: int = y + d.y
						if nx >= 0 and nx < W and ny >= 0 and ny < H:
							if img.get_pixel(nx, ny).a < 0.5:
								edge = true
								break
					if edge:
						outline_pts.append(Vector2i(x, y))
	for pt in outline_pts:
		img.set_pixel(pt.x, pt.y, COL_OUTLINE)

	# Step 3C: Lush Organic Snowdrifts + Crystal Icicles on exposed 'T' tops,
	#          and Glowing Emerald Moss Crust on exposed 'G' tops!
	for r in ROWS:
		for c in COLS:
			var ch := _cell(c, r)
			if (ch != "T" and ch != "G") or _is_solid(c, r - 1):
				continue
			var ox := c * T
			var oy := r * T
			var is_snow := ch == "T"
			for tx in T:
				var wx := ox + tx
				if img.get_pixel(wx, oy + 6).a < 0.5:
					continue
				var wave := roundi(sin(float(wx) * 0.14) * 2.4 + cos(float(wx) * 0.31) * 1.4)
				var depth := (8 if is_snow else 7) + wave
				# Slight crisp top lip rising 1-2 px above tile top for lush snowy feel
				var top_lip := -2 if (is_snow and (wx % 9) < 6) else -1
				if is_snow:
					_px(img, wx, oy + top_lip - 1, COL_OUTLINE)
					for dy in range(top_lip, depth):
						var col := COL_SNOW_HI
						if dy >= depth - 2:
							col = COL_SNOW_DEEP
						elif dy >= depth - 4:
							col = COL_SNOW_SHAD
						elif dy >= 2:
							col = COL_SNOW_MID
						_px(img, wx, oy + dy, col)
					_px(img, wx, oy + depth, COL_OUTLINE)
				else:
					# Glowing Emerald Cavern Moss Crust!
					_px(img, wx, oy + top_lip - 1, COL_OUTLINE)
					for dy in range(top_lip, depth):
						var col := COL_MOSS_HI if dy <= 0 else (COL_MOSS_BRIGHT if dy <= 2 else (COL_MOSS_MID if dy <= depth - 2 else COL_MOSS_DARK))
						_px(img, wx, oy + dy, col)
					_px(img, wx, oy + depth, COL_OUTLINE)

	# Step 3D: Hanging Crystal Icicles & Rock Spurs along exposed cliff undersides!
	for r in range(ROWS - 1):
		for c in COLS:
			var ch := _cell(c, r)
			if (ch != "T" and ch != "G") or _is_solid(c, r + 1):
				continue
			# Don't hang huge icicles right over ladders or walkways where they'd clutter
			var ox := c * T
			var oy := (r + 1) * T
			var icicle_offsets: Array[int] = [6, 16, 25]
			for k: int in icicle_offsets:
				var wx: int = ox + k
				var seed_v: int = (wx * 2654435761 + oy * 1597334677) & 255
				if seed_v < 110:
					continue
				var ih: int = 6 + (seed_v % 13)
				var iw: int = 2 + (seed_v % 2)
				for dy in range(ih):
					var hw := maxi(0, roundi(iw * (1.0 - float(dy) / float(ih))))
					for dx in range(-hw, hw + 1):
						var ic_col := COL_ICE_HI if dx < 0 else (COL_ICE_MID if dx == 0 else COL_ICE_DARK)
						if ch == "G":
							ic_col = COL_MOSS_BRIGHT if dx <= 0 else COL_MOSS_DARK
						_px(img, wx + dx, oy - 3 + dy, ic_col)


func _paint_platforms(img: Image) -> void:
	# Group horizontal runs of 'L' cells by row & style so ends have finished timber caps / sculpted edges!
	for r in ROWS:
		var c := 0
		while c < COLS:
			if _cell(c, r) != "L":
				c += 1
				continue
			var st: String = plat_style.get(Vector2i(c, r), "timber")
			var start := c
			while c < COLS and _cell(c, r) == "L" and plat_style.get(Vector2i(c, r), "timber") == st:
				c += 1
			var end_c := c - 1
			_draw_platform_run(img, start, end_c, r, st)


func _draw_platform_run(img: Image, c0: int, c1: int, r: int, style: String) -> void:
	var x0 := c0 * T
	var x1 := (c1 + 1) * T
	var y0 := r * T

	match style:
		"timber":
			# Sturdy weathered timber catwalk with iron end-caps, diagonal Christmas red/green trim & crisp snow top!
			var h := 13
			_img_rect(img, x0, y0 - 1, x1 - x0, h + 2, COL_OUTLINE)
			_img_rect(img, x0 + 1, y0, x1 - x0 - 2, h, COL_WOOD_MID)
			# Plank seams & festive accent band
			for x in range(x0 + 2, x1 - 2):
				_px(img, x, y0 + 3, COL_WOOD_LIGHT)
				_px(img, x, y0 + 4, COL_WOOD_LIGHT)
				_px(img, x, y0 + h - 2, COL_WOOD_DARK)
				_px(img, x, y0 + h - 1, COL_WOOD_DARK)
				# Subtle diagonal festive trim band on underside beam
				var stripe := ((x / 6) % 3)
				if stripe == 0:
					_px(img, x, y0 + 7, COL_CRIMSON)
					_px(img, x, y0 + 8, COL_CRIMSON_DARK)
				elif stripe == 1:
					_px(img, x, y0 + 7, COL_PINE_LIGHT)
					_px(img, x, y0 + 8, COL_PINE_DARK)
				if (x - x0) % 16 == 0:
					_img_vline(img, x, y0 + 3, y0 + h - 2, COL_WOOD_DARK)
					_px(img, x + 2, y0 + 5, COL_IRON_HI)
			# Iron end brackets
			for ex in [x0 + 1, x1 - 5]:
				_img_rect(img, ex, y0 + 2, 4, h - 2, COL_IRON_MID)
				_px(img, ex + 1, y0 + 4, COL_IRON_HI)
				_px(img, ex + 1, y0 + h - 3, COL_IRON_DARK)
			# High-contrast snow crust across top for crisp readability!
			for x in range(x0 + 1, x1 - 1):
				var sw := 3 + roundi(sin(float(x) * 0.25) * 1.1)
				_px(img, x, y0 - 1, COL_OUTLINE)
				for dy in range(sw):
					_px(img, x, y0 + dy, COL_SNOW_HI if dy == 0 else (COL_SNOW_MID if dy == 1 else COL_SNOW_SHAD))

		"roof":
			# Snow-draped crooked cottage eave / roof walkway with scalloped shingles & icicles!
			var h := 14
			_img_rect(img, x0, y0 - 1, x1 - x0, h + 1, COL_OUTLINE)
			_img_rect(img, x0 + 1, y0 + 4, x1 - x0 - 2, h - 5, COL_WOOD_MID)
			for x in range(x0 + 2, x1 - 2):
				# Shingle scallops
				var sc := (x % 8)
				_px(img, x, y0 + 5, COL_CRIMSON if sc < 6 else COL_CRIMSON_DARK)
				_px(img, x, y0 + 6, COL_CRIMSON_DARK)
				_px(img, x, y0 + 8, COL_WOOD_LIGHT)
				_px(img, x, y0 + 10, COL_WOOD_DARK)
				# Thick billowing snow roof cap
				var snow_d := 5 + roundi(sin(float(x) * 0.22) * 1.6)
				_px(img, x, y0 - 2, COL_OUTLINE)
				for dy in range(-1, snow_d):
					_px(img, x, y0 + dy, COL_SNOW_HI if dy <= 0 else (COL_SNOW_MID if dy <= 2 else COL_SNOW_SHAD))
				# Tiny icicles along roof eaves
				if (x - x0) % 14 == 5:
					for iy in range(6):
						_px(img, x, y0 + h + iy, COL_ICE_HI if iy < 3 else COL_ICE_MID)
						if iy < 3:
							_px(img, x + 1, y0 + h + iy, COL_ICE_DARK)

		"moss":
			# Sculpted glowing emerald cavern stone shelf!
			var h := 15
			for x in range(x0, x1):
				var end_d := mini(x - x0, x1 - 1 - x)
				var local_h := mini(h, 6 + end_d)
				var jag := roundi(sin(float(x) * 0.23) * 2.0)
				local_h = maxi(6, local_h + jag)
				_px(img, x, y0 - 1, COL_OUTLINE)
				for dy in range(local_h):
					var c := COL_ROCK_MID if ((x / 5 + dy / 4) % 2 == 0) else COL_ROCK_DARK
					if dy < 2:
						c = COL_MOSS_HI if dy == 0 else COL_MOSS_BRIGHT
					elif dy < 5:
						c = COL_MOSS_MID if (x % 3 != 0) else COL_MOSS_DARK
					elif dy >= local_h - 2:
						c = COL_OUTLINE
					_px(img, x, y0 + dy, c)

		"branch":
			# Giant snow-crowned ancient pine bough deck reinforced with treehouse planks!
			var h := 14
			for x in range(x0, x1):
				var end_d := mini(x - x0, x1 - 1 - x)
				var local_h := mini(h, 7 + end_d)
				_px(img, x, y0 - 2, COL_OUTLINE)
				# Dense snow-topped pine foliage + timber deck trim
				var sw := 4 + roundi(sin(float(x) * 0.19) * 1.4)
				for dy in range(-1, local_h):
					var c := COL_PINE_DARK
					if dy < sw:
						c = COL_SNOW_HI if dy <= 0 else (COL_SNOW_MID if dy <= 2 else COL_SNOW_SHAD)
					elif dy < sw + 3:
						c = COL_WOOD_LIGHT if dy == sw else COL_WOOD_MID
					elif dy < local_h - 1:
						c = COL_PINE_LIGHT if ((x + dy) % 5 == 0) else COL_PINE_MID
					else:
						c = COL_OUTLINE
					_px(img, x, y0 + dy, c)
				# Hanging pine tufts & moss tendrils under branches
				if (x - x0) % 11 == 4 and end_d > 6:
					for ty in range(7):
						_px(img, x, y0 + local_h + ty, COL_PINE_MID if ty < 4 else COL_MOSS_MID)


# =============================================================================
# 4-LAYER CRISP 32-BIT PIXEL ART PARALLAX NIGHT BACKDROP (688x384 SEAMLESS!)
# Matches the iconic midnight-blue, cursed Grinch moon, aurora, violet peaks &
# dark emerald pine forest palette of grinch_arena_parallax_16x9.png!
# =============================================================================
func _render_parallax_layers() -> Dictionary:
	var pw := 688
	var ph := 384
	var out_dir := ProjectSettings.globalize_path(OUT_DIR)

	# --- LAYER 0: Midnight Starry Sky + Glowing Cursed Grinch Moon + Aurora ---
	var sky := Image.create(pw, ph, false, Image.FORMAT_RGBA8)
	var sky_stops: Array[Color] = [
		Color("060916"), Color("0a1026"), Color("101836"),
		Color("182247"), Color("222c57"), Color("2b3563")
	]
	for y in ph:
		var t_f := float(y) / float(ph - 1) * float(sky_stops.size() - 1)
		var i0 := mini(int(t_f), sky_stops.size() - 2)
		var frac := t_f - float(i0)
		for x in pw:
			var bayer := float(((x & 1) * 2 + (y & 1))) * 0.25
			var col := sky_stops[i0 + 1] if frac > bayer + 0.1 else sky_stops[i0]
			sky.set_pixel(x, y, col)

	# Crisp pixel-art stars & tiny twinkling diamond cross-stars
	for s in 190:
		var sx := rng.randi_range(2, pw - 3)
		var sy := rng.randi_range(4, 210)
		var star_c := Color("d6eeff") if (s % 4 != 0) else Color("b6ff8f")
		if s % 14 == 0:
			_px(sky, sx, sy, Color.WHITE)
			_px(sky, sx - 1, sy, star_c)
			_px(sky, sx + 1, sy, star_c)
			_px(sky, sx, sy - 1, star_c)
			_px(sky, sx, sy + 1, star_c)
		else:
			_px(sky, sx, sy, star_c if (s % 2 == 0) else Color("6a82b5"))

	# Seamless Horizontally-Wrapping Emerald Aurora Borealis Ribbons!
	for x in pw:
		var ang := float(x) / float(pw) * TAU
		var ribbons := [
			[84.0 + sin(ang) * 26.0 + sin(ang * 2.0 + 0.8) * 14.0, 26.0],
			[122.0 + cos(ang + 0.4) * 22.0 + sin(ang * 3.0) * 9.0, 18.0],
		]
		for rb in ribbons:
			var cy: float = rb[0]
			var thick: float = rb[1]
			for dy in range(-int(thick), int(thick) + 1):
				var y := roundi(cy) + dy
				if y < 0 or y >= ph:
					continue
				var fade := 1.0 - absf(float(dy)) / thick
				var bayer := float(((x & 1) * 2 + (y & 1))) * 0.25
				if fade * fade > bayer * 0.85 + 0.12:
					var ac := Color("194a42") if fade < 0.45 else (Color("308a66") if fade < 0.72 else Color("6ad98a"))
					sky.set_pixel(x, y, sky.get_pixel(x, y).lerp(ac, 0.72))

	# Iconic Glowing Cursed Grinch Full Moon (centered in upper sky!)
	var mx := 344
	var my := 92
	var mr := 44
	for y in range(my - mr - 36, my + mr + 37):
		for x in range(mx - mr - 36, mx + mr + 37):
			if x < 0 or x >= pw or y < 0 or y >= ph:
				continue
			var d := Vector2(x - mx, y - my).length()
			if d <= mr:
				# Crisp pixel-art moon craters in cursed lime-emerald tones!
				var n := sin(float(x) * 0.14) * cos(float(y) * 0.16) + sin(float(x + y) * 0.09) * 0.6
				var mc := Color("a8ff75")
				if d > mr - 3.5:
					mc = Color("6ae854")
				elif n > 0.55:
					mc = Color("76e65a")
				elif n < -0.45:
					mc = Color("d8ffaa")
				sky.set_pixel(x, y, mc)
			elif d <= mr + 36:
				var glow := 1.0 - (d - mr) / 36.0
				var bayer := float(((x & 1) * 2 + (y & 1))) * 0.25
				if glow * glow > bayer * 0.65:
					var gc := Color("4de05e") if glow > 0.6 else (Color("1f8a52") if glow > 0.3 else Color("114038"))
					sky.set_pixel(x, y, sky.get_pixel(x, y).lerp(gc, clampf(glow * 0.85, 0.15, 0.85)))

	sky.save_png(out_dir.path_join("bg_sky.png"))

	# --- LAYER 1: Far Jagged Snowy Mountains (Seamless X!) ---
	var mtn := Image.create(pw, ph, false, Image.FORMAT_RGBA8)
	# Back hazy indigo ridge
	_draw_mountain_ridge(mtn, pw, ph, 224.0, [
		[0.08, 62.0], [0.24, 48.0], [0.42, 74.0], [0.60, 56.0], [0.78, 68.0], [0.94, 52.0]
	], Color("282a54"), Color("3a3b6e"), Color("7885b8"), false)
	# Dramatic foreground moonlit violet-indigo alpine peaks with crisp icy snow rims
	_draw_mountain_ridge(mtn, pw, ph, 266.0, [
		[0.05, 84.0], [0.19, 64.0], [0.36, 98.0], [0.51, 118.0], [0.68, 78.0], [0.85, 92.0]
	], Color("181a38"), Color("2b2d59"), Color("c2e4ff"), true)
	mtn.save_png(out_dir.path_join("bg_mountains.png"))

	# --- LAYER 2: Mid Cursed Pine Forest + Distant Twinkling Village Lights (Seamless X!) ---
	var fmid := Image.create(pw, ph, false, Image.FORMAT_RGBA8)
	for x in pw:
		var ang := float(x) / float(pw) * TAU
		var ridge_y := roundi(278.0 + sin(ang * 2.0) * 14.0 + cos(ang * 5.0) * 6.0)
		for y in range(ridge_y, ph):
			var c := Color("0d262b") if y < ridge_y + 18 else Color("081b21")
			fmid.set_pixel(x, y, c)
	# Mid pine spires silhouette
	for i in range(0, pw, 14):
		var tx := (i + (i * 19) % 7) % pw
		var base_y := roundi(286.0 + sin(float(tx) / float(pw) * TAU * 2.0) * 12.0)
		var th := 30 + ((i * 37) % 34)
		_draw_bg_pine_wrap(fmid, pw, tx, base_y, th, Color("0a2926"), Color("164a3b"), Color("4ca87a"))
	# Tiny twinkling distant emerald & warm-gold Christmas village lights nestled in the valley!
	for l in 65:
		var lx := rng.randi_range(0, pw - 1)
		var ly := rng.randi_range(288, 326)
		var lc := Color("88ff5e") if (l % 3 != 0) else Color("ffd66b")
		_px(fmid, lx, ly, lc)
		if l % 2 == 0:
			_px(fmid, (lx + 1) % pw, ly, lc.darkened(0.3))
	fmid.save_png(out_dir.path_join("bg_forest_mid.png"))

	# --- LAYER 3: Near Dark Gnarled Conifer Silhouettes & Night Mist (Seamless X!) ---
	var fnear := Image.create(pw, ph, false, Image.FORMAT_RGBA8)
	for x in pw:
		var ang := float(x) / float(pw) * TAU
		var floor_y := roundi(346.0 + sin(ang * 3.0) * 8.0)
		for y in range(floor_y, ph):
			fnear.set_pixel(x, y, Color("050e17"))
	for i in range(0, pw, 36):
		var tx := (i + (i * 23) % 13) % pw
		var th := 58 + ((i * 41) % 52)
		_draw_bg_pine_wrap(fnear, pw, tx, 368, th, Color("06141c"), Color("0c2928"), Color("1d5943"))
	fnear.save_png(out_dir.path_join("bg_forest_near.png"))

	# Composite fallback `background.png`
	var comp := sky.duplicate()
	comp.blend_rect(mtn, Rect2i(0, 0, pw, ph), Vector2i.ZERO)
	comp.blend_rect(fmid, Rect2i(0, 0, pw, ph), Vector2i.ZERO)
	comp.blend_rect(fnear, Rect2i(0, 0, pw, ph), Vector2i.ZERO)
	comp.save_png(out_dir.path_join("background.png"))

	return {"sky": sky, "mtn": mtn, "fmid": fmid, "fnear": fnear, "comp": comp}


func _draw_mountain_ridge(img: Image, pw: int, ph: int, base_y: float, peaks: Array, col_dark: Color, col_mid: Color, col_snow: Color, draw_snow: bool) -> void:
	var heights := PackedFloat32Array()
	heights.resize(pw)
	for x in pw:
		var u := float(x) / float(pw)
		var h := 0.0
		for pk in peaks:
			var pc: float = pk[0]
			var ph_v: float = pk[1]
			var d := absf(u - pc)
			d = minf(d, 1.0 - d)   # wrap seamlessly!
			var cone := maxf(0.0, 1.0 - d * 7.2)
			h = maxf(h, cone * ph_v)
		# Crisp craggy rock ridges (harmonic wrap)
		var ang := u * TAU
		h += sin(ang * 13.0) * 4.5 + cos(ang * 29.0) * 2.2
		heights[x] = base_y - maxf(0.0, h)

	for x in pw:
		var top_y := roundi(heights[x])
		var slope := heights[(x + 1) % pw] - heights[(x + pw - 1) % pw]
		var lit_side := slope < 0.0   # left slopes catch the moonlit glow!
		for y in range(maxi(0, top_y), ph):
			var depth := y - top_y
			var col := col_mid if lit_side else col_dark
			if draw_snow and depth < (16 if lit_side else 5):
				var snow_jag := roundi(sin(float(x) * 0.28) * 4.0)
				if depth < (13 + snow_jag if lit_side else 4 + snow_jag / 2):
					col = col_snow if (lit_side and depth < 7) else col_snow.darkened(0.28)
			elif depth > 50:
				col = col_dark
			img.set_pixel(x, y, col)


func _draw_bg_pine_wrap(img: Image, pw: int, cx: int, base_y: int, h: int, col_dark: Color, col_mid: Color, col_rim: Color) -> void:
	var tiers := maxi(4, h / 10)
	for t in tiers:
		var u := float(t) / float(tiers)
		var ty := base_y - h + roundi(u * h)
		var th := maxi(7, h / tiers + 5)
		var max_w := roundi(lerpf(3.0, float(h) * 0.28, u))
		for dy in range(th):
			var hw := roundi(float(max_w) * (float(dy) / float(th)))
			for dx in range(-hw, hw + 1):
				var xx := (cx + dx + pw) % pw
				var yy := ty + dy
				if yy < 0 or yy >= img.get_height():
					continue
				var c := col_dark
				if dx < -hw / 2 + 1:
					c = col_rim if dy < 3 else col_mid
				elif dx < 0:
					c = col_mid
				img.set_pixel(xx, yy, c)


# =============================================================================
# WRITE CELLS.TXT, MANIFEST.JSON, LIGHTS.JSON & FULL PREVIEW
# =============================================================================
func _write_cells_txt() -> void:
	var lines: PackedStringArray = []
	for r in ROWS:
		var row_str := ""
		for c in COLS:
			row_str += grid[r][c]
		lines.append("%d %s" % [r, row_str])
	var f := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR.path_join("cells.txt")), FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()


func _write_manifest_and_lights() -> void:
	var manifest := {
		"version": "2.0.0",
		"arenaName": "The Grinch's Cursed Arena",
		"pureEnvironmentOnly": true,
		"totalObjects": objects_out.size(),
		"objects": objects_out,
	}
	var mf := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR.path_join("objects/manifest.json")), FileAccess.WRITE)
	mf.store_string(JSON.stringify(manifest, "  "))
	mf.close()

	var lf := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR.path_join("lights.json")), FileAccess.WRITE)
	lf.store_string(JSON.stringify({"lights": lights_out}, "  "))
	lf.close()


func _render_full_preview(terrain: Image, bg_layers: Dictionary) -> void:
	# Pure-environment composite render (parallax night backdrop + terrain + all props + soft lantern glow)
	var prev := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var bg: Image = bg_layers.comp
	# Scale crisp 688x384 night backdrop to fill full 2688x1280 vista with nearest-neighbor pixel art!
	var bg_scaled := bg.duplicate()
	bg_scaled.resize(W, H, Image.INTERPOLATE_NEAREST)
	prev.blit_rect(bg_scaled, Rect2i(0, 0, W, H), Vector2i.ZERO)

	# Blend terrain
	prev.blend_rect(terrain, Rect2i(0, 0, W, H), Vector2i.ZERO)

	# Blend objects sorted by layer
	var sorted := objects_out.duplicate()
	sorted.sort_custom(func(a, b): return int(a.layer) < int(b.layer))
	var obj_dir := ProjectSettings.globalize_path(OUT_DIR.path_join("objects"))
	for o in sorted:
		var oimg := Image.load_from_file(obj_dir.path_join(o.filename))
		if o.get("flip_h", false):
			oimg.flip_x()
		prev.blend_rect(oimg, Rect2i(0, 0, oimg.get_width(), oimg.get_height()), Vector2i(int(o.boundingBox.x), int(o.boundingBox.y)))

	# Add subtle atmospheric emerald lantern halos on preview
	for lt in lights_out:
		var cx := int(lt.x)
		var cy := int(lt.y)
		var rad := int(lt.radius * 0.55)
		var lc := Color(lt.color)
		for y in range(maxi(0, cy - rad), mini(H, cy + rad)):
			for x in range(maxi(0, cx - rad), mini(W, cx + rad)):
				var d := Vector2(x - cx, y - cy).length()
				if d >= rad:
					continue
				var a := pow(1.0 - d / float(rad), 2.2) * 0.28 * float(lt.energy)
				var dst := prev.get_pixel(x, y)
				prev.set_pixel(x, y, Color(
					minf(1.0, dst.r + lc.r * a),
					minf(1.0, dst.g + lc.g * a),
					minf(1.0, dst.b + lc.b * a),
					1.0
				))

	prev.save_png(ProjectSettings.globalize_path(OUT_DIR.path_join("grinch_cursed_arena_preview.png")))

	# Save 4 zoomed-in 1:1 inspection crops into scratch for visual QA!
	var scratch := "/Users/yxnnxriel/.gemini/antigravity/brain/ce7b82f7-bc4e-4d3e-b545-3b818f4afc91/scratch"
	prev.get_region(Rect2i(0, 220, 920, 660)).save_png(scratch + "/crop_west.png")
	prev.get_region(Rect2i(860, 160, 960, 620)).save_png(scratch + "/crop_center_upper.png")
	prev.get_region(Rect2i(760, 740, 1160, 540)).save_png(scratch + "/crop_cavern_crossroads.png")
	prev.get_region(Rect2i(1760, 220, 928, 660)).save_png(scratch + "/crop_east.png")


# =============================================================================
# LOW-LEVEL PIXEL HELPERS
# =============================================================================
func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
		img.set_pixel(x, y, col)


func _img_rect(img: Image, x: int, y: int, rw: int, rh: int, col: Color) -> void:
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(img.get_width(), x + rw)
	var y1 := mini(img.get_height(), y + rh)
	for yy in range(y0, y1):
		for xx in range(x0, x1):
			img.set_pixel(xx, yy, col)


func _img_hline(img: Image, x0: int, x1: int, y: int, col: Color) -> void:
	if y < 0 or y >= img.get_height():
		return
	for x in range(maxi(0, x0), mini(img.get_width() - 1, x1) + 1):
		img.set_pixel(x, y, col)


func _img_vline(img: Image, x: int, y0: int, y1: int, col: Color) -> void:
	if x < 0 or x >= img.get_width():
		return
	for y in range(maxi(0, y0), mini(img.get_height() - 1, y1) + 1):
		img.set_pixel(x, y, col)
