class_name Pedal
extends Control
## Drawn accelerator or brake pedal, or the drift tune's handbrake button. Touches are routed by the game script
## (multi-touch safe), this control only draws and reports its hit area.

@export_enum("gas", "brake", "handbrake") var kind := "gas"
var font: Font   # the label's typeface (the HUD's own: see Fonts); the engine's default if none is given
var pressed := false:
	set(v):
		if v != pressed:
			pressed = v
			queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func hit_rect() -> Rect2:
	return get_global_rect().grow(18)


func _rounded(rect: Rect2, radius: int, fill: Color, border := Color.TRANSPARENT, bw := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	draw_style_box(sb, rect)


func _draw() -> void:
	var s := size
	var push := 8.0 if pressed else 0.0
	var glow := Color(0.47, 0.9, 0.55, 0.45) if kind == "gas" else Color(1.0, 0.3, 0.2, 0.5)
	var frame := Color("#555c64")
	var rubber := Color("#1b1e22")
	var groove := Color("#383e45")
	if kind == "handbrake":
		_draw_handbrake(s, push)
	elif kind == "gas":
		# tall accelerator pad with a floor hinge
		var pad := Rect2(s.x * 0.06, push, s.x * 0.88, s.y * 0.86 - push * 0.5)
		_rounded(Rect2(s.x * 0.41, s.y * 0.82, s.x * 0.18, s.y * 0.16), 6, Color("#24272b"))
		draw_circle(Vector2(s.x * 0.5, s.y * 0.95), s.x * 0.07, frame)
		if pressed:
			_rounded(pad.grow(10), 30, glow)
		_rounded(pad, 24, frame, Color("#9aa1a8"), 3)
		var inner := pad.grow(-s.x * 0.1)
		_rounded(inner, 16, rubber)
		var y := inner.position.y + 14.0
		while y < inner.end.y - 14.0:
			_rounded(Rect2(inner.position.x + 10, y, inner.size.x - 20, 6), 3, groove)
			y += 15.0
	else:
		# wide brake pad hanging from an arm
		_rounded(Rect2(s.x * 0.43, 0, s.x * 0.14, s.y * 0.26), 6, Color("#24272b"))
		var pad := Rect2(s.x * 0.03, s.y * 0.16 + push, s.x * 0.94, s.y * 0.8 - push * 0.5)
		if pressed:
			_rounded(pad.grow(10), 34, glow)
		_rounded(pad, 28, frame, Color("#9aa1a8"), 3)
		var inner := pad.grow(-s.y * 0.09)
		_rounded(inner, 18, rubber)
		var y := inner.position.y + 12.0
		while y < inner.end.y - 12.0:
			_rounded(Rect2(inner.position.x + 12, y, inner.size.x - 24, 6), 3, groove)
			y += 14.0
	var f: Font = font if font != null else ThemeDB.fallback_font
	var label: String = {"gas": "GAS", "brake": "BRAKE", "handbrake": "HANDBRAKE"}[kind]
	var fs := 18
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if kind == "handbrake":
		# (it stands up over the road, not at the foot of the screen: a dark plate under its name, and an outline, so it
		# reads over a bright road, the sky or the smoke)
		_rounded(Rect2((s.x - tw) / 2.0 - 9.0, s.y + 4.0, tw + 18.0, 25.0), 9, Color(0.06, 0.07, 0.08, 0.78))
		draw_string_outline(f, Vector2((s.x - tw) / 2.0, s.y + 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85))
		draw_string(f, Vector2((s.x - tw) / 2.0, s.y + 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#f5b52e") if pressed else Color("#e4ece6"))
		return
	draw_string(f, Vector2((s.x - tw) / 2.0, s.y + 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#b5c4ba"))


## The handbrake: a round-cornered key with a drift car's lever on it (a stick standing up from its pivot, its grip and
## the release button at the top), pulled back while held; it glows amber.
func _draw_handbrake(s: Vector2, push: float) -> void:
	var pad := Rect2(s.x * 0.05, s.y * 0.05 + push * 0.5, s.x * 0.9, s.y * 0.86 - push * 0.5)
	if pressed:
		_rounded(pad.grow(10), 30, Color(0.96, 0.71, 0.18, 0.5))
	_rounded(pad, 24, Color("#555c64"), Color("#9aa1a8"), 3)
	var inner := pad.grow(-s.x * 0.08)
	_rounded(inner, 16, Color("#1b1e22"))
	# the lever: from a pivot low on the key, leaning forward, pulled back (upright) while held
	var c := inner.get_center()
	var piv := Vector2(c.x - inner.size.x * 0.12, inner.end.y - inner.size.y * 0.2)
	var ang := deg_to_rad(-8.0 if pressed else 28.0)   # (from upright, + leaning to the right)
	var reach := inner.size.y * 0.62
	var tip := piv + Vector2(sin(ang), -cos(ang)) * reach
	var ink := Color("#f5b52e") if pressed else Color("#b5c4ba")
	draw_line(Vector2(inner.position.x + inner.size.x * 0.18, piv.y + 6.0), Vector2(inner.end.x - inner.size.x * 0.18, piv.y + 6.0), Color("#383e45"), 6.0, true)
	draw_circle(piv, inner.size.x * 0.08, Color("#383e45"))
	draw_line(piv, tip, ink, inner.size.x * 0.1, true)
	draw_line(piv.lerp(tip, 0.55), tip, ink, inner.size.x * 0.17, true)   # (its grip)
	draw_circle(tip, inner.size.x * 0.085, ink)
	draw_circle(tip, inner.size.x * 0.04, Color("#1b1e22"))             # (the release button)
