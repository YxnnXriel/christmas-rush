class_name PadIcon
extends RefCounted
## Dessine les boutons d'une manette PS4 (formes et couleurs officielles des symboles) sur un CanvasItem.
## Usage : PadIcon.draw(canvas, centre, JOY_BUTTON_A, 14.0)

const CROSS_BLUE := Color("7fb2ff")
const CIRCLE_RED := Color("ff6b6b")
const SQUARE_PINK := Color("f48fd8")
const TRIANGLE_GREEN := Color("4fe0b0")
const BODY := Color("1c1f2b")
const RIM := Color("5b6178")


## Largeur occupée par l'icône (pour en aligner plusieurs).
static func width(b: int, r: float) -> float:
	match b:
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_TOUCHPAD:
			return r * 3.4
	return r * 2.0


static func draw(ci: CanvasItem, c: Vector2, b: int, r: float, font: Font = null) -> void:
	match b:
		JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y:
			_face(ci, c, b, r)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			_pill(ci, c, r, "L1" if b == JOY_BUTTON_LEFT_SHOULDER else "R1", font, 0.55)
		JOY_BUTTON_START:
			_pill(ci, c, r, "OPT", font, 0.45)
		JOY_BUTTON_BACK:
			_pill(ci, c, r, "SHARE", font, 0.32)
		JOY_BUTTON_TOUCHPAD:
			_pill(ci, c, r, "PAD", font, 0.45)
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			_dpad(ci, c, b, r)
		_:
			_round(ci, c, r)
			if font:
				_text(ci, c, str(b), font, r * 0.9)


## Bouton rond noir avec le symbole coloré (croix, rond, carré, triangle).
static func _face(ci: CanvasItem, c: Vector2, b: int, r: float) -> void:
	_round(ci, c, r)
	var s := r * 0.48
	var w := maxf(2.0, r * 0.2)
	match b:
		JOY_BUTTON_A:
			ci.draw_line(c + Vector2(-s, -s), c + Vector2(s, s), CROSS_BLUE, w)
			ci.draw_line(c + Vector2(-s, s), c + Vector2(s, -s), CROSS_BLUE, w)
		JOY_BUTTON_B:
			ci.draw_arc(c, s, 0, TAU, 24, CIRCLE_RED, w)
		JOY_BUTTON_X:
			ci.draw_rect(Rect2(c - Vector2(s, s) * 0.9, Vector2(s, s) * 1.8), SQUARE_PINK, false, w)
		JOY_BUTTON_Y:
			var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, s * 0.75), c + Vector2(-s, s * 0.75), c + Vector2(0, -s)])
			ci.draw_polyline(pts, TRIANGLE_GREEN, w)


static func _round(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c + Vector2(0, 2), r, Color(0, 0, 0, 0.45))   # ombre
	ci.draw_circle(c, r, RIM)
	ci.draw_circle(c, r - 2.0, BODY)


## Gâchette / bouton plat : pastille arrondie avec son nom.
static func _pill(ci: CanvasItem, c: Vector2, r: float, label: String, font: Font, text_k: float) -> void:
	var w := r * 3.4
	var rect := Rect2(c - Vector2(w / 2.0, r * 0.8), Vector2(w, r * 1.6))
	var sb := StyleBoxFlat.new()
	sb.bg_color = BODY
	sb.border_color = RIM
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(r * 0.8))
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 2)
	sb.shadow_size = 1
	ci.draw_style_box(sb, rect)
	if font:
		_text(ci, c, label, font, r * 2.0 * text_k)


## Croix directionnelle avec la flèche concernée allumée.
static func _dpad(ci: CanvasItem, c: Vector2, b: int, r: float) -> void:
	var t := r * 0.55
	ci.draw_rect(Rect2(c - Vector2(t, r), Vector2(t * 2, r * 2)), BODY)
	ci.draw_rect(Rect2(c - Vector2(r, t), Vector2(r * 2, t * 2)), BODY)
	var dir: Vector2 = {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN,
		JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}[b]
	var tip := c + dir * r * 0.85
	var side := dir.orthogonal() * t * 0.8
	ci.draw_colored_polygon(PackedVector2Array([tip, c + dir * r * 0.25 + side, c + dir * r * 0.25 - side]), Color.WHITE)


static func _text(ci: CanvasItem, c: Vector2, s: String, font: Font, size: float) -> void:
	var fs := maxi(8, int(size))
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(font, c + Vector2(-w / 2.0, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
