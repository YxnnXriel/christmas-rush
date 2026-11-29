class_name PixelLabLoader
extends RefCounted
## Construit un SpriteFrames à partir d'un personnage PixelLab exporté (ZIP décompressé).
##
## Structure PixelLab :  <dossier>/[<state>/]rotations/<direction>.png
##                       <dossier>/[<state>/]animations/<Nom>/<direction>/frame_000.png ...
## Le fichier JSON du personnage associe chaque "rôle" (idle, walk, jump...) à un dossier
## d'animation, avec options : from / to / skip (frames), reverse, fps, loop, anchor,
## ou 'rotation': true pour utiliser la pose fixe quand l'animation n'existe pas.
## Animations produites : "<role>_<direction>", ex. "walk_east".


static func build(folder: String, cfg: Dictionary) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var root := find_root(folder)
	if root == "":
		push_error("PixelLab : aucun dossier 'rotations' dans %s" % folder)
		return frames
	var wanted: Array = cfg.get("directions", [])
	var anims: Dictionary = cfg.get("animations", {})
	# Toile commune assez grande pour toutes les anims (PixelLab exporte en 68, 80, 124, 152 px...),
	# pieds sur une même ligne de sol.
	var lay := layout(folder, cfg)
	var canvas: Vector2i = lay.canvas
	var baseline: int = lay.baseline
	var variant := RegEx.create_from_string("-[0-9a-f]{8}$")  # ex. "west-13273b3f" -> "west"
	for role in anims:
		var a: Dictionary = anims[role]
		var fps := float(a.get("fps", 10))
		var loop := bool(a.get("loop", true))
		# Pas d'animation : pose fixe (rotation) sur 1 frame
		if a.get("rotation", false):
			for dir_name in (wanted if not wanted.is_empty() else ["east", "west"]):
				var tex := _texture(root.path_join("rotations").path_join(dir_name + ".png"))
				if tex:
					var anim: String = role + "_" + dir_name
					frames.add_animation(anim)
					frames.set_animation_loop(anim, loop)
					var img := tex.get_image()
					img.decompress()
					img.convert(Image.FORMAT_RGBA8)
					var pos := Vector2i((canvas.x - img.get_width()) / 2, baseline - img.get_used_rect().end.y)
					frames.add_frame(anim, ImageTexture.create_from_image(_place(img, canvas, pos)))
			continue
		var src := root.path_join("animations").path_join(a.src)
		if not DirAccess.dir_exists_absolute(src):
			push_warning("PixelLab : animation introuvable pour '%s' : %s" % [role, src])
			continue
		var dirs := Array(DirAccess.get_directories_at(src))
		dirs.sort()
		var role_dirs: Array = a.get("directions", wanted)   # ex. grimpe : ["north"] (vu de dos)
		for dir_folder in dirs:
			var dir_name: String = variant.sub(dir_folder, "")
			if not role_dirs.is_empty() and not role_dirs.has(dir_name):
				continue
			var anim: String = role + "_" + dir_name
			if frames.has_animation(anim):
				continue  # plusieurs versions de la même direction : on garde la première
			var pngs := _list_pngs(src.path_join(dir_folder))
			if pngs.is_empty():
				continue
			# from / to / skip = numéros de frames du dossier PixelLab
			var from := clampi(int(a.get("from", 0)), 0, pngs.size() - 1)
			var to := clampi(int(a.get("to", pngs.size() - 1)), from, pngs.size() - 1)
			var skip: Array = a.get("skip", []).map(func(v): return int(v))
			var selection: Array[String] = []
			for i in range(from, to + 1):
				if not skip.has(i):
					selection.append(pngs[i])
			if a.get("reverse", false):
				selection.reverse()
			frames.add_animation(anim)
			frames.set_animation_speed(anim, fps)
			frames.set_animation_loop(anim, loop)
			# Recalage vertical (PixelLab ne place pas les pieds au même y partout) :
			#  "frame" -> chaque frame a les pieds sur la ligne de sol (anims au sol)
			#  "anim"  -> toute l'anim est décalée d'un bloc, le pied le plus bas touche le sol
			#             (sauts : on garde la montée/descente dessinée)
			var anchor: String = a.get("anchor", "frame")
			var images := {}
			var lowest := 0
			for i in pngs.size():
				var tex := _texture(src.path_join(dir_folder).path_join(pngs[i]))
				if tex == null:
					continue
				var img := tex.get_image()
				img.decompress()
				img.convert(Image.FORMAT_RGBA8)
				images[pngs[i]] = img
				if not skip.has(i):
					lowest = maxi(lowest, img.get_used_rect().end.y)
			for png in selection:
				if not images.has(png):
					continue
				var img: Image = images[png]
				var bottom := img.get_used_rect().end.y if anchor == "frame" else lowest
				var pos := Vector2i((canvas.x - img.get_width()) / 2, baseline - bottom)
				frames.add_frame(anim, ImageTexture.create_from_image(_place(img, canvas, pos)))
	return frames


