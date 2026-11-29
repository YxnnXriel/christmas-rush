extends Node
## État global (autoload) : personnage choisi dans le menu.

const CHARACTERS_DIR := "res://assets/characters"

var character_config := ""   ## chemin du JSON du personnage choisi
var character_index := 0     ## position dans le menu (pour y revenir au même endroit)


## Tous les personnages : un dossier par perso dans assets/characters, avec un <nom>.json.
func list_characters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var order := ["santa", "grinch", "glitch", "frostina", "angel"]  # ordre d'affichage
	var dirs := Array(DirAccess.get_directories_at(CHARACTERS_DIR))
	dirs.sort_custom(func(a, b):
		var ia := order.find(a); var ib := order.find(b)
		if ia == -1: ia = 999
		if ib == -1: ib = 999
		return ia < ib if ia != ib else a < b)
	for d in dirs:
		for f in DirAccess.get_files_at(CHARACTERS_DIR.path_join(d)):
			if f.get_extension() == "json":
				var path := CHARACTERS_DIR.path_join(d).path_join(f)
				var cfg = JSON.parse_string(FileAccess.get_file_as_string(path))
				if cfg is Dictionary and cfg.has("animations"):
					out.append({"path": path, "cfg": cfg})
	return out