## Copie img sur une toile transparente de taille canvas, coin haut-gauche en pos (avec découpe).
static func _place(img: Image, canvas: Vector2i, pos: Vector2i) -> Image:
	var out := Image.create(canvas.x, canvas.y, false, Image.FORMAT_RGBA8)
	var src := Rect2i(Vector2i.ZERO, img.get_size())
	var dst := pos
	if dst.x < 0:
		src.position.x -= dst.x; src.size.x += dst.x; dst.x = 0
	if dst.y < 0:
		src.position.y -= dst.y; src.size.y += dst.y; dst.y = 0
	src.size.x = mini(src.size.x, canvas.x - dst.x)
	src.size.y = mini(src.size.y, canvas.y - dst.y)
	if src.size.x > 0 and src.size.y > 0:
		out.blit_rect(img, src, dst)
	return out


## Zone réellement dessinée (pixels non transparents) d'une rotation : sert à caler pieds et collision.
static func used_rect(folder: String, direction: String) -> Rect2i:
	var root := find_root(folder)
	var tex := _texture(root.path_join("rotations").path_join(direction + ".png"))
	if tex == null:
		return Rect2i()
	return tex.get_image().get_used_rect()


## Toile commune (la plus grande image parmi la rotation et les anims utilisées) et ligne des pieds.
static func layout(folder: String, cfg: Dictionary) -> Dictionary:
	var root := find_root(folder)
	var rot := _texture(root.path_join("rotations/east.png"))
	var rot_size := Vector2i(rot.get_size()) if rot else Vector2i(80, 80)
	var canvas := rot_size
	for role in cfg.get("animations", {}):
		var a: Dictionary = cfg.animations[role]
		if not a.has("src"):
			continue
		var src := root.path_join("animations").path_join(a.src)
		if not DirAccess.dir_exists_absolute(src):
			continue
		for d in DirAccess.get_directories_at(src):
			var pngs := _list_pngs(src.path_join(d))
			if not pngs.is_empty():
				var t := _texture(src.path_join(d).path_join(pngs[0]))
				if t:
					canvas = Vector2i(maxi(canvas.x, int(t.get_width())), maxi(canvas.y, int(t.get_height())))
	var rot_feet := rot.get_image().get_used_rect().end.y if rot else rot_size.y
	return {"canvas": canvas, "baseline": rot_feet + (canvas.y - rot_size.y) / 2}


## Décalage vertical à donner au sprite (centré) pour que les pieds soient à l'origine du nœud.
static func foot_offset(folder: String, cfg: Dictionary) -> float:
	var lay := layout(folder, cfg)
	return lay.canvas.y / 2.0 - lay.baseline


static func find_root(folder: String) -> String:
	if DirAccess.dir_exists_absolute(folder.path_join("rotations")):
		return folder
	if DirAccess.dir_exists_absolute(folder):
		for sub in DirAccess.get_directories_at(folder):
			if DirAccess.dir_exists_absolute(folder.path_join(sub).path_join("rotations")):
				return folder.path_join(sub)
	return ""


static func _list_pngs(path: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(path):
		var clean := f.trim_suffix(".import").trim_suffix(".remap")
		if clean.get_extension().to_lower() == "png" and not out.has(clean):
			out.append(clean)
	out.sort()
	return out


static func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	# PNG pas encore importé par l'éditeur : lecture directe
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(img) if img else null
