class_name Hud
extends CanvasLayer
## All 2D UI, built in code: the driving HUD, the pedals and every menu screen.
## Menus are green highway guide signs, kept clean and simple: a green panel with
## a white edge and a soft shadow, captions in spaced capitals, one lit amber key
## for the main thing to do and white or outlined keys for the rest. Button
## presses are reported through the `act` signal; the game script owns all logic.

signal act(action: String, arg: String)

const SIGN := Color("#0d6a42")        # a panel: guide-sign green
const SIGN_DEEP := Color("#08482c")   # a well inside a panel, and the ink on white keys
const LINE := Color("#f3f5ef")
const AMBER := Color("#f5b52e")
const AMBER_INK := Color("#1d1503")
const TAIL := Color("#ff3b2a")
const MUTED := Color("#b9cabf")
const HAIR := Color(1, 1, 1, 0.16)    # the hairline round a well or a quiet key
const RED_SIGN := Color("#5a1717")
const RARE_BG := Color("#3a2a06")   # a rare upgrade's card (with an amber edge)
const LANE_GREEN := Color("#5bd68b")
const SCRIM := Color(0.02, 0.03, 0.03, 0.62)

var display_font: Font   # (the game's typefaces: see Fonts)
var mono_font: Font
var body_font: Font
var root: Control
var play_layer: Control
var screens := {}

var gas: Pedal
var brake: Pedal
var handbrake: Pedal     # the drift tune's handbrake button (shown only with the tune fitted: drift_on)
var drift_on := false    # the drift tune is fitted in the run going on (the handbrake button and the drift counter show)
var wheel: SteerWheel
var arrows: ArrowPad
var pause_btn: Button
var cam_btn: Button
var _top_margin: MarginContainer
var _score: Label
var _mult: Label
var _mult_bg: PanelContainer
var _combo: ProgressBar
var _lives_ctrl: Control
var _lives := 3
var _max_lives := 3
var _goal: PanelContainer
var _g := {}
var _kmh: Label
var _safe_top := 0.0
var _sp_tag: Label
var _drift_lbl: Label   # the drift tune's tag under the multiplier while no drift is going on ("DRIFT TUNE · x100")
var _dr := {}           # the drift tune's counter: the chain going on, its multiplier and the angle; its grade when banked
var _dr_mode := ""      # what the counter shows: "" nothing, "live" a chain going on, "banked" or "lost" (for a moment)
var _dr_tw: Tween
var _dr_key := []       # what its texts were last made from
var _gear: Label        # the drift tune's gear, beside the speed (the drivetrain's own)
var _tip: PanelContainer   # the drift tune's how-to, the first time it is fitted
var _tip_tw: Tween
var _hb_tw: Tween          # (the handbrake button pulsing meanwhile)
var _unit: Label
var _rpm: ProgressBar
var _pops: VBoxContainer
var _bands: Array[PanelContainer] = []  # the notifications sliding in from the right edge (police, boss, stage...)
var _hint: Label
var _hint_tween: Tween
var _crash_hint: Label          # the crash camera can be moved: said for a moment as a crash begins
var _crash_tween: Tween
var _fill_white: StyleBoxFlat
var _fill_amber: StyleBoxFlat
var _fill_red: StyleBoxFlat

# menu widgets that get refreshed
var _menu := {}
var _garage := {}
var _pick := {}
var _pause := {}
var _set := {}
var _bottom := 0.0
var _play_on := false
var _editing := false
var _drag := {}
var _over := {}
var garage_tab := "cars"
var _solid: Array[Control] = []  # panels on sheet screens (drags elsewhere turn the garage camera)
var fps_label: Label
var hitch_label: Label  # (the developer tool "Hitch log": the last frame that took too long, and what was in it)
var _fuel_bar: ProgressBar
var _fuel_val: Label
var _trk: PanelContainer      # the fuel stop tracker: top right under the buttons, above the notification bands
var _trk_style: StyleBoxFlat
var _trk_head: Label
var _trk_dist: Label
var _trk_bar: ProgressBar
var _trk_key := ""            # what its words were last made from
var _trk_lane := false        # whether it is showing the exit lane (not the way there)
var _warn: PanelContainer     # the fuel stop warning (and the radar jammer's speed check warning), along the top of the screen
var _warn_style: StyleBoxFlat
var _warn_title: Label
var _warn_sub: Label
var _warn_tween: Tween
var _chk: PanelContainer      # the speed check tracker (the radar jammer): top right, under the fuel stop tracker when that shows
var _chk_style: StyleBoxFlat
var _chk_head: Label
var _chk_dist: Label
var _chk_note: Label
var _chk_bar: ProgressBar
var _chk_key := ""            # what its words were last made from
var _chk_hot := false         # whether it is showing "too fast" (red) rather than "speed ok" (green)
var _fill_green: StyleBoxFlat
var _rf := {}
var mirror: RearMirror
var steer_bar: SteerBar
var stick: FloatStick
var _feed: VBoxContainer


func _ready() -> void:
	layer = 1
	display_font = Fonts.display()
	mono_font = Fonts.mono()
	body_font = Fonts.body()

	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = body_font
	th.default_font_size = 26
	root.theme = th
	add_child(root)

	_fill_white = _flat(LINE, 6)
	_fill_amber = _flat(AMBER, 6)
	_fill_red = _flat(TAIL, 6)
	_fill_green = _flat(LANE_GREEN, 6)

	_build_play()
	_build_menu()
	_build_garage()
	_build_map()
	_build_pick()
	_build_pause()
	_build_over()
	_build_settings()
	_build_camadj()
	_build_pedal_editor()
	_build_replay()
	_build_refuel()
	fps_label = _label("", 20, AMBER, mono_font)
	fps_label.position = Vector2(22, 0)
	fps_label.anchor_top = 0.15
	fps_label.anchor_bottom = 0.15
	fps_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fps_label)
	hitch_label = _label("", 20, Color("#ffb199"), mono_font)
	hitch_label.position = Vector2(22, 0)
	hitch_label.anchor_top = 0.19
	hitch_label.anchor_bottom = 0.19
	hitch_label.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.0, 0.95))
	hitch_label.add_theme_constant_override("outline_size", 6)
	hitch_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hitch_label.visible = false
	root.add_child(hitch_label)
	_curtain = ColorRect.new()
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color(0.02, 0.025, 0.03, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.visible = false
	root.add_child(_curtain)   # (last: over everything)
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()


var _curtain: ColorRect
var _curtain_busy := false


func curtain_busy() -> bool:
	return _curtain_busy


## Going from one place to another (the garage to the highway, the end of a run back to the garage): the screen dips to
## black, `then` is done under it (where the new place builds, which takes a moment), and it opens on the new place. A
## tap meanwhile goes nowhere, so a second press cannot start a second run.
func curtain(then: Callable) -> void:
	if _curtain_busy:
		return
	_curtain_busy = true
	_curtain.visible = true
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := _curtain.create_tween()
	tw.tween_property(_curtain, "color:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(then)
	tw.tween_interval(0.06)   # (a frame or two for the new place to draw before it shows)
	tw.tween_property(_curtain, "color:a", 0.0, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_curtain.visible = false
		_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_curtain_busy = false)


# ---------------------------------------------------------------- helpers

func _flat(c: Color, radius := 10, border := Color.TRANSPARENT, bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	return sb


## A panel: a guide sign, green with a white edge, on a soft shadow.
func _sign_style(bg: Color) -> StyleBoxFlat:
	var sb := _flat(bg, 24, LINE, 3)
	sb.corner_detail = 12
	sb.expand_margin_left = 10
	sb.expand_margin_right = 10
	sb.expand_margin_top = 10
	sb.expand_margin_bottom = 10
	sb.set_content_margin_all(30)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 40
	sb.shadow_offset = Vector2(0, 18)
	return sb


func _label(text: String, size: int, color := LINE, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _wrap(text: String, size: int, color := LINE) -> Label:
	var l := _label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l


func _eyebrow(text: String) -> Label:
	var l := _label(text.to_upper(), 17, MUTED, _spaced())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


var _spaced_font: FontVariation


## The caption face: the mono font with its letters spaced out a little (spaced capitals read as engraved, not shouted).
func _spaced() -> Font:
	if _spaced_font == null and mono_font:
		_spaced_font = FontVariation.new()
		_spaced_font.base_font = mono_font
		_spaced_font.spacing_glyph = 2
	return _spaced_font if _spaced_font else mono_font


func _button(text: String, kind: String, action: String, arg := "") -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", display_font)
	b.add_theme_font_size_override("font_size", 34)
	var bg := LINE
	var fg := SIGN_DEEP
	var glow := Color(0, 0, 0, 0.3)
	if kind == "amber":   # the main thing to do: a lit key
		bg = AMBER
		fg = AMBER_INK
		glow = Color(AMBER, 0.32)
	elif kind == "red":   # (the repair button: what needs doing first)
		bg = REPAIR_RED
		fg = LINE
		glow = Color(REPAIR_RED, 0.35)
	var normal := _flat(bg, 14)
	normal.corner_detail = 10
	if kind == "ghost":   # a quiet glass key with a hairline edge
		normal = _flat(Color(1, 1, 1, 0.04), 14, Color(LINE, 0.7), 2)
		fg = LINE
		glow = Color(0, 0, 0, 0.0)
	normal.shadow_color = glow
	normal.shadow_size = 12 if glow.a > 0.0 else 0
	normal.shadow_offset = Vector2(0, 5)
	normal.set_content_margin_all(16)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.1) if kind != "ghost" else Color(1, 1, 1, 0.1)
	var press := normal.duplicate() as StyleBoxFlat
	press.bg_color = bg.darkened(0.14) if kind != "ghost" else Color(1, 1, 1, 0.16)
	press.shadow_size = 4
	press.shadow_offset = Vector2(0, 2)
	var dis := normal.duplicate() as StyleBoxFlat
	dis.bg_color = Color(bg, 0.3) if kind != "ghost" else Color.TRANSPARENT
	dis.shadow_size = 0
	var focus := _flat(Color.TRANSPARENT, 16, AMBER, 3)
	focus.expand_margin_left = 4
	focus.expand_margin_right = 4
	focus.expand_margin_top = 4
	focus.expand_margin_bottom = 4
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", press)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_stylebox_override("focus", focus)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.5))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if action != "":
		b.pressed.connect(func() -> void: act.emit(action, arg))
	_juice(b)
	return b


## A button gives a little under the finger and springs back, and ticks.
func _juice(b: Button) -> void:
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size / 2.0
		b.create_tween().tween_property(b, "scale", Vector2(0.955, 0.955), 0.05)
		act.emit("_tick", ""))
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


func _stat(value: String, caption: String, value_color := LINE, tile := SIGN_DEEP) -> Array:
	var p := PanelContainer.new()
	var sb := _flat(Color(tile, 0.9), 14, HAIR, 2)   # (a tile is a deeper shade of the sign it is on)
	sb.set_content_margin_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	p.add_child(vb)
	var v := _label(value, 30, value_color, mono_font)
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(v)
	vb.add_child(_label(caption.to_upper(), 14, MUTED, _spaced()))
	return [p, v]


func _row(sep := 14) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


func _bar(fill: StyleBoxFlat, height := 10) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.min_value = 0.0
	pb.max_value = 1.0
	pb.step = 0.0
	pb.custom_minimum_size.y = height
	pb.add_theme_stylebox_override("background", _flat(Color(0, 0, 0, 0.3), 6))
	pb.add_theme_stylebox_override("fill", fill)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pb


## A full-screen scrim with a centred highway-sign panel. Returns its VBox.
func _screen(name: String, bg := SIGN, width := 660.0) -> VBoxContainer:
	var scr := Control.new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	scr.mouse_filter = Control.MOUSE_FILTER_STOP
	var scrim := ColorRect.new()
	scrim.color = SCRIM
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scr.add_child(scrim)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 100000  # touch scrolling is handled in _input instead
	scr.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 34)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	margin.set_meta("max_w", width)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_BEGIN if name == "settings" else BoxContainer.ALIGNMENT_CENTER  # (settings: the title does not jump between tabs of different lengths)
	margin.add_child(column)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _sign_style(bg))
	column.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 20)
	panel.add_child(vb)
	scr.visible = false
	root.add_child(scr)
	screens[name] = scr
	return vb


func show_screen(name: String) -> void:
	refit(name)
	for k in screens:
		var scr: Control = screens[k]
		if k == name and not scr.visible:
			_screen_in(scr)
		scr.visible = k == name
	get_viewport().disable_3d = name == "map"  # the map covers the whole screen: nothing to draw behind it


## A menu screen that opens fades in, and its panel settles from a touch smaller.
func _screen_in(scr: Control) -> void:
	scr.modulate.a = 0.0
	var tw := scr.create_tween().set_parallel(true)
	tw.tween_property(scr, "modulate:a", 1.0, 0.2)
	var pk := "panel" if scr.has_meta("panel") else ("pop" if scr.has_meta("pop") else "")
	if pk != "":
		var panel: Control = scr.get_meta(pk)
		var k_fit: float = panel.get_meta("fit_k", 1.0)   # (a sheet drawn smaller to fit the screen settles at that size: _fit_sheet)
		if not panel.has_meta("fit_k"):
			panel.pivot_offset = Vector2(panel.size.x / 2.0, panel.size.y)
		panel.scale = Vector2(0.975, 0.975) * k_fit
		tw.tween_property(panel, "scale", Vector2.ONE * k_fit, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _apply_safe_area() -> void:
	var vp := get_viewport().get_visible_rect().size
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var top := 0.0
	var bottom := 0.0
	if win.x > 0 and win.y > 0 and safe.size.y > 0 and OS.has_feature("mobile"):
		var k := vp.y / win.y
		top = maxf(0.0, safe.position.y) * k
		bottom = maxf(0.0, win.y - safe.end.y) * k
	_top_margin.add_theme_constant_override("margin_top", int(18 + top))
	_bottom = bottom
	_safe_top = top
	layout_pedals()
	_kmh.get_parent().offset_bottom = -(26 + bottom)
	# menu panels fill the width on phones and stay readable on wide screens
	if _rp.has("ra"):
		(_rp.ra as BoxContainer).vertical = vp.y > vp.x
	if _menu.has("chips"):
		(_menu.chips as BoxContainer).vertical = vp.y > vp.x
	for k in screens:
		if screens[k].has_meta("modal"):
			_layout_modal(screens[k], vp, top, bottom)
			continue
		if k == "camadj":
			_layout_camadj(vp, top, bottom)
			continue
		if k == "pedals":
			_layout_pedal_bar(vp, top)
			continue
		if k == "pick":  # the three upgrades stand side by side on a wide screen, where one above the other ran off the bottom
			(_pick.list as BoxContainer).vertical = vp.y > vp.x
		if screens[k].has_meta("sheet"):
			_layout_sheet(screens[k], vp, top, bottom)
			continue
		_fit_screen(k)


## A centred card (_screen) laid out for the screen: centred, as wide as it may be, and, when the screen is too short for
## it (a phone on its side: the run's end, the fuel stop and the pause card ran off the bottom, their last buttons out of
## reach), drawn smaller as a whole until it fits, rather than cut off.
func _fit_screen(k: String, again := true) -> void:
	var scr: Control = screens[k]
	if k == "over":
		var vp0 := get_viewport().get_visible_rect().size
		_layout_over(vp0.x > vp0.y)
	if scr.has_meta("modal") or scr.has_meta("sheet") or k in ["camadj", "pedals"]:
		return
	var vp := get_viewport().get_visible_rect().size
	var scroll: ScrollContainer = scr.get_child(1)
	var margin: MarginContainer = scroll.get_child(0)
	var panel: Control = margin.get_child(0).get_child(0)
	var land := vp.x > vp.y
	var vpad := (18.0 if land else 60.0)
	var top := vpad + _safe_top
	var bot := vpad + _bottom
	var w := minf(float(margin.get_meta("max_w")), vp.x - 68.0)
	var need := panel.get_combined_minimum_size().y
	var k_fit := 1.0
	if need > 0.0 and need + top + bot > vp.y:
		k_fit = clampf((vp.y - top - bot) / need, 0.6, 1.0)
	# the scroll area becomes a canvas 1/k as big, drawn at k: the card keeps its layout and fits (the margins are set
	# first: the scroll area cannot be made narrower than what the old ones ask for)
	var canvas := vp / k_fit
	var side := maxf(34.0, (canvas.x - w) / 2.0)
	margin.add_theme_constant_override("margin_left", int(side))
	margin.add_theme_constant_override("margin_right", int(side))
	margin.add_theme_constant_override("margin_top", int(top / k_fit))
	margin.add_theme_constant_override("margin_bottom", int(bot / k_fit))
	scroll.set_anchors_preset(Control.PRESET_TOP_LEFT)
	scroll.position = Vector2.ZERO
	scroll.size = canvas
	scroll.scale = Vector2(k_fit, k_fit)
	if again:
		# (a card with wrapping text knows its true height only once laid out at its width: fit it once more then)
		get_tree().process_frame.connect(func() -> void: _fit_screen(k, false), CONNECT_ONE_SHOT)


## Fit a card again once its contents have changed (a longer note, another price), a frame later when they are laid out.
func refit(k: String) -> void:
	if screens.has(k):
		_fit_screen.call_deferred(k)


func _layout_sheet(scr: Control, vp: Vector2, top: float, bottom: float) -> void:
	var portrait := vp.y > vp.x
	if scr.has_meta("panel"):
		var panel: PanelContainer = scr.get_meta("panel")
		var w := minf(vp.x - 24.0, float(panel.get_meta("max_w")))
		if not portrait:
			w = minf(w, vp.x * 0.5)
		panel.custom_minimum_size.x = w
		panel.offset_left = -w / 2.0
		panel.offset_right = w / 2.0
		panel.offset_bottom = -(12.0 + bottom)
		if not portrait:
			# landscape: the panel sits on the right, the car stays in view on the left
			panel.anchor_left = 1.0
			panel.anchor_right = 1.0
			panel.offset_left = -w - 16.0
			panel.offset_right = -16.0
		else:
			panel.anchor_left = 0.5
			panel.anchor_right = 0.5
	if scr == screens.get("garage"):
		(_garage.scroll as ScrollContainer).custom_minimum_size.y = clampf(vp.y * (0.27 if portrait else 0.42), 220.0, 620.0)
	if scr.has_meta("panel"):
		_fit_sheet.call_deferred(scr)
	if _map.has("map") and scr == screens.get("map"):
		# the map fills what the header and the panel leave free
		var wm: Control = _map.map
		var pnl: Control = scr.get_meta("panel")
		var ph := pnl.size.y if pnl.size.y > 10.0 else 430.0
		wm.offset_top = 134.0 + top
		if portrait:
			wm.offset_bottom = -(ph + 20.0 + bottom)
			wm.offset_right = 0.0
		else:
			wm.offset_bottom = -bottom
			wm.offset_right = -(pnl.custom_minimum_size.x + 30.0)
	if _map.has("head") and scr == screens.get("map"):
		var mh: MarginContainer = _map.head
		mh.add_theme_constant_override("margin_top", int(20 + top))
		mh.add_theme_constant_override("margin_left", 22)
		mh.add_theme_constant_override("margin_right", 22)
	if _menu.has("head") and scr == screens.get("menu"):
		var head: MarginContainer = _menu.head
		head.add_theme_constant_override("margin_top", int(20 + top))
		head.add_theme_constant_override("margin_left", 22)
		head.add_theme_constant_override("margin_right", 22)


## A sheet's panel stands on the bottom of the screen and grows upwards with what it holds; where that is more than the
## screen's height (a phone on its side, a car whose description runs to two lines: the buy button and DONE went off the
## bottom), it is drawn smaller, about its bottom corner, until it fits.
func _fit_sheet(scr: Control) -> void:
	if not is_instance_valid(scr) or not scr.has_meta("panel"):
		return
	var panel: Control = scr.get_meta("panel")
	var vp := get_viewport().get_visible_rect().size
	var need := panel.get_combined_minimum_size().y
	var avail := vp.y - 24.0 - _safe_top - _bottom
	var k := 1.0
	if need > avail and need > 0.0:
		k = clampf(avail / need, 0.66, 1.0)
	panel.pivot_offset = Vector2(panel.size.x if vp.x > vp.y else panel.size.x / 2.0, panel.size.y)
	panel.scale = Vector2(k, k)
	panel.set_meta("fit_k", k)


## The part of the screen (0..1 each way) the open menu leaves free for the 3D garage: above the panel in
## portrait, to the left of it in landscape.
func garage_free_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var scr: Control = null
	for k in ["garage", "menu", "map"]:
		if screens.has(k) and (screens[k] as Control).visible:
			scr = screens[k]
	if scr == null or not scr.has_meta("panel") or vp.x < 1.0 or vp.y < 1.0:
		return Rect2(0.0, 0.1, 1.0, 0.5)
	var r: Rect2 = (scr.get_meta("panel") as Control).get_global_rect()
	if vp.y > vp.x:
		var top := 0.13 if scr == screens.get("menu") else 0.07
		return Rect2(0.0, top, 1.0, clampf(r.position.y / vp.y - top - 0.01, 0.2, 0.9))
	return Rect2(0.0, 0.1, clampf(r.position.x / vp.x - 0.01, 0.3, 1.0), 0.86)


## True when a touch at pos lands on one of the sheet panels (not the 3D view).
func ui_blocks(pos: Vector2) -> bool:
	for c in _solid:
		if c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	for k in screens:
		if screens[k].visible and not screens[k].has_meta("sheet"):
			return true  # a full-screen menu is open
	return false


# ---------------------------------------------------------------- play HUD

func _build_play() -> void:
	play_layer = Control.new()
	play_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	play_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(play_layer)

	_top_margin = MarginContainer.new()
	_top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_margin.add_theme_constant_override("margin_left", 22)
	_top_margin.add_theme_constant_override("margin_right", 22)
	_top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_layer.add_child(_top_margin)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_margin.add_child(top)

	# One slim band along the top of the screen, so the road ahead stays clear:
	# lives and score on the left, the stage tracker in the middle, buttons right.
	top.add_theme_constant_override("separation", 12)
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_BEGIN
	mid.add_theme_constant_override("separation", 0)
	mid.custom_minimum_size.x = 170
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(mid)
	_lives_ctrl = Control.new()
	_lives_ctrl.custom_minimum_size = Vector2(170, 24)
	_lives_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lives_ctrl.draw.connect(_draw_lives)
	mid.add_child(_lives_ctrl)
	_score = _label("0", 54, LINE, display_font)
	_score.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_score.add_theme_constant_override("shadow_offset_y", 3)
	mid.add_child(_score)
	var combo_row := _row(8)
	mid.add_child(combo_row)
	_mult_bg = PanelContainer.new()
	var msb := _flat(AMBER, 6)
	msb.content_margin_left = 10
	msb.content_margin_right = 10
	_mult_bg.add_theme_stylebox_override("panel", msb)
	_mult = _label("x1.0", 20, AMBER_INK, mono_font)
	_mult_bg.add_child(_mult)
	combo_row.add_child(_mult_bg)
	_combo = _bar(_fill_amber, 7)
	_combo.custom_minimum_size.x = 90
	combo_row.add_child(_combo)
	# the drift tune: what the slide is worth so far (shown only with the tune fitted)
	_drift_lbl = _label("", 18, AMBER, mono_font)
	_drift_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_drift_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_drift_lbl.visible = false
	mid.add_child(_drift_lbl)

	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(right)
	pause_btn = Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(60, 60)
	pause_btn.add_theme_font_override("font", display_font)
	pause_btn.add_theme_font_size_override("font_size", 28)
	var pst := _flat(Color(0.04, 0.05, 0.06, 0.45), 36, Color(LINE, 0.7), 3)
	pause_btn.add_theme_stylebox_override("normal", pst)
	pause_btn.add_theme_stylebox_override("hover", pst)
	pause_btn.add_theme_stylebox_override("pressed", pst)
	pause_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	pause_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pause_btn.pressed.connect(func() -> void: act.emit("pause", ""))
	cam_btn = pause_btn.duplicate(0) as Button  # 0: copy looks, not the pause signal
	cam_btn.text = "CAM"
	cam_btn.add_theme_font_size_override("font_size", 22)
	cam_btn.pressed.connect(func() -> void: act.emit("cam_cycle", ""))
	right.add_theme_constant_override("separation", 8)
	right.add_child(cam_btn)
	right.add_child(pause_btn)
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	# goal sign
	_goal = PanelContainer.new()
	_goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gs := _flat(Color(SIGN, 0.88), 12, Color(LINE, 0.55), 2)
	gs.set_content_margin_all(6)
	gs.content_margin_left = 10
	gs.content_margin_right = 10
	_goal.add_theme_stylebox_override("panel", gs)
	_g["style"] = gs
	top.add_child(_goal)
	top.move_child(_goal, 1)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 1)
	_goal.add_child(gv)
	var head := _row(8)
	gv.add_child(head)
	_g["title"] = _label("STAGE 1", 24, LINE, display_font)
	_g["title"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_g["title"])
	_g["sub"] = _label("", 17, MUTED, display_font)
	_g["sub"].clip_text = true
	_g["sub"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_g["sub"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_g["sub"].size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_g["sub"])
	for i in [1, 2]:
		var r := _row(6)
		gv.add_child(r)
		var l := _label("DIST", 15, MUTED, mono_font)
		l.custom_minimum_size.x = 48
		r.add_child(l)
		var b := _bar(_fill_white, 8)
		r.add_child(b)
		var v := _label("0", 17, LINE, mono_font)
		v.custom_minimum_size.x = 128
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(v)
		_g["l%d" % i] = l
		_g["b%d" % i] = b
		_g["v%d" % i] = v

	# scoring messages: a short feed just under the score counter, out of the way of the road
	_feed = VBoxContainer.new()
	_feed.add_theme_constant_override("separation", 3)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_layer.add_child(_feed)
	_pops = VBoxContainer.new()
	_pops.anchor_left = 0.0
	_pops.anchor_right = 1.0
	_pops.anchor_top = 0.36
	_pops.anchor_bottom = 0.36
	_pops.alignment = BoxContainer.ALIGNMENT_BEGIN
	_pops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_layer.add_child(_pops)

	# the fuel stop tracker, top right under the CAM and pause buttons (above where the side bands come in)
	_trk = PanelContainer.new()
	_trk_style = _band_style(AMBER, 0.8, 8)
	_trk_style.corner_radius_top_right = 8
	_trk_style.corner_radius_bottom_right = 8
	_trk_style.content_margin_left = 13.0
	_trk_style.content_margin_right = 12.0
	_trk_style.content_margin_top = 5.0
	_trk_style.content_margin_bottom = 8.0
	_trk.add_theme_stylebox_override("panel", _trk_style)
	_trk.custom_minimum_size.x = 176.0
	_trk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trk.visible = false
	play_layer.add_child(_trk)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trk.add_child(tv)
	_trk_head = _label("FUEL STOP", 15, AMBER, mono_font)
	tv.add_child(_trk_head)
	_trk_dist = _label("", 34, LINE, display_font)
	_trk_dist.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_trk_dist.add_theme_constant_override("shadow_offset_y", 2)
	tv.add_child(_trk_dist)
	_trk_bar = _bar(_fill_amber, 6)
	tv.add_child(_trk_bar)

	# the speed check tracker (the radar jammer's): the fuel stop tracker's panel in red or green, under it when both show
	_chk = PanelContainer.new()
	_chk_style = _band_style(TAIL, 0.8, 8)
	_chk_style.corner_radius_top_right = 8
	_chk_style.corner_radius_bottom_right = 8
	_chk_style.content_margin_left = 13.0
	_chk_style.content_margin_right = 12.0
	_chk_style.content_margin_top = 5.0
	_chk_style.content_margin_bottom = 8.0
	_chk.add_theme_stylebox_override("panel", _chk_style)
	_chk.custom_minimum_size.x = 176.0
	_chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chk.visible = false
	play_layer.add_child(_chk)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 1)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chk.add_child(cv)
	_chk_head = _label("SPEED CHECK", 15, TAIL, mono_font)
	cv.add_child(_chk_head)
	_chk_dist = _label("", 34, LINE, display_font)
	_chk_dist.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_chk_dist.add_theme_constant_override("shadow_offset_y", 2)
	cv.add_child(_chk_dist)
	_chk_note = _label("", 14, TAIL, mono_font)
	cv.add_child(_chk_note)
	_chk_bar = _bar(_fill_red, 6)
	cv.add_child(_chk_bar)

	# the fuel stop warning, along the top of the screen: it holds for five seconds, then fades
	_warn = PanelContainer.new()
	_warn_style = _band_style(AMBER, 0.9, 10)
	var wsb := _warn_style
	wsb.border_width_left = 7
	wsb.corner_radius_top_right = 10
	wsb.corner_radius_bottom_right = 10
	wsb.content_margin_left = 16.0
	wsb.content_margin_right = 18.0
	wsb.content_margin_top = 6.0
	wsb.content_margin_bottom = 8.0
	wsb.shadow_color = Color(0, 0, 0, 0.35)
	wsb.shadow_size = 8
	_warn.add_theme_stylebox_override("panel", wsb)
	_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warn.visible = false
	play_layer.add_child(_warn)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 0)
	wv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warn.add_child(wv)
	_warn_title = _label("", 30, LINE, display_font)
	_warn_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wv.add_child(_warn_title)
	_warn_sub = _label("", 15, AMBER, mono_font)
	_warn_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wv.add_child(_warn_sub)

	_hint = _label("Swipe left or right anywhere to steer", 24, LINE, mono_font)
	_hint.anchor_right = 1.0
	_hint.anchor_top = 0.56
	_hint.anchor_bottom = 0.56
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_hint.modulate.a = 0.0
	play_layer.add_child(_hint)
	# (outside the play layer, which is hidden while a crash plays out full screen)
	_crash_hint = _label("Swipe to look around · pinch to zoom", 22, LINE, mono_font)
	_crash_hint.anchor_right = 1.0
	_crash_hint.anchor_top = 0.84
	_crash_hint.anchor_bottom = 0.84
	_crash_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crash_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_crash_hint.add_theme_constant_override("shadow_offset_y", 2)
	_crash_hint.modulate.a = 0.0
	root.add_child(_crash_hint)

	var speedo := VBoxContainer.new()
	speedo.anchor_left = 0.5
	speedo.anchor_right = 0.5
	speedo.anchor_top = 1.0
	speedo.anchor_bottom = 1.0
	speedo.offset_left = -140
	speedo.offset_right = 140
	speedo.offset_top = -196
	speedo.offset_bottom = -26
	speedo.alignment = BoxContainer.ALIGNMENT_END
	speedo.add_theme_constant_override("separation", 0)
	speedo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_layer.add_child(speedo)
	_sp_tag = _label("", 16, AMBER, mono_font)
	_sp_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speedo.add_child(_sp_tag)
	_kmh = _label("0", 64, LINE, mono_font)
	_kmh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kmh.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_kmh.add_theme_constant_override("shadow_offset_y", 3)
	speedo.add_child(_kmh)
	_unit = _label("KM/H", 18, MUTED, mono_font)
	_unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speedo.add_child(_unit)
	_rpm = _bar(_fill_white, 8)
	_rpm.custom_minimum_size.x = 190
	_rpm.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	speedo.add_child(_rpm)
	speedo.move_child(_rpm, 1)
	# fuel gauge (the distance to the next fuel stop is the tracker at the top right)
	var frow := _row(6)
	frow.alignment = BoxContainer.ALIGNMENT_CENTER
	frow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speedo.add_child(frow)
	frow.add_child(_label("FUEL", 14, MUTED, mono_font))
	_fuel_bar = _bar(_fill_white, 8)
	_fuel_bar.custom_minimum_size.x = 120
	_fuel_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fuel_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frow.add_child(_fuel_bar)
	_fuel_val = _label("40 L", 14, LINE, mono_font)
	_fuel_val.custom_minimum_size.x = 44
	frow.add_child(_fuel_val)

	brake = Pedal.new()
	brake.kind = "brake"
	brake.font = display_font
	play_layer.add_child(brake)
	gas = Pedal.new()
	gas.kind = "gas"
	gas.font = display_font
	play_layer.add_child(gas)
	handbrake = Pedal.new()
	handbrake.kind = "handbrake"
	handbrake.font = display_font
	handbrake.visible = false
	play_layer.add_child(handbrake)
	_build_drift_counter()
	wheel = SteerWheel.new()
	play_layer.add_child(wheel)
	stick = FloatStick.new()
	play_layer.add_child(stick)
	arrows = ArrowPad.new()
	play_layer.add_child(arrows)
	steer_bar = SteerBar.new()
	steer_bar.visible = false
	play_layer.add_child(steer_bar)
	mirror = RearMirror.new()
	play_layer.add_child(mirror)
	play_layer.move_child(mirror, 0)  # under the HUD band and pops
	play_layer.visible = false


func _draw_lives() -> void:
	var c := _lives_ctrl
	c.draw_set_transform(Vector2(0, -6), 0.0, Vector2(0.62, 0.62))
	for i in _max_lives:
		var x := 4.0 + i * 46.0
		var y := 10.0
		var on := i < _lives
		var col := AMBER if on else Color(LINE, 0.4)
		var body := PackedVector2Array([Vector2(x, y + 20), Vector2(x, y + 11), Vector2(x + 7, y + 3), Vector2(x + 30, y + 3),
			Vector2(x + 37, y + 11), Vector2(x + 40, y + 11), Vector2(x + 40, y + 20)])
		if on:
			c.draw_colored_polygon(body, col)
			c.draw_rect(Rect2(x + 9, y + 5, 9, 6), Color("#1b1e23", 0.55))
			c.draw_rect(Rect2(x + 21, y + 5, 9, 6), Color("#1b1e23", 0.55))
		else:
			body.append(body[0])
			c.draw_polyline(body, col, 2.0)
		c.draw_circle(Vector2(x + 9, y + 21), 4.5, col if on else Color(LINE, 0.25))
		c.draw_circle(Vector2(x + 31, y + 21), 4.5, col if on else Color(LINE, 0.25))
	if c.has_meta("inf"):  # developer tools: infinite lives
		c.draw_string(display_font, Vector2(8.0 + _max_lives * 46.0, 34), "INF", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, AMBER)


func set_play_visible(on: bool) -> void:
	_play_on = on
	if not _editing and not _cam_adjusting:
		play_layer.visible = on
	if not on:  # (a warning that is still up does not carry over into the next run)
		if _warn_tween:
			_warn_tween.kill()
		_warn.visible = false
		_trk.visible = false
		_chk.visible = false


## Which on-screen control a touch at `pos` lands on: "gas", "brake", "ui" or "".
func role_at(pos: Vector2) -> String:
	if not play_layer.visible or on_tut_card(pos):
		return "ui"
	if _tip != null and _tip.visible and (_tip.get_meta("ok") as Control).get_global_rect().grow(6.0).has_point(pos):
		return "ui"
	if gas.hit_rect().has_point(pos):
		return "gas"
	if brake.hit_rect().has_point(pos):
		return "brake"
	if handbrake.visible and handbrake.hit_rect().has_point(pos):
		return "handbrake"
	if wheel.visible and wheel.hit(pos):
		return "wheel"
	if arrows.visible:
		var side := arrows.side_at(pos)
		if side != "":
			return side
	if pause_btn.get_global_rect().grow(12).has_point(pos) or cam_btn.get_global_rect().grow(12).has_point(pos):
		return "ui"
	match Save.setting("steer_mode"):
		"swipe":
			return ""
		"stick":
			return "stick"  # the stick appears wherever the finger lands
	return "none"  # only the steering control steers in wheel and button modes


## The dashboard gauges show speed and gear in the cockpit, so the HUD speedo hides there.
func set_speedo_visible(on: bool) -> void:
	var spd: Control = _kmh.get_parent()
	if spd.visible != on:
		spd.visible = on
		_gear.visible = on and drift_on and not _editing   # (the drift tune's gear goes with it: the cockpit has its own)


## What the car is doing, drawn on whichever steering control is showing: where
## its nose points and how hard its tyres are working.
func set_feel(cmd: float, heading: float, load: float) -> void:
	stick.set_feel(heading, load)
	wheel.set_feel(heading, load)
	steer_bar.set_feel(cmd, heading, load)


func set_pedals(g: bool, b: bool, h := false) -> void:
	gas.pressed = g
	brake.pressed = b
	handbrake.pressed = h


var _sign_bg := Color(0, 0, 0, 0)  # what the stage sign's panel was last coloured
var _fill_of := {}                 # bar -> the fill style it was last given
var _unit_key := []                # what the line under the speed was last built from


var _color_of := {}                # label -> the font colour it was last given


## A label's colour, set only when it is a different one (a theme override makes the label work out its size
## and shape its text again every time, the same colour or not).
func _set_font_color(label: Control, color: Color) -> void:
	if _color_of.get(label) != color:
		_color_of[label] = color
		label.add_theme_color_override("font_color", color)


## A bar's fill, set only when it is a different one (setting a theme override tells the bar's
## whole branch of the tree that its theme changed, even when it is the same style).
func _set_fill(bar: ProgressBar, fill: StyleBoxFlat) -> void:
	if _fill_of.get(bar) != fill:
		_fill_of[bar] = fill
		bar.add_theme_stylebox_override("fill", fill)


## The multiplier has gone up a whole number: its badge jumps.
func mult_up() -> void:
	if _mult_bg == null:
		return
	_mult_bg.pivot_offset = _mult_bg.size / 2.0
	var tw := create_tween()
	tw.tween_property(_mult_bg, "scale", Vector2(1.45, 1.45), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_mult_bg, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func update_play(d: Dictionary) -> void:
	var feed_y := _mult_bg.global_position.y + _mult_bg.size.y + 6.0
	if _drift_lbl.visible:
		feed_y = maxf(feed_y, _drift_lbl.global_position.y + _drift_lbl.size.y + 6.0)   # (under the drift readout)
	if mirror and mirror.is_visible_in_tree() and mirror.global_position.x < 360.0:
		feed_y = maxf(feed_y, mirror.global_position.y + mirror.size.y + 6.0)  # (not behind the mirror)
	_feed.position = Vector2(_mult_bg.global_position.x, feed_y) - play_layer.global_position
	_score.text = d.score
	_mult.text = d.mult
	_mult_bg.modulate = Color(1, 1, 1, 1) if d.combo_on else Color(1, 1, 1, 0.45)
	_combo.value = d.combo_frac
	if d.lives != _lives or d.max_lives != _max_lives or d.get("inf", false) != _lives_ctrl.has_meta("inf"):
		if d.get("inf", false):
			_lives_ctrl.set_meta("inf", true)
		else:
			_lives_ctrl.remove_meta("inf")
		_lives = d.lives
		_max_lives = d.max_lives
		_lives_ctrl.queue_redraw()
	_kmh.text = d.kmh
	var unit_key := [d.unit, d.gear, d.get("clock", "")]
	if unit_key != _unit_key:  # (the line under the speed changes with the gear and once a minute, not every frame)
		_unit_key = unit_key
		_unit.text = "%s  ·  GEAR %d  ·  %s" % unit_key
	_rpm.value = clampf(d.rpm, 0.0, 1.0)
	_set_fill(_rpm, _fill_red if d.rpm > 0.9 else (_fill_amber if d.rpm > 0.75 else _fill_white))
	_set_font_color(_kmh, AMBER if d.fast else LINE)
	_sp_tag.text = "HIGH SPEED BONUS" if d.fast else ""
	var dt_txt: String = d.get("drift", "")
	_drift_lbl.visible = dt_txt != "" and _dr_mode == ""
	if dt_txt != "" and _drift_lbl.text != dt_txt:
		_drift_lbl.text = dt_txt
		_set_font_color(_drift_lbl, MUTED)
		_drift_lbl.add_theme_font_size_override("font_size", 17)
	if d.has("dr"):
		_update_drift(d.dr)
	elif _dr_mode != "":
		_dr_end()
	if d.has("gear_dr"):
		var g := str(d.gear_dr)
		if _gear.text != g:
			_gear.text = g
		var kr: Rect2 = _kmh.get_global_rect()
		_gear.position = Vector2(kr.get_center().x - 118.0, kr.get_center().y - _gear.size.y / 2.0 + 2.0) - play_layer.global_position
		_set_font_color(_gear, TAIL if d.get("lim", false) else AMBER)
	if d.get("lim", false):
		_rpm.modulate.a = 0.45 if fmod(Time.get_ticks_msec() / 1000.0, 0.12) < 0.06 else 1.0   # (the limiter: the bar flickers)
	elif _rpm.modulate.a != 1.0:
		_rpm.modulate.a = 1.0
	if d.has("fuel"):
		var f: float = d.fuel
		_fuel_bar.value = clampf(f, 0.0, 1.0)
		var low := f < 0.25
		var blink := f < 0.1 and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.4
		_set_fill(_fuel_bar, _fill_red if low else (_fill_amber if f < 0.4 else _fill_white))
		_fuel_bar.modulate.a = 0.35 if blink else 1.0
		_fuel_val.text = d.fuel_l
		_set_font_color(_fuel_val, TAIL if low else LINE)
		_update_tracker(d.trk_on, d.trk_entry, d.trk_pumps)
	_update_check(d.get("chk_on", false), d.get("chk_dist", 0.0), d.get("chk_hot", false), d.get("chk_limit", ""))
	var sign_bg := Color("#173a6e", 0.92) if d.get("cop", false) else (RED_SIGN if d.boss else Color(SIGN, 0.88))
	if sign_bg != _sign_bg:  # (setting a style's colour redraws everything that uses it, even if it is the same colour)
		_sign_bg = sign_bg
		(_g["style"] as StyleBoxFlat).bg_color = sign_bg
	_g.title.text = d.title
	_g.sub.text = d.sub
	_g.l1.text = d.l1
	_g.l2.text = d.l2
	_g.b1.value = clampf(d.f1, 0.0, 1.0)
	_g.b2.value = clampf(d.f2, 0.0, 1.0)
	_g.v1.text = d.v1
	_g.v2.text = d.v2
	_set_fill(_g.b1, _fill_amber if d.done1 else _fill_white)
	_set_fill(_g.b2, _fill_red if d.boss else (_fill_amber if d.done2 else _fill_white))


## The fuel stop tracker: how far it is to where the stop's exit lane begins, counting down, with a bar that fills as
## it comes up; once the lane is there it says so ("MOVE RIGHT") and shows how far the pumps are. `entry` is the
## distance in metres to the start of the lane (zero or less inside it) and `pumps` the distance to the pumps.
func _update_tracker(on: bool, entry: float, pumps: float) -> void:
	if not on:
		if _trk.visible:
			_trk.visible = false
		return
	var lane := entry <= 0.0
	var head := "FUEL STOP"
	var big := ""
	if lane:
		head = "PUMPS %d m" % (int(maxf(pumps, 0.0) / 10.0) * 10)
		big = "MOVE RIGHT"
	elif entry >= 1000.0:
		big = "%.1f km" % (entry / 1000.0)
	else:
		big = "%d m" % (int(entry / 10.0) * 10)  # (in tens of metres: it is never a blur of digits)
	var key := head + "|" + big
	if key != _trk_key:
		_trk_key = key
		_trk_head.text = head
		_trk_dist.text = big
	if lane != _trk_lane or not _trk.visible:
		_trk_lane = lane
		var accent := LANE_GREEN if lane else AMBER
		_trk_style.border_color = accent
		_set_font_color(_trk_head, accent)
		_set_font_color(_trk_dist, LANE_GREEN if lane else LINE)
		_trk_dist.add_theme_font_size_override("font_size", 28 if lane else 34)
		_set_fill(_trk_bar, _fill_green if lane else _fill_amber)
	_trk_bar.value = clampf(1.0 - pumps / GasStation.EXIT_START, 0.0, 1.0) if lane else clampf(1.0 - entry / 3000.0, 0.0, 1.0)
	_trk.visible = true
	_place_tracker()


## Top right: under the CAM and pause buttons and the stage panel, over the notification bands (and below the
## mirror if it has been dragged over there).
func _place_tracker() -> void:
	var vp := play_layer.size if play_layer.size.x > 10.0 else get_viewport().get_visible_rect().size
	var w := maxf(_trk.size.x, _trk.custom_minimum_size.x)
	var x := vp.x - 22.0 - w
	var y := maxf(cam_btn.global_position.y + cam_btn.size.y, _goal.global_position.y + _goal.size.y) + 6.0
	if mirror and mirror.is_visible_in_tree():
		var m := Rect2(mirror.global_position, mirror.size).grow(3.0)
		if m.intersects(Rect2(Vector2(x, y), Vector2(w, _trk.size.y))):
			y = m.end.y + 2.0
	var at := Vector2(x, y) - play_layer.global_position
	if _trk.position != at:
		_trk.position = at


## The speed check tracker (the radar jammer's): how far the patrol car is, counting down, and whether the car is slow
## enough to go past it (green: "SPEED OK") or too fast (red, with the limit to slow to). `dist` is in metres and `limit`
## the limit in the units the player has chosen.
func _update_check(on: bool, dist: float, hot: bool, limit: String) -> void:
	if not on:
		if _chk.visible:
			_chk.visible = false
		return
	var big := "%d m" % (int(maxf(dist, 0.0) / 10.0) * 10)  # (in tens of metres: it is never a blur of digits)
	var note := ("SLOW TO " + limit) if hot else "SPEED OK"
	var key := big + "|" + note
	if key != _chk_key:
		_chk_key = key
		_chk_dist.text = big
		_chk_note.text = note
	if hot != _chk_hot or not _chk.visible:
		_chk_hot = hot
		var accent := TAIL if hot else LANE_GREEN
		_chk_style.border_color = accent
		_set_font_color(_chk_head, accent)
		_set_font_color(_chk_note, accent)
		_set_fill(_chk_bar, _fill_red if hot else _fill_green)
	_chk_bar.value = clampf(1.0 - dist / SpeedTrap.WARN, 0.0, 1.0)
	_chk.visible = true
	_place_check()


## Where the speed check tracker goes: the fuel stop tracker's place, or under it when that is showing too.
func _place_check() -> void:
	var vp := play_layer.size if play_layer.size.x > 10.0 else get_viewport().get_visible_rect().size
	var w := maxf(_chk.size.x, _chk.custom_minimum_size.x)
	var x := vp.x - 22.0 - w
	var y := maxf(cam_btn.global_position.y + cam_btn.size.y, _goal.global_position.y + _goal.size.y) + 6.0
	if _trk.visible:
		y = _trk.global_position.y + _trk.size.y + 6.0
	if mirror and mirror.is_visible_in_tree():
		var m := Rect2(mirror.global_position, mirror.size).grow(3.0)
		if m.intersects(Rect2(Vector2(x, y), Vector2(w, _chk.size.y))):
			y = m.end.y + 2.0
	var at := Vector2(x, y) - play_layer.global_position
	if _chk.position != at:
		_chk.position = at


## A warning across the top of the screen (the fuel stop is 1 km ahead, a speed check 250 m): it comes in, holds for
## five seconds and fades. `accent` is amber for the fuel stop and red for the police.
func fuel_warning(title: String, sub: String, accent := AMBER) -> void:
	if _warn_tween:
		_warn_tween.kill()
	_warn_style.border_color = accent
	_warn_sub.add_theme_color_override("font_color", accent)
	_warn_title.text = title
	_warn_sub.text = sub
	var vp := play_layer.size if play_layer.size.x > 10.0 else get_viewport().get_visible_rect().size
	_warn.custom_minimum_size.x = minf(vp.x - 44.0, 420.0)  # (between the score and the buttons)
	_warn.reset_size()
	var sz := _warn.get_combined_minimum_size()
	_warn.size = sz
	_warn.position = Vector2((vp.x - sz.x) / 2.0, float(_top_margin.get_theme_constant("margin_top")) - 8.0)
	_warn.modulate.a = 0.0
	_warn.visible = true
	_warn_tween = create_tween()
	_warn_tween.tween_property(_warn, "modulate:a", 1.0, 0.25)
	_warn_tween.tween_interval(5.0)
	_warn_tween.tween_property(_warn, "modulate:a", 0.0, 0.6)
	_warn_tween.tween_callback(func() -> void: _warn.visible = false)


func pop(text: String, kind := "") -> void:
	var size := 44
	var col := LINE
	if kind == "hot":
		size = 54
		col = AMBER
	elif kind == "small":
		size = 30
		col = MUTED
	elif kind == "bad":
		col = TAIL
	var l := _label(text, size, col, display_font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.modulate.a = 0.0
	_pops.add_child(l)
	_pops.move_child(l, 0)
	while _pops.get_child_count() > 4:
		var old := _pops.get_child(_pops.get_child_count() - 1)
		_pops.remove_child(old)
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.1)
	tw.tween_interval(0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.35)
	tw.tween_callback(l.queue_free)


## The size of a scoring message's text: small for a few points, growing with the score (a pass of 50 is
## 15 px, 1,000 is 21, 10,000 is 27 and 100,000 is 33).
static func score_size(pts: int) -> int:
	if pts <= 0:
		return 15
	return roundi(clampf(13.0 + 6.0 * log(1.0 + pts / 40.0) / log(10.0), 13.0, 34.0))


## The colour of a scoring message: white for the small ones, amber as it grows, orange for the big ones.
static func score_color(pts: int) -> Color:
	return LINE.lerp(AMBER, smoothstep(300.0, 2500.0, float(pts))).lerp(Color("#ff8a3d"), smoothstep(4000.0, 14000.0, float(pts)))


## A slim band with an accent stripe down its left edge.
func _band_style(accent: Color, alpha := 0.82, left_radius := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.045, 0.055, alpha)
	sb.border_color = accent
	sb.border_width_left = 5
	sb.corner_radius_top_left = left_radius
	sb.corner_radius_bottom_left = left_radius
	return sb


## A scoring message in the feed under the score counter: newest on top, a few at most, each fading out after
## a moment. Each is a slim band; its text is small and grows with the points scored (`pts`, 0 for a message
## that is not points: fuel, a hit...).
func pop_feed(text: String, kind := "", pts := 0) -> void:
	var accent := LINE
	var col := score_color(pts) if pts > 0 else LINE
	if kind == "hot":
		accent = AMBER
		if pts <= 0:
			col = AMBER
	elif kind == "bad":
		accent = TAIL
		col = LINE   # (white on a red band: red on the dark band could not be read, least of all under the hit's red)
	elif kind == "small":
		accent = MUTED
		col = MUTED
	else:
		accent = col
	var size := score_size(pts)
	if kind == "bad":
		size = maxi(size, 19)
	var p := PanelContainer.new()
	var sb := _band_style(accent, 0.55, 6)
	if kind == "bad":
		sb.bg_color = Color(0.42, 0.05, 0.04, 0.85)
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 9.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var label_text := text
	var num_text := ""
	if pts > 0 and text.rfind(" +") > 0:  # "NEAR MISS +245": the words stay small and the number grows
		label_text = text.substr(0, text.rfind(" +"))
		num_text = text.substr(text.rfind(" +") + 1)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	var l := _label(label_text, size if num_text == "" else clampi(12 + size / 6, 13, 17), col if num_text == "" else Color(LINE, 0.82), display_font)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(l)
	if num_text != "":
		var n := _label(num_text, size, col, display_font)
		n.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		n.add_theme_constant_override("shadow_offset_y", 2)
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(n)
	p.modulate.a = 0.0
	_feed.add_child(p)
	_feed.move_child(p, 0)
	while _feed.get_child_count() > 4:
		var old := _feed.get_child(_feed.get_child_count() - 1)
		_feed.remove_child(old)
		old.queue_free()
	# it grows out of the left edge (and a big score gives a little punch)
	var h := p.get_combined_minimum_size().y
	p.pivot_offset = Vector2(0.0, h / 2.0)
	p.scale = Vector2(0.55, 1.0)
	var tw := p.create_tween()
	tw.set_parallel(true)
	tw.tween_property(p, "modulate:a", 1.0, 0.08)
	tw.tween_property(p, "scale:x", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if pts >= 1000:
		tw.tween_property(p, "scale:y", 1.0, 0.22).from(1.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(1.1 + size / 40.0)
	tw.chain().tween_property(p, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(p.queue_free)


## Small floating message at a screen position (usually just above the car).
## It rises and fades; several in a row stack upwards instead of overlapping.
func pop_at(text: String, kind: String, pos: Vector2) -> void:
	var size := 24
	var col := LINE
	if kind == "hot":
		size = 28
		col = AMBER
	elif kind == "bad":
		col = TAIL
	elif kind == "small":
		col = MUTED
	var l := _label(text, size, col, display_font)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	l.modulate.a = 0.0
	play_layer.add_child(l)
	var live := 0
	for c in play_layer.get_children():
		if c.has_meta("float"):
			live += 1
	l.set_meta("float", true)
	var sz := l.get_minimum_size()
	var vp := get_viewport().get_visible_rect().size
	var start := Vector2(clampf(pos.x - sz.x / 2.0, 8.0, vp.x - sz.x - 8.0), pos.y - sz.y - live * (sz.y + 2.0))
	l.position = start
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "modulate:a", 1.0, 0.08)
	tw.tween_property(l, "position:y", start.y - 30.0, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(l.queue_free)


## A notification (the police, a boss, a new stage, an escape...): a slim band that slides in from the right
## edge, stays a moment and slides out again. `kind` colours its stripe: "alert" (red), "good" (green) or
## "info" (amber).
func banner(title: String, sub := "", kind := "info") -> void:
	var accent := AMBER
	var sub_col := MUTED
	if kind == "alert":
		accent = TAIL
		sub_col = Color("#ffb3a8")
	elif kind == "good":
		accent = Color("#5bd68b")
		sub_col = Color("#b9f0cf")
	var p := PanelContainer.new()
	var sb := _band_style(accent, 0.86, 10)
	sb.border_width_left = 7
	sb.content_margin_left = 16.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 9.0
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(vb)
	var t := _label(title, 30, LINE, display_font)
	vb.add_child(t)
	if sub != "":
		var sl := _label(sub, 15, sub_col, mono_font)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size.x = minf(maxf(t.get_minimum_size().x, 240.0), 460.0)
		vb.add_child(sl)
	play_layer.add_child(p)
	var sz := p.get_combined_minimum_size()
	p.size = sz
	var vp := play_layer.size if play_layer.size.x > 10.0 else get_viewport().get_visible_rect().size
	# a free slot under the others, then it slides in
	var slot := 0
	for b in _bands:
		if is_instance_valid(b):
			slot += 1
	var y0 := vp.y * 0.27
	if drift_on and vp.y > vp.x:
		var dp: Control = _dr.panel
		y0 = maxf(y0, dp.position.y + dp.size.y + 8.0)   # (under the drift counter, which stands in the same corner)
	var y := y0 + slot * (sz.y + 6.0)
	# (it stops at the right edge; where the drift tune's handbrake button is there, it stops beside it instead and fades
	# in and out there, so it never passes over the button)
	var x_end := vp.x - sz.x
	var x_from := vp.x
	var x_out := vp.x + 8.0
	if handbrake.visible:
		var hr := handbrake.get_global_rect().grow(8.0)
		hr.position -= play_layer.get_global_rect().position
		if Rect2(Vector2(x_end, y), sz).intersects(hr):
			x_end = hr.position.x - sz.x
			x_from = x_end + 40.0
			x_out = x_from
			p.modulate.a = 0.0
	p.position = Vector2(x_from, y)
	_bands.append(p)
	var hold := 1.7 + 0.03 * (title.length() + sub.length()) + (0.8 if kind == "alert" else 0.0)
	var tw := p.create_tween()
	tw.tween_property(p, "position:x", x_end, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if p.modulate.a < 0.5:
		tw.parallel().tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(hold)
	tw.tween_property(p, "position:x", x_out, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if x_out == x_from:
		tw.parallel().tween_property(p, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void:
		_bands.erase(p)
		p.queue_free())


func show_hint() -> void:
	_hint.text = {"wheel": "Turn the wheel to steer", "buttons": "Hold the arrow buttons to steer", "tilt": "Tilt the phone to steer",
		"stick": "Touch anywhere and push left or right to steer"}.get(Save.setting("steer_mode"), "Swipe left or right anywhere to steer")
	if _hint_tween:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(_hint, "modulate:a", 0.95, 0.3)
	_hint_tween.tween_interval(4.0)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.6)


## As a crash begins (`on`), say for a few seconds that the camera can be moved; gone as soon as a finger moves it, or
## when the crash is over (`on` false).
func crash_hint(on: bool) -> void:
	if _crash_tween:
		_crash_tween.kill()
	_crash_tween = create_tween()
	if on:
		_crash_tween.tween_interval(1.0)
		_crash_tween.tween_property(_crash_hint, "modulate:a", 0.9, 0.4)
		_crash_tween.tween_interval(3.5)
	_crash_tween.tween_property(_crash_hint, "modulate:a", 0.0, 0.4 if on else 0.2)


# ---------------------------------------------------------------- menus

## A screen that leaves the 3D view clear: no scrim, nothing that blocks
## touches except its own panels (listed in _solid so dragging elsewhere
## turns the garage camera).
func _sheet_screen(name: String) -> Control:
	var scr := Control.new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	scr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.set_meta("sheet", true)
	scr.visible = false
	root.add_child(scr)
	screens[name] = scr
	return scr


## A panel pinned to the bottom of a sheet screen, centred and width-capped.
func _bottom_panel(scr: Control, max_w := 720.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	var sb := _sign_style(SIGN)
	sb.bg_color = Color(SIGN, 0.94)
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.set_meta("max_w", max_w)
	scr.add_child(panel)
	_solid.append(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	scr.set_meta("panel", panel)
	return vb


func _build_menu() -> void:
	var scr := _sheet_screen("menu")
	# soft shading top and bottom so the text reads over the workshop
	for top in [true, false]:
		var g := TextureRect.new()
		var grad := Gradient.new()
		grad.set_color(0, Color(0, 0, 0, 0.55))
		grad.set_color(1, Color(0, 0, 0, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.fill_from = Vector2(0, 0) if top else Vector2(0, 1)
		gt.fill_to = Vector2(0, 1) if top else Vector2(0, 0)
		g.texture = gt
		g.stretch_mode = TextureRect.STRETCH_SCALE
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.anchor_right = 1.0
		if top:
			g.anchor_bottom = 0.22
		else:
			g.anchor_top = 0.6
			g.anchor_bottom = 1.0
		scr.add_child(g)
	# title and cash across the top
	var head := MarginContainer.new()
	head.anchor_right = 1.0
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.add_child(head)
	_menu["head"] = head
	var hr := _row(14)
	hr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(hr)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 0)
	tv.add_child(_eyebrow("Exit 12 · Service area · Your garage"))
	var title := _label("REDLINE RUSH", 64, LINE, display_font)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 3)
	tv.add_child(title)
	hr.add_child(tv)
	var chips := BoxContainer.new()   # (one above the other on a tall screen; side by side on a wide one, where the menu's panel came up over the second)
	chips.vertical = true
	chips.add_theme_constant_override("separation", 6)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hr.add_child(chips)
	_menu["chips"] = chips
	var a := _stat("$0", "Cash", AMBER)
	var b := _stat("0", "Best run")
	for st in [a, b]:
		(st[0] as Control).custom_minimum_size.x = 200
		(st[1] as Label).autowrap_mode = TextServer.AUTOWRAP_OFF  # (an amount that wraps reads as two numbers)
		chips.add_child(st[0])
	_menu["cash"] = a[1]
	_menu["best"] = b[1]
	# the car and what to do with it, at the bottom
	var v := _bottom_panel(scr)
	var nr := _row(10)
	v.add_child(nr)
	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_theme_constant_override("separation", 0)
	nv.add_child(_eyebrow("On the turntable"))
	_menu["car"] = _label("", 46, LINE, display_font)
	nv.add_child(_menu.car)
	_menu["dmg"] = _label("", 15, BAD, mono_font)
	nv.add_child(_menu.dmg)
	nr.add_child(nv)
	_menu["fuel"] = _label("", 15, AMBER, mono_font)
	_menu.fuel.size_flags_vertical = Control.SIZE_SHRINK_END
	nr.add_child(_menu.fuel)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	v.add_child(grid)
	for k in ["accel", "top", "grip", "brake"]:
		var sv := VBoxContainer.new()
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_theme_constant_override("separation", 2)
		var lab := _label("", 14, MUTED, mono_font)
		sv.add_child(lab)
		var bar := _bar(_fill_amber, 8)
		sv.add_child(bar)
		grid.add_child(sv)
		_menu["l_" + k] = lab
		_menu["b_" + k] = bar
	_menu["start"] = _button("DRIVE  →", "amber", "map")
	v.add_child(_menu.start)
	_menu["start_hint"] = _label("Pick a highway on the map, then hit the road", 15, MUTED, mono_font)
	_menu.start_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_menu.start_hint)
	# a car over REPAIR_SHOW worn: a button to have it fixed there and then, its price on it
	_menu["repair"] = _button("REPAIR CAR", "red", "repair_now", "menu")
	_menu.repair.add_theme_font_size_override("font_size", 28)
	_menu.repair.visible = false
	v.add_child(_menu.repair)
	var btns := GridContainer.new()
	btns.columns = 3
	btns.add_theme_constant_override("h_separation", 10)
	btns.add_theme_constant_override("v_separation", 10)
	v.add_child(btns)
	# (each key says what it is for, in a word under it)
	for bd in [["CARS", "garage", "cars", "Buy · choose"], ["UPGRADE", "garage", "up", "Tune · paint · repair"], ["SETTINGS", "settings", "", "Controls · sound"]]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bt := _button(bd[0], "light", bd[1], bd[2])
		bt.add_theme_font_size_override("font_size", 28)
		col.add_child(bt)
		var cap := _label(String(bd[3]).to_upper(), 13, MUTED, _spaced())
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(cap)
		btns.add_child(col)
	var lr := _row(10)
	v.add_child(lr)
	var tut := _button("TUTORIAL", "ghost", "tutorial")
	var help := _button("HOW TO PLAY", "ghost", "help")
	for lb in [tut, help]:
		lb.add_theme_font_size_override("font_size", 22)
		lr.add_child(lb)
	v.add_child(_label("Drag to look around your car", 15, MUTED, mono_font))
	_build_help()


func _build_help() -> void:
	var m := _modal("help", 820.0)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", 0)
	title.add_child(_eyebrow("Driver's handbook"))
	var tl := _label("HOW TO PLAY", 60, LINE, display_font)
	title.add_child(tl)
	(m.scr as Control).set_meta("title", tl)
	(m.head as VBoxContainer).add_child(title)
	var how := RichTextLabel.new()
	how.bbcode_enabled = true
	how.fit_content = true
	how.scroll_active = false
	how.mouse_filter = Control.MOUSE_FILTER_IGNORE
	how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	how.add_theme_font_size_override("normal_font_size", 22)
	how.add_theme_font_size_override("bold_font_size", 22)
	how.add_theme_color_override("default_color", MUTED)
	var w := "[b][color=#f3f5ef]"
	var e := "[/color][/b]"
	var h := "[b][color=#f5b52e]"
	how.text = (h + "CONTROLS" + e + "\n"
		+ "• " + w + "Gas" + e + " on the right, " + w + "brake" + e + " on the left.\n"
		+ "• " + w + "Steer" + e + " like a real car: it keeps going the way it points, so straighten up yourself and steer round the bends. Change the steering method in Settings › Controls.\n\n"
		+ h + "SCORING" + e + "\n"
		+ "• Pass cars close to score: inside 1 m is a " + w + "near miss" + e + ", inside 35 cm a " + w + "razor pass" + e + ", and changing lanes right beside a car a " + w + "close cut" + e + ". Each one builds your multiplier, so keep the chain going.\n"
		+ "• Going faster than 120 km/h (75 mph) earns a speed bonus.\n\n"
		+ h + "BOSSES" + e + "\n"
		+ "• Cover the distance or hit the points target and a " + w + "boss" + e + " turns up 10 seconds later. Out-score it over 2 km before the finish gantry. Win for prize money, an upgrade, and the boss's car goes on sale in the garage; lose and it costs a life, then it is a rematch.\n\n"
		+ h + "POLICE" + e + "\n"
		+ "• A " + w + "police car" + e + " waits outside the barrier every 5 to 15 km. Go past it faster than 120 km/h (75 mph) and the chase starts: stay untouched for 40 seconds and you earn a life, get rammed and you lose one.\n"
		+ "• The " + w + "radar jammer" + e + ", one of the upgrades a beaten boss can give you, warns you 250 m before a speed check.\n\n"
		+ h + "FUEL AND DAMAGE" + e + "\n"
		+ "• Watch the " + w + "fuel" + e + " gauge and pull into the fuel stops on the right.\n"
		+ "• Crashes " + w + "damage" + e + " your car, and a damaged car is slower until you pay to fix it in the garage's Repair tab. At 100% it is a wreck and the run ends.\n"
		+ "• Losing your last life plays the " + w + "crash" + e + " out in slow motion: swipe to look around it, pinch to zoom.\n\n"
		+ h + "GARAGE" + e + "\n"
		+ "• Spend your winnings in the " + w + "garage" + e + ": new cars, upgrades, paint, wheels and repairs.")
	(m.content as VBoxContainer).add_child(how)
	(m.foot as VBoxContainer).add_child(_button("BACK", "light", "menu"))


func _toggle(text: String, action: String) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 22)
	var sb := _flat(SIGN_DEEP, 12)
	sb.set_content_margin_all(14)
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, sb)
	b.add_theme_stylebox_override("focus", _flat(Color.TRANSPARENT, 12, AMBER, 3))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: act.emit(action, ""))
	b.set_meta("base", text)
	return b


func render_menu() -> void:
	_menu.cash.text = "$" + Fmt.num(Save.data.cash)
	_menu.best.text = Fmt.num(Save.data.best)
	var c := Data.car_by_id(Save.data.selected)
	_menu.car.text = String(c.name).to_upper()
	_menu.fuel.text = "%s · %d L" % [String(Data.FUEL_GRADES[c.get("fuel", "regular")].name).to_upper(), int(c.get("tank", 45))]
	# with your permanent upgrades applied, and what damage has taken off
	var wear := Save.wear(String(c.id))
	var wrecked := Data.is_wrecked(wear)
	_menu.dmg.text = "WRECKED · 100% · REPAIR IT TO DRIVE" if wrecked else (("DAMAGED · %d%% WORN · SLOWER UNTIL IT IS REPAIRED" % roundi(wear * 100.0))
		if wear > REPAIR_SHOW else ("DAMAGED · %d%% WORN · REPAIR IT IN THE WORKSHOP" % roundi(wear * 100.0)) if wear >= 0.02 else "")
	_menu.dmg.visible = wear >= 0.02
	(_menu.start as Button).text = "REPAIR YOUR CAR  →" if wrecked else "DRIVE  →"
	_menu.start_hint.text = "Your car is wrecked: repair it in the Upgrade screen first" if wrecked else "Pick a highway on the map, then hit the road"
	_repair_button(_menu.repair)
	var levels := {}
	for k in CarStats.PERM_KEYS:
		levels[k] = Save.perm_level(k)
	var cst := CarStats.compute(c, levels, {}, wear)
	var sh := CarStats.sheet(cst)
	var rows := {"accel": ["0-100 %.1f S" % sh.t100, 2.4 / sh.t100], "top": ["TOP %d KM/H" % roundi(sh.top_kmh), sh.top_kmh / 290.0],
		"grip": ["GRIP %.2f G" % sh.grip_g, float(cst.grip) / 15.0], "brake": ["100-0 %d M" % roundi(sh.stop_m), 28.0 / sh.stop_m]}
	for k in rows:
		_menu["l_" + k].text = rows[k][0]
		_menu["b_" + k].value = clampf(rows[k][1], 0.0, 1.0)


var _map := {}


## World map: the drawn map fills the screen, the chosen highway's details
## and the Drive button sit in a panel at the bottom.
func _build_map() -> void:
	var scr := _sheet_screen("map")
	var bg := ColorRect.new()
	bg.color = WorldMap.WATER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	scr.add_child(bg)
	_solid.append(bg)
	var wm := WorldMap.new()
	wm.set_anchors_preset(Control.PRESET_FULL_RECT)
	wm.picked.connect(func(i: int) -> void: act.emit("route", str(i)))
	scr.add_child(wm)
	_map["map"] = wm
	var head := MarginContainer.new()
	head.anchor_right = 1.0
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.add_child(head)
	_map["head"] = head
	var hv := VBoxContainer.new()
	hv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hv.add_theme_constant_override("separation", 0)
	head.add_child(hv)
	hv.add_child(_eyebrow("Interstate atlas · Tap a highway"))
	var t := _label("WORLD MAP", 58, LINE, display_font)
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	t.add_theme_constant_override("shadow_offset_y", 3)
	hv.add_child(t)
	_map["progress"] = _label("", 17, AMBER, mono_font)
	hv.add_child(_map.progress)
	var v := _bottom_panel(scr)
	_map["route"] = _label("", 40, LINE, display_font)
	_map.route.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_map.route)
	_map["info"] = _wrap("", 19, MUTED)
	v.add_child(_map.info)
	var row := _row(12)
	v.add_child(row)
	var a := _stat("", "Country")
	var b := _stat("", "Best here")
	var c := _stat("", "Bosses")
	for st in [a, b, c]:
		row.add_child(st[0])
	_map["land"] = a[1]
	(a[1] as Label).add_theme_font_size_override("font_size", 22)   # (a name of two words: smaller, in capitals like the tiles beside it)
	_map["best"] = b[1]
	_map["skill"] = c[1]
	_map["drive"] = _button("DRIVE  →", "amber", "drive")
	v.add_child(_map.drive)
	v.add_child(_button("BACK TO GARAGE", "ghost", "menu"))


func render_map() -> void:
	var wm: WorldMap = _map.map
	wm.unlocked = int(Save.data.get("routes", 1))
	wm.selected = int(Save.data.get("route_sel", 0))
	wm.best = Save.data.get("route_best", {})
	wm.queue_redraw()
	var i: int = wm.selected
	var r := Data.route_info(i)
	_map.route.text = "%s  %s → %s · %d KM" % [r.name, String(r.from).to_upper(), String(r.to).to_upper(), roundi(Data.route_km(i))]
	var nxt: String = Data.CITIES[i + 2].name if i + 2 < Data.CITIES.size() else ""
	var done: bool = wm.unlocked > i + 1 or (i == Data.ROUTES.size() - 1 and Save.data.get("route_done", false))
	if done:
		_map.info.text = "Cleared. Drive it again for a better score: %d km of bends to %s." % [roundi(Data.route_km(i)), r.to]
	elif nxt != "":
		_map.info.text = "%d km of bends to %s. Beat the final boss, %s, whose race finishes at the city, to open the highway on to %s." % [roundi(Data.route_km(i)), r.to, Data.final_boss(i).name, nxt]
	else:
		_map.info.text = "The last highway, %d km long. Beat %s here to conquer the map." % [roundi(Data.route_km(i)), Data.final_boss(i).name]
	_map.land.text = String(r.land.title).to_upper()
	_map.best.text = Fmt.num(int(wm.best.get(str(i), 0)))
	_map.skill.text = Data.route_difficulty(i)
	_map.progress.text = "%d OF %d HIGHWAYS OPEN" % [wm.unlocked, Data.ROUTES.size()]
	(_map.drive as Button).text = "REPAIR YOUR CAR FIRST  →" if Save.wrecked(String(Save.data.selected)) else "DRIVE  →"


func map_note(text: String) -> void:
	_map.info.text = text


const GARAGE_TABS := [["cars", "CARS"], ["up", "UPGRADES"], ["paint", "PAINT"], ["wheels", "WHEELS"], ["repair", "REPAIR"]]
const CAR_TAGS := {"pulse": "HOT HATCH", "vector": "SPORT SALOON", "hornet": "COMPACT", "comet": "COUPE", "kestrel": "HOT HATCH",
	"vanta": "SPORT SEDAN", "bruiser": "MUSCLE CAR", "halcyon": "SUPERCAR", "copperhead": "BOSS CAR · MUSCLE",
	"marshal": "BOSS CAR · INTERCEPTOR", "static": "BOSS CAR · ELECTRIC", "lastexit": "BOSS CAR · V12 HYPERCAR",
	"overdrive": "BOSS CAR · JDM COUPE", "blackice": "BOSS CAR · SUPER ESTATE", "risingsun": "BOSS CAR · AWD COUPE", "kingpin": "BOSS CAR · SUPER SUV",
	"knightfall": "BOSS CAR · GRAND TOURER", "silverarrow": "BOSS CAR · TRACK COUPE", "widowmaker": "BOSS CAR · REAR-ENGINE",
	"sidewinder": "BOSS CAR · MID-ENGINE", "oldflame": "BOSS CAR · CLASSIC", "apex": "BOSS CAR · W16 HYPERCAR"}
## The cars page's cells: [key, label, how a bigger number reads (1 better, -1 worse, 0 neither)]. See _stat_cell.
const STAT_CELLS := [["t100", "0-100 KM/H", -1], ["top", "TOP SPEED", 1], ["stop", "100-0 KM/H", -1], ["grip", "GRIP", 1],
	["agility", "AGILITY", 1], ["stability", "STABILITY", 1], ["kg", "WEIGHT", 0], ["range", "RANGE", 1]]
const GOOD := Color("#8be58b")
const BAD := Color("#ff8a7a")

var garage_view := ""  # the car being looked at on the cars tab ("" = the one you drive)
var browse_dir := 0    # which way the last browse went (1 next, -1 previous): the garage slides the car in from that side
var _swipe := {}       # a finger that may be swiping across the cars page
var _garage_msg := ""  # a line shown once at the top of the paint tab ("need $110 more")


## Test aid (--open=scroll:PIXELS): scroll the workshop's list (or the settings page, when it is open).
func scroll_garage(px: int) -> void:
	var sc: ScrollContainer = _garage.scroll
	if screens.has("settings") and (screens["settings"] as Control).visible:
		sc = (screens["settings"] as Control).get_meta("scroll")
	get_tree().create_timer(0.6).timeout.connect(func() -> void: sc.scroll_vertical = px)  # (once the page has its size)


## Say something once on the paint tab (a finish that could not be bought).
func garage_say(text: String) -> void:
	_garage_msg = text
	render_garage()


func _build_garage() -> void:
	var scr := _sheet_screen("garage")
	var v := _bottom_panel(scr)
	v.add_theme_constant_override("separation", 12)
	var head := _row(10)
	v.add_child(head)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	_garage["eyebrow"] = _eyebrow("Exit 12 · Service area")
	tv.add_child(_garage.eyebrow)
	_garage["title"] = _label("GARAGE", 48, LINE, display_font)
	tv.add_child(_garage.title)
	head.add_child(tv)
	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_END
	var ce := _eyebrow("Cash")
	ce.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ce.autowrap_mode = TextServer.AUTOWRAP_OFF  # (beside a small amount, "$0", it wrapped to CAS / H)
	cv.add_child(ce)
	_garage["cash"] = _label("$0", 34, AMBER, mono_font)
	_garage.cash.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cv.add_child(_garage.cash)
	head.add_child(cv)
	var tabs := _row(8)
	v.add_child(tabs)
	for t in GARAGE_TABS:
		var tb := Button.new()
		tb.text = t[1]
		tb.add_theme_font_override("font", display_font)
		tb.add_theme_font_size_override("font_size", 18)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var id: String = t[0]
		tb.pressed.connect(func() -> void: act.emit("tab", id))
		tabs.add_child(tb)
		_garage["tab_" + id] = tb
	v.add_child(_build_cars_page())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 420
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 100000  # touch scrolling is handled in _input instead
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 14)
	scroll.add_child(list)
	_garage["list"] = list
	_garage["scroll"] = scroll
	var done := _button("DONE", "light", "menu")
	done.add_theme_font_size_override("font_size", 28)
	v.add_child(done)


## The cars tab: one car at a time, with arrows to go through them all, its numbers against the car you drive
## and a button for what you can do with it.
func _build_cars_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	_garage["page_cars"] = page
	var top := _row(10)
	page.add_child(top)
	top.add_child(_nav_button("‹", -1))
	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_theme_constant_override("separation", 0)
	_garage["meta"] = _eyebrow("")
	_garage.meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nv.add_child(_garage.meta)
	_garage["name"] = _label("", 52, LINE, display_font)
	_garage.name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nv.add_child(_garage.name)
	top.add_child(nv)
	top.add_child(_nav_button("›", 1))
	var dots := HBoxContainer.new()  # one dot for every car: where you are in the list, and what you have
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 7)
	dots.custom_minimum_size.y = 14
	for i in Data.CARS.size():
		var dot := Panel.new()
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dots.add_child(dot)
	_garage["dots"] = dots
	page.add_child(dots)
	_garage["blurb"] = _wrap("", 19, MUTED)
	_garage.blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_garage.blurb.max_lines_visible = 2
	page.add_child(_garage.blurb)
	_garage["fuel"] = _label("", 15, AMBER, mono_font)
	_garage.fuel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_garage.fuel)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	page.add_child(grid)
	for sk in STAT_CELLS:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 3)
		var lr := _row(4)
		var lab := _label(sk[1], 13, MUTED, mono_font)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dl := _label("", 13, MUTED, mono_font)
		lr.add_child(lab)
		lr.add_child(dl)
		cell.add_child(lr)
		var bar := _bar(_fill_white, 9)
		cell.add_child(bar)
		var val := _label("", 17, LINE, mono_font)
		cell.add_child(val)
		grid.add_child(cell)
		_garage["st_" + String(sk[0])] = {"bar": bar, "val": val, "delta": dl}
	# the one button: three looks (white, amber, outline) of which one shows
	for kind in ["light", "amber", "ghost"]:
		var b := _button("", kind, "")
		b.add_theme_font_size_override("font_size", 32)
		b.custom_minimum_size.y = 64
		b.pressed.connect(func() -> void:
			if String(_garage.get("act", "")) != "":
				act.emit(_garage.act, _garage.get("act_arg", "")))
		page.add_child(b)
		_garage["btn_" + kind] = b
	return page


func _nav_button(text: String, dir: int) -> Button:
	var b := _button(text, "ghost", "")
	b.add_theme_font_size_override("font_size", 46)
	b.custom_minimum_size = Vector2(76, 76)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void: browse(dir))
	return b


## The next (or previous) car on the cars tab: it comes up on the turntable.
func browse(dir: int) -> void:
	if clicks_blocked():
		return  # (a drag that scrolled the menu must not also press the arrow it ended on)
	var ids: Array = []
	for c in Data.CARS:
		ids.append(c.id)
	var cur: String = garage_view if garage_view != "" else String(Save.data.selected)
	var i := ids.find(cur)
	garage_view = ids[(i + dir + ids.size()) % ids.size()]
	browse_dir = dir
	act.emit("preview", garage_view)
	render_garage()


## A swipe sideways across the cars page (that does not start on a button) goes to the next car, or the previous
## one: the car follows the finger, so a swipe to the left brings the next one in from the right.
func _swipe_event(event: InputEvent) -> void:
	if garage_tab != "cars" or not screens.has("garage") or not (screens.garage as Control).visible or not _garage.has("page_cars"):
		_swipe = {}
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		var page := _garage.page_cars as Control
		if e.pressed:
			if page.visible and page.get_global_rect().has_point(e.position) and not _over_button(page, e.position):
				_swipe = {"i": e.index, "x": e.position.x, "y": e.position.y, "t": Time.get_ticks_msec()}
		elif not _swipe.is_empty() and e.index == _swipe.i:
			var dx: float = e.position.x - float(_swipe.x)
			var dy: float = e.position.y - float(_swipe.y)
			var quick := Time.get_ticks_msec() - int(_swipe.t) < 900
			_swipe = {}
			if quick and absf(dx) > 70.0 and absf(dx) > absf(dy) * 1.5:
				browse(1 if dx < 0.0 else -1)


## Test aid (--open-at=SECONDS:swipe:-1 or 1): a finger swipes across the car's name on the cars page, to the left (-1) or right.
func test_swipe(dir: int) -> void:
	var r := (_garage.name as Control).get_global_rect()
	var y := r.get_center().y
	var x0 := r.get_center().x - float(dir) * 110.0
	var to_window := get_viewport().get_final_transform()  # (an event is given in the window's pixels, and arrives in the menu's)
	for pe in [[x0, true], [x0 + float(dir) * 220.0, false]]:
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.position = to_window * Vector2(float(pe[0]), y)
		t.pressed = bool(pe[1])
		Input.parse_input_event(t)


func _over_button(n: Node, pos: Vector2) -> bool:
	for ch in n.get_children():
		if ch is Button and (ch as Button).is_visible_in_tree() and (ch as Button).get_global_rect().has_point(pos):
			return true
		if _over_button(ch, pos):
			return true
	return false


## A little drawing of a wheel design, for the buttons of the Wheels tab.
class WheelIcon extends Control:
	var design := "5spoke"
	var rim := Color("#c3c8ce")
	var ring := Color(1, 1, 1, 0.26)  # the ring round it
	var ring_width := 2.0
	## n spokes of w0 wide at the hub and w1 at the rim (a fraction of the wheel's radius), swept by `twist` on the way.
	const SPOKES := {
		"5spoke": {"n": 5, "w0": 0.16, "w1": 0.3}, "multi": {"n": 10, "w0": 0.08, "w1": 0.11}, "mesh": {"n": 10, "w0": 0.06, "w1": 0.07, "pair": 0.34},
		"turbine": {"n": 14, "w0": 0.08, "w1": 0.17, "twist": 0.42}, "double": {"n": 5, "w0": 0.08, "w1": 0.1, "pair": 0.11},
		"blade": {"n": 7, "w0": 0.09, "w1": 0.26, "twist": 0.75}, "tri": {"n": 3, "w0": 0.3, "w1": 0.55}, "star": {"n": 8, "w0": 0.09, "w1": 0.24},
		"deep": {"n": 6, "w0": 0.17, "w1": 0.27}, "twist10": {"n": 10, "w0": 0.07, "w1": 0.1, "twist": 0.32},
		"classic": {"n": 5, "w0": 0.2, "w1": 0.28}, "forged": {"n": 6, "w0": 0.07, "w1": 0.09, "pair": 0.12, "twist": 0.28},
		"rally": {"n": 6, "w0": 0.18, "w1": 0.2}, "mono12": {"n": 12, "w0": 0.05, "w1": 0.06},
		"directional": {"n": 5, "w0": 0.1, "w1": 0.21, "twist": 0.5}, "track7": {"n": 7, "w0": 0.1, "w1": 0.13},
	}

	func _spoke(c: Vector2, rad: float, ang: float, twist: float, r0: float, r1: float, w0: float, w1: float, col: Color) -> void:
		var a0 := ang - PI / 2.0  # (angle 0 is straight up)
		var a1 := a0 + twist
		var u0 := Vector2(cos(a0), sin(a0))
		var u1 := Vector2(cos(a1), sin(a1))
		var t0 := Vector2(-u0.y, u0.x)
		var t1 := Vector2(-u1.y, u1.x)
		var p0 := c + u0 * rad * r0
		var p1 := c + u1 * rad * r1
		draw_colored_polygon(PackedVector2Array([p0 - t0 * rad * w0 / 2.0, p0 + t0 * rad * w0 / 2.0, p1 + t1 * rad * w1 / 2.0, p1 - t1 * rad * w1 / 2.0]), col)

	func _draw() -> void:
		var c := size / 2.0
		var rad := minf(size.x, size.y) / 2.0 - 4.0
		var dark := Color("#0c0d0f")
		var metal := rim.lerp(Color.WHITE, 0.08) if rim.get_luminance() > 0.12 else rim.lightened(0.45)
		draw_circle(c, rad, Color("#16171a"))                  # the tyre
		draw_circle(c, rad * 0.74, dark)                       # the dark behind the spokes
		match design:
			"steel", "hubcap", "pepper":
				draw_circle(c, rad * 0.72, metal.darkened(0.3) if design != "pepper" else metal.darkened(0.1))
				var holes := 8 if design == "hubcap" else 6
				for k in holes:
					draw_circle(c + Vector2.from_angle(TAU * k / holes) * rad * (0.5 if design == "pepper" else 0.46), rad * (0.1 if design == "pepper" else 0.06), dark)
				if design == "hubcap":   # (a big chrome cap over the middle)
					draw_circle(c, rad * 0.36, Color("#e8ebee"))
			"aero":
				draw_circle(c, rad * 0.72, metal.darkened(0.12))
				for k in 8:
					_spoke(c, rad, TAU * k / 8.0, 0.0, 0.46, 0.7, 0.12, 0.12, dark)
			"vent":
				draw_circle(c, rad * 0.72, metal.darkened(0.12))
				for k in 12:
					draw_circle(c + Vector2.from_angle(TAU * k / 12.0) * rad * 0.58, rad * 0.055, dark)
				for k in 6:
					draw_circle(c + Vector2.from_angle(TAU * k / 6.0 + 0.26) * rad * 0.34, rad * 0.045, dark)
			"wire":
				for k in 28:
					_spoke(c, rad, TAU * k / 28.0, 0.5 if k % 2 == 0 else -0.5, 0.12, 0.7, 0.025, 0.03, metal)
			"split", "y5":
				for k in 5:
					var a := TAU * k / 5.0
					_spoke(c, rad, a, 0.0, 0.1, 0.42, 0.17, 0.12, metal)
					for tw in [-0.3, 0.3]:
						_spoke(c, rad, a, tw, 0.4, 0.7, 0.1, 0.14, metal)
			_:
				var sp: Dictionary = SPOKES.get(design, SPOKES["5spoke"])
				var n := int(sp.n)
				for k in n:
					var base := TAU * k / n
					if sp.has("pair"):
						for tw in [-float(sp.pair), float(sp.pair)]:
							_spoke(c, rad, base + tw * 0.4, tw * 0.6 + float(sp.get("twist", 0.0)), 0.12, 0.7, float(sp.w0), float(sp.w1), metal)
					else:
						_spoke(c, rad, base, float(sp.get("twist", 0.0)), 0.12, 0.7, float(sp.w0), float(sp.w1), metal)
		draw_arc(c, rad * 0.72, 0.0, TAU, 48, metal, maxf(2.0, rad * 0.075))  # the lip of the rim
		draw_circle(c, rad * 0.14, metal.lightened(0.1))                      # the hub
		draw_circle(c, rad * 0.06, dark)
		draw_arc(c, rad + 2.0, 0.0, TAU, 48, ring, ring_width)


static var _ball_shader: Shader


## A little ball in a colour and a finish (shaders/finish_ball.gdshader, finish as an index into Data.FINISHES, 7 for an
## alloy wheel): the picture on a swatch. `dim`: a finish that has not been bought yet.
func _ball(col: Color, finish: int, on: bool, size := 76.0, dim := false, pearl := Color(0, 0, 0, 0)) -> Control:
	if _ball_shader == null:
		_ball_shader = load("res://shaders/finish_ball.gdshader")
	var rect := ColorRect.new()
	rect.custom_minimum_size = Vector2(size, size)
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = _ball_shader
	m.set_shader_parameter("base", col)
	m.set_shader_parameter("finish", finish)
	m.set_shader_parameter("ring", AMBER if on else Color(1, 1, 1, 0.26))
	m.set_shader_parameter("ring_width", 0.1 if on else 0.045)
	m.set_shader_parameter("dim", 1.0 if dim else 0.0)
	m.set_shader_parameter("pearl_col", pearl)  # (a pearlescent ball: the colour it turns to, when one is chosen)
	m.set_shader_parameter("use_pearl", 1.0 if pearl.a > 0.0 else 0.0)
	rect.material = m
	return rect


## A wheel design button: a drawing of the wheel (in the rim colour) and its name.
func _wheel_btn(design: String, caption: String, on: bool, rim: Color) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 112)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clear := _flat(Color(1, 1, 1, 0.1) if on else Color(0, 0, 0, 0), 14)
	b.add_theme_stylebox_override("normal", clear)
	b.add_theme_stylebox_override("hover", clear)
	b.add_theme_stylebox_override("pressed", _flat(Color(1, 1, 1, 0.16), 14))
	b.add_theme_stylebox_override("focus", _flat(Color.TRANSPARENT, 14))
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 4
	vb.offset_right = -4
	vb.offset_top = 8
	vb.offset_bottom = -6
	vb.add_theme_constant_override("separation", 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	var icon := WheelIcon.new()
	icon.design = design
	icon.rim = rim
	icon.ring = AMBER if on else Color(1, 1, 1, 0.26)
	icon.ring_width = 4.0 if on else 2.0
	icon.custom_minimum_size = Vector2(76, 76)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(icon)
	var l := _label(caption, 13, LINE if on else MUTED, mono_font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(l)
	b.pressed.connect(func() -> void: act.emit("rim", design))
	_juice(b)
	return b


## A colour chip button for the paint and wheel tabs: a ball in the colour (in `finish`), its name and, if there is
## one, a line under it (the price of a finish, say).
func _swatch(col: Color, caption: String, on: bool, action: String, arg: String, finish := 7, sub := "", sub_color := MUTED, dim := false, pearl := Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 124 if sub != "" else 112)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clear := _flat(Color(1, 1, 1, 0.1) if on else Color(0, 0, 0, 0), 14)
	var press := _flat(Color(1, 1, 1, 0.16), 14)
	b.add_theme_stylebox_override("normal", clear)
	b.add_theme_stylebox_override("hover", clear)
	b.add_theme_stylebox_override("pressed", press)
	b.add_theme_stylebox_override("focus", _flat(Color.TRANSPARENT, 14))
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 4
	vb.offset_right = -4
	vb.offset_top = 8
	vb.offset_bottom = -6
	vb.add_theme_constant_override("separation", 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	vb.add_child(_ball(col, finish, on, 76.0, dim, pearl))
	var l := _label(caption, 13, LINE if on else MUTED, mono_font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(l)
	if sub != "":
		var sl := _label(sub, 14, sub_color, mono_font)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sl)
	b.pressed.connect(func() -> void: act.emit(action, arg))
	_juice(b)
	return b


func _card() -> Array:
	var p := PanelContainer.new()
	var sb := _flat(Color(SIGN_DEEP, 0.92), 16, HAIR, 2)
	sb.set_content_margin_all(16)
	p.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)
	return [p, vb]


func _style_tab(b: Button, on: bool) -> void:
	var sb := _flat(LINE if on else Color(0, 0, 0, 0.22), 12, Color(1, 1, 1, 0.0) if on else HAIR, 0 if on else 2)
	sb.set_content_margin_all(10)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#ffffff") if on else Color(1, 1, 1, 0.09)
	for k in ["normal", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, sb)
	b.add_theme_stylebox_override("hover", hover)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, SIGN_DEEP if on else Color(LINE, 0.72))


## Ease a bar to a new value (or just set it when it is not on screen).
func _tween_bar(bar: ProgressBar, v: float) -> void:
	if bar.has_meta("tw"):
		var old: Variant = bar.get_meta("tw")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	if not bar.is_visible_in_tree():
		bar.value = v
		return
	var tw := bar.create_tween()
	tw.tween_property(bar, "value", v, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	bar.set_meta("tw", tw)


func render_garage() -> void:
	_garage.cash.text = "$" + Fmt.num(Save.data.cash)
	if garage_tab != "cars" or garage_view == String(Save.data.selected):
		garage_view = ""
	var sel_car := Data.car_by_id(Save.data.selected)
	for t in GARAGE_TABS:
		_style_tab(_garage["tab_" + t[0]] as Button, garage_tab == t[0])
	# a car more than REPAIR_SHOW worn: the repair tab says so, in red with the price, whichever tab is open
	var rtab := _garage.tab_repair as Button
	if Save.wear(String(sel_car.id)) > REPAIR_SHOW:
		rtab.text = "REPAIR $%s" % Fmt.num(Save.repair_price(sel_car))
		if garage_tab != "repair":
			var rsb := _flat(REPAIR_RED, 12)
			rsb.set_content_margin_all(10)
			for k in ["normal", "pressed", "focus", "hover"]:
				rtab.add_theme_stylebox_override(k, rsb)
			for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				rtab.add_theme_color_override(k, LINE)
	else:
		rtab.text = "REPAIR"
	var on_cars := garage_tab == "cars"
	_garage.title.text = "GARAGE" if on_cars else "WORKSHOP"
	_garage.eyebrow.text = "EXIT 12 · SERVICE AREA" if on_cars else "WORKING ON · " + String(sel_car.name).to_upper()
	(_garage.page_cars as Control).visible = on_cars
	(_garage.scroll as Control).visible = not on_cars
	if on_cars:
		_render_cars_page(sel_car)
	else:
		_render_garage_list(sel_car)
	_fit_sheet.call_deferred(screens["garage"])


## A price you cannot pay yet: what you are short of, beside it; with no cash at all, just the price (the shortfall was
## the price again: "$600 · NEED $600 MORE").
func _short_of(verb: String, price: int) -> String:
	var short := price - int(Save.data.cash)
	if short >= price:
		return "%s$%s" % [verb, Fmt.num(price)]
	return "%s$%s  ·  NEED $%s MORE" % [verb, Fmt.num(price), Fmt.num(short)]


func _render_cars_page(cur: Dictionary) -> void:
	var vc := Data.car_by_id(garage_view if garage_view != "" else String(cur.id))
	var idx := 0
	for i in Data.CARS.size():
		if Data.CARS[i].id == vc.id:
			idx = i
	var owned := Save.owns(vc.id)
	var sel: bool = cur.id == vc.id
	var locked: bool = vc.boss >= 0 and not Save.is_unlocked(vc.id)
	var vw := Save.wear(String(vc.id))
	_garage.meta.text = "%d / %d  ·  %s%s" % [idx + 1, Data.CARS.size(), CAR_TAGS.get(vc.id, ""), ("  ·  WRECKED" if Data.is_wrecked(vw) else "  ·  DAMAGED %d%%" % roundi(vw * 100.0)) if vw >= 0.02 else ""]
	_garage.name.text = String(vc.name).to_upper()
	var dot_row := _garage.dots as HBoxContainer
	for i in dot_row.get_child_count():
		var dc: Dictionary = Data.CARS[i]
		var here: bool = i == idx
		var d_owned := Save.owns(dc.id)
		var d_locked: bool = dc.boss >= 0 and not Save.is_unlocked(dc.id)
		var sz := 12.0 if here else 8.0
		var col := AMBER if here else (Color(LINE, 0.9) if d_owned else (Color(1, 1, 1, 0.16) if d_locked else Color(1, 1, 1, 0.42)))
		var dsb := _flat(col, 6)
		if d_locked and not here:
			dsb = _flat(Color.TRANSPARENT, 6, Color(1, 1, 1, 0.3), 1)
		(dot_row.get_child(i) as Panel).custom_minimum_size = Vector2(sz, sz)
		(dot_row.get_child(i) as Panel).add_theme_stylebox_override("panel", dsb)
	var gate := Data.car_unlock_route(vc)
	if not locked:
		_garage.blurb.text = vc.blurb
	elif gate >= 0:
		_garage.blurb.text = "Clear highway %d, %s, to put this car up for sale." % [gate + 1, Data.route_info(gate).title]
	else:
		_garage.blurb.text = "Beat %s (who races on %s and after) to put this car up for sale." % [Data.BOSSES[vc.boss].name, Data.ROUTES[Data.boss_first_route(int(vc.boss))].name]
	_garage.fuel.text = "%s FUEL  ·  %d L TANK" % [String(Data.FUEL_GRADES[vc.get("fuel", "regular")].name).to_upper(), int(vc.get("tank", 45))]
	# the car as it leaves the showroom, against the car you drive (upgrades and damage show on the main menu)
	var sheet := CarStats.sheet(CarStats.compute(vc))
	var cur_sheet := CarStats.sheet(CarStats.compute(cur))
	for sk in STAT_CELLS:
		var key: String = sk[0]
		var shown := _stat_cell(key, sheet)
		var cell: Dictionary = _garage["st_" + key]
		cell.val.text = shown.text
		_tween_bar(cell.bar, clampf(float(shown.fill), 0.0, 1.0))
		var other := _stat_cell(key, cur_sheet)
		var d: float = float(shown.value) - float(other.value)
		var dl: Label = cell.delta
		if sel or absf(d) < float(shown.min_delta):
			dl.text = ""
		else:
			var fmt: String = shown.fmt
			dl.text = ("▲" if d > 0.0 else "▼") if fmt == "" else (fmt % roundi(d) if shown.whole else fmt % d)
			var kind: int = sk[2]
			dl.add_theme_color_override("font_color", MUTED if kind == 0 else (GOOD if d * kind > 0.0 else BAD))
	# what the button does
	var kind := "light"
	var text := ""
	var act_name := ""
	var disabled := false
	if sel:
		kind = "ghost"
		text = "✓  DRIVING"
	elif owned:
		text = "SELECT"
		act_name = "select"
	elif locked:
		kind = "ghost"
		text = "LOCKED"
		disabled = true
	else:
		kind = "amber"
		text = "BUY  $" + Fmt.num(vc.price)
		act_name = "buy"
		disabled = Save.data.cash < vc.price
		if disabled:
			text = _short_of("BUY  ", int(vc.price))
	_garage["act"] = act_name
	_garage["act_arg"] = vc.id
	for k in ["light", "amber", "ghost"]:
		var b: Button = _garage["btn_" + k]
		b.visible = k == kind
		if k == kind:
			b.text = text
			b.disabled = disabled
			b.add_theme_font_size_override("font_size", 32 if text.length() < 18 else 22)
			for ck in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(ck, AMBER if sel else (LINE if k == "ghost" else (AMBER_INK if k == "amber" else SIGN_DEEP)))


## One cell of the cars page for a car's sheet (CarStats.sheet): its value, what it says, how full its bar is, the
## smallest difference worth showing against another car and how that difference is written ("" = just an arrow).
func _stat_cell(key: String, sh: Dictionary) -> Dictionary:
	match key:
		"t100":
			return {"value": sh.t100, "text": "%.1f s" % sh.t100, "fill": 2.4 / float(sh.t100), "min_delta": 0.05, "fmt": "%+.1f", "whole": false}
		"top":
			return {"value": sh.top_kmh, "text": "%d km/h" % roundi(sh.top_kmh), "fill": float(sh.top_kmh) / 290.0, "min_delta": 2.0, "fmt": "%+d", "whole": true}
		"stop":
			return {"value": sh.stop_m, "text": "%d m" % roundi(sh.stop_m), "fill": 28.0 / float(sh.stop_m), "min_delta": 0.5, "fmt": "%+d", "whole": true}
		"grip":
			return {"value": sh.grip_g, "text": "%.2f g" % sh.grip_g, "fill": float(sh.grip_g) * 9.81 / 15.0, "min_delta": 0.02, "fmt": "%+.2f", "whole": false}
		"agility":
			return {"value": sh.agility, "text": CarStats.agility_word(sh.agility), "fill": float(sh.agility) / 1.6, "min_delta": 0.04, "fmt": "", "whole": false}
		"stability":
			return {"value": sh.stability, "text": CarStats.stability_word(sh.stability), "fill": float(sh.stability) / 1.6, "min_delta": 0.04, "fmt": "", "whole": false}
		"kg":
			return {"value": sh.kg, "text": "%s kg" % Fmt.num(roundi(sh.kg)), "fill": float(sh.kg) / 2000.0, "min_delta": 20.0, "fmt": "%+d", "whole": true}
		_:
			return {"value": sh.range_km, "text": "%.1f km" % sh.range_km, "fill": float(sh.range_km) / 24.0, "min_delta": 0.3, "fmt": "%+.1f", "whole": false}


func _render_garage_list(sel_car: Dictionary) -> void:
	var list: VBoxContainer = _garage.list
	for ch in list.get_children():
		list.remove_child(ch)
		ch.queue_free()
	if garage_tab == "paint":
		var lk: Dictionary = Save.data.get("looks", {}).get(sel_car.id, {})
		var cur: String = lk.get("color", "")
		var cur_fin: String = lk.get("finish", "gloss") if lk.get("finish", "") != "" else "gloss"
		var cur_name := "Factory"
		for pnt in Data.PAINTS:
			if pnt[1] == cur:
				cur_name = pnt[0]
		var cur_col := Color(sel_car.color) if cur == "" else Color(cur)
		var cur_pearl_hex: String = lk.get("pearl", "")  # a pearlescent paint has a second colour: the one it turns to
		var cur_pearl := Color(cur_pearl_hex) if cur_pearl_hex != "" else Color(0, 0, 0, 0)
		if _garage_msg != "":
			list.add_child(_wrap(_garage_msg, 21, AMBER))
			_garage_msg = ""
		list.add_child(_eyebrow("Finish · %s" % Data.finish_by_id(cur_fin).name))
		list.add_child(_wrap(String(Data.finish_by_id(cur_fin).blurb) + " A finish is bought once and goes on any of your cars.", 18, MUTED))
		var fg := GridContainer.new()
		fg.columns = 4
		fg.add_theme_constant_override("h_separation", 4)
		fg.add_theme_constant_override("v_separation", 4)
		list.add_child(fg)
		for fi in Data.FINISHES.size():
			var fin: Dictionary = Data.FINISHES[fi]
			var owned := Save.finish_owned(String(fin.id))
			var afford: bool = int(Save.data.cash) >= int(fin.price)
			var sub := "ON" if fin.id == cur_fin else ("OWNED" if owned else "$" + Fmt.num(fin.price))
			var sub_col: Color = LINE if fin.id == cur_fin else (MUTED if owned or not afford else AMBER)
			fg.add_child(_swatch(cur_col, String(fin.name).to_upper(), fin.id == cur_fin, "finish", String(fin.id), fi, sub, sub_col, not owned, cur_pearl if fin.id == "pearl" else Color(0, 0, 0, 0)))
		list.add_child(_eyebrow(("Body colour · %s" if cur_fin == "pearl" else "Colour · %s") % cur_name))
		list.add_child(_wrap("Colours are free. They show on the car straight away, in the finish you have chosen." if cur_fin != "pearl"
			else "A pearlescent paint takes two colours. This is the body colour; the one it turns to is below.", 18, MUTED))
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		list.add_child(grid)
		var fin_idx := 0
		for fi in Data.FINISHES.size():
			if Data.FINISHES[fi].id == cur_fin:
				fin_idx = fi
		for pnt in Data.PAINTS:
			var hex: String = pnt[1]
			var col := Color(sel_car.color) if hex == "" else Color(hex)
			grid.add_child(_swatch(col, String(pnt[0]).to_upper(), hex == cur, "paint", hex, fin_idx, "", MUTED, false, cur_pearl if cur_fin == "pearl" else Color(0, 0, 0, 0)))
		if cur_fin == "pearl":
			var pname := "Auto"
			for pnt in Data.PAINTS:
				if pnt[1] != "" and String(pnt[1]).to_lower() == cur_pearl_hex.to_lower():
					pname = pnt[0]
			list.add_child(_eyebrow("Pearl colour · %s" % pname))
			list.add_child(_wrap("The colour it turns to, showing through the body colour as the light moves over the car. Auto makes one from the body colour.", 18, MUTED))
			var pg := GridContainer.new()
			pg.columns = 5
			pg.add_theme_constant_override("h_separation", 4)
			pg.add_theme_constant_override("v_separation", 4)
			list.add_child(pg)
			pg.add_child(_swatch(cur_col, "AUTO", cur_pearl_hex == "", "pearl", "", 4))
			for pnt in Data.PAINTS:
				if pnt[1] == "":
					continue
				pg.add_child(_swatch(Color(String(pnt[1])), String(pnt[0]).to_upper(), String(pnt[1]).to_lower() == cur_pearl_hex.to_lower(), "pearl", String(pnt[1]), 0))
	elif garage_tab == "wheels":
		var stl := Save.car_style(sel_car)
		var cur_rim: String = stl.get("rim", "5spoke")
		var cur_col: String = stl.get("rim_color", "#c3c8ce")
		var rim_name := "Factory" if cur_rim == "factory" else ""
		for rm in Data.RIMS:
			if rm[0] == cur_rim:
				rim_name = rm[1]
		var col_name := ""
		for rc in Data.RIM_COLORS:
			if String(rc[1]).to_lower() == cur_col.to_lower():
				col_name = rc[0]
		list.add_child(_eyebrow("Wheel design · %s" % rim_name))
		var rg := GridContainer.new()
		rg.columns = 4
		rg.add_theme_constant_override("h_separation", 4)
		rg.add_theme_constant_override("v_separation", 4)
		list.add_child(rg)
		if CarModel.has_factory_wheels(String(sel_car.shape)):   # (the car's own wheels, as its model has them)
			rg.add_child(_wheel_btn("factory", "FACTORY", cur_rim == "factory", Color("#1b1d21")))
		for rm in Data.RIMS:
			rg.add_child(_wheel_btn(String(rm[0]), String(rm[1]).to_upper(), rm[0] == cur_rim, Color(cur_col)))
		list.add_child(_eyebrow("Wheel finish · %s" % col_name))
		var cg := GridContainer.new()
		cg.columns = 4
		cg.add_theme_constant_override("h_separation", 4)
		cg.add_theme_constant_override("v_separation", 4)
		list.add_child(cg)
		for rc in Data.RIM_COLORS:
			cg.add_child(_swatch(Color(rc[1]), String(rc[0]).to_upper(), String(rc[1]).to_lower() == cur_col.to_lower(), "rim_color", rc[1], 6 if rc[1] == Data.RIM_CHROME else 7))
		list.add_child(_button("FACTORY WHEELS", "ghost", "rim_reset"))
	elif garage_tab == "repair":
		_render_repair(list, sel_car)
	else:
		for p in Data.PERM:
			var lv := Save.perm_level(p.id)
			var maxed: bool = lv >= p.max
			var cost := Data.perm_cost(p, lv)
			var card := _card()
			list.add_child(card[0])
			var top := _row(12)
			card[1].add_child(top)
			var nm := _label(String(p.name).to_upper(), 32, LINE, display_font)
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top.add_child(nm)
			var btn: Button
			if maxed:
				btn = _button("MAXED", "light", "")
				btn.disabled = true
			else:
				btn = _button("$" + Fmt.num(cost), "amber", "perm", p.id)
				btn.disabled = Save.data.cash < cost
			btn.size_flags_horizontal = Control.SIZE_SHRINK_END
			btn.add_theme_font_size_override("font_size", 26)
			top.add_child(btn)
			card[1].add_child(_wrap(p.desc, 19, MUTED))
			var pips := _row(6)
			for i in p.max:
				var r := ColorRect.new()
				r.custom_minimum_size = Vector2(30, 10)
				r.color = AMBER if i < lv else Color(1, 1, 1, 0.18)
				pips.add_child(r)
			card[1].add_child(pips)
		list.add_child(_wrap("Upgrades are fitted to your %s only. Every car is upgraded separately." % sel_car.name, 19, MUTED))
	# the new page fades in
	list.modulate.a = 0.0
	if list.is_visible_in_tree():
		list.create_tween().tween_property(list, "modulate:a", 1.0, 0.2)
	else:
		list.modulate.a = 1.0


## The repair tab: how worn the car is, what that takes off it, and a button to pay to have it fixed.
func _render_repair(list: VBoxContainer, sel_car: Dictionary) -> void:
	var wear := Save.wear(String(sel_car.id))
	var cost := Save.repair_price(sel_car)
	var wrecked := Data.is_wrecked(wear)
	var card := _card()
	list.add_child(card[0])
	var top := _row(12)
	card[1].add_child(top)
	var nm := _label(("WRECKED  100%" if wrecked else "DAMAGE  %d%%" % roundi(wear * 100.0)) if wear >= 0.004 else "NO DAMAGE", 32, LINE if wear < 0.004 else BAD, display_font)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	var bar := _bar(_fill_red if wear >= 0.35 else _fill_amber, 14)
	bar.value = wear
	card[1].add_child(bar)
	if wear < 0.004:
		card[1].add_child(_wrap("Your %s is straight and sound. Crashes dent it, crack its glass and wear it out, and it stays that way until you pay to have it fixed here." % sel_car.name, 19, MUTED))
		var none := _button("NOTHING TO REPAIR", "ghost", "")
		none.disabled = true
		card[1].add_child(none)
	else:
		var fx := Data.damage_effects(wear)
		var afford: bool = Save.data.cash >= cost
		var rb := _button(("REPAIR  $%s" % Fmt.num(cost)) if afford else _short_of("REPAIR  ", cost), "amber", "repair")
		rb.disabled = not afford
		rb.add_theme_font_size_override("font_size", 28 if afford else 22)
		if wrecked:  # (the way back onto the road comes first)
			card[1].add_child(_wrap("This car has taken all the damage it can. It cannot be driven until it is repaired%s." % ("" if Save.has_other_drivable(String(sel_car.id)) else ", and as it is the only car you have the garage takes whatever you have towards it"), 19, BAD))
			card[1].add_child(rb)
		var rows := [["TOP SPEED", fx.top], ["ACCELERATION", fx.accel], ["GRIP", fx.grip], ["BRAKES", fx.brake]]
		for r in rows:
			var rr := _row(10)
			var rl := _label(String(r[0]), 19, MUTED, mono_font)
			rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rr.add_child(rl)
			rr.add_child(_label("−%d%%" % roundi((1.0 - float(r[1])) * 100.0), 19, BAD, mono_font))
			card[1].add_child(rr)
		card[1].add_child(_wrap("It also burns %d%% more fuel. The dents and cracks you see on the car are the damage you are paying for." % roundi((float(fx.fuel) - 1.0) * 100.0), 19, MUTED))
		if not wrecked:
			card[1].add_child(rb)
	list.add_child(_wrap("Repairs fix your %s only. Every car keeps its own damage." % sel_car.name, 19, MUTED))


func _build_pick() -> void:
	var v := _screen("pick", SIGN, 1100)  # (wide: on a wide screen the three upgrades stand side by side)
	_pick["eyebrow"] = _eyebrow("Boss beaten")
	v.add_child(_pick.eyebrow)
	var pt := _label("PICK AN UPGRADE", 56, LINE, display_font)
	pt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # (so a wide font can never make the panel wider than the screen)
	v.add_child(pt)
	_pick["line"] = _wrap("", 24)
	v.add_child(_pick.line)
	_pick["list"] = BoxContainer.new()  # (one above the other on a tall screen, side by side on a wide one: see _apply_safe_area)
	_pick.list.add_theme_constant_override("separation", 14)
	v.add_child(_pick.list)


func show_pick(eyebrow: String, line: String, boons: Array) -> void:
	_pick.eyebrow.text = eyebrow.to_upper()
	_pick.line.text = line
	for ch in _pick.list.get_children():
		_pick.list.remove_child(ch)
		ch.queue_free()
	for b in boons:
		var deal: bool = b.get("deal", false)  # (a trade-off, not an upgrade: a red card)
		var rare: bool = b.get("rare", false)  # (a rare upgrade: a gold card)
		var btn := Button.new()
		var sb := _flat(RARE_BG if rare else (RED_SIGN if deal else SIGN_DEEP), 14, AMBER if rare else (Color(BAD, 0.55) if deal else Color.TRANSPARENT), 4 if rare else 3)
		sb.set_content_margin_all(18)
		var hv := sb.duplicate() as StyleBoxFlat
		hv.border_color = AMBER
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", hv)
		btn.add_theme_stylebox_override("pressed", hv)
		btn.add_theme_stylebox_override("focus", hv)
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 20
		vb.offset_top = 14
		vb.offset_right = -20
		vb.offset_bottom = -14
		var vp := get_viewport().get_visible_rect().size
		var wide := vp.x > vp.y
		vb.add_child(_label(("★ " + String(b.tag)) if rare else String(b.tag), 16, BAD if deal else AMBER, mono_font))
		var nl := _label(String(b.name).to_upper(), 36 if wide else 40, LINE, display_font)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.custom_minimum_size.x = 80
		vb.add_child(nl)
		var dl := _label(b.desc, 21, MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size.x = 80
		vb.add_child(dl)
		if b.has("after"):  # what the deal does to the run's lives and money
			var al := _label(String(b.after), 17, AMBER, mono_font)
			al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			al.custom_minimum_size.x = 80
			vb.add_child(al)
		btn.add_child(vb)
		btn.custom_minimum_size = Vector2(0, (270 if wide else 210) if (deal or rare) else (230 if wide else 164))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var id: String = b.id
		btn.pressed.connect(func() -> void: act.emit("boon", id))
		_pick.list.add_child(btn)
	show_screen("pick")


func _build_pause() -> void:
	var v := _screen("pause")
	v.add_child(_eyebrow("Hazards on"))
	v.add_child(_label("PAUSED", 84, LINE, display_font))
	var stats := _row(12)
	v.add_child(stats)
	var a := _stat("0", "Score")
	var b := _stat("0 km", "Distance")
	var c := _stat("1", "Stage")
	for s in [a, b, c]:
		stats.add_child(s[0])
	_pause["score"] = a[1]
	_pause["dist"] = b[1]
	_pause["stage"] = c[1]
	v.add_child(_button("RESUME", "amber", "resume"))
	var btns := _row(14)
	v.add_child(btns)
	btns.add_child(_button("SETTINGS", "light", "settings"))
	btns.add_child(_button("REPLAY", "light", "replay"))
	v.add_child(_button("END RUN", "ghost", "quit"))


var _knob_tex: ImageTexture
var _cam_lock := false  # set while render_cam rewrites slider ranges


func _knob() -> ImageTexture:
	if _knob_tex == null:
		var img := Image.create(40, 40, false, Image.FORMAT_RGBA8)
		for y in 40:
			for x in 40:
				var d := Vector2(x - 19.5, y - 19.5).length()
				var a := clampf(18.0 - d, 0.0, 1.0)
				var c := LINE if d < 11.0 else AMBER
				img.set_pixel(x, y, Color(c, a))
		_knob_tex = ImageTexture.create_from_image(img)
	return _knob_tex


## Shows the current camera view's settings.
func render_cam() -> void:
	var mode: String = Save.data.cam.mode
	var cfg := Save.cam(mode)
	var rng: Dictionary = Data.CAM_RANGES[mode]
	for m in Data.CAM_MODES:
		_style_tab(_set["mode_" + m] as Button, m == mode)
	var names := {"fov": "FIELD OF VIEW", "height": "HEIGHT", "dist": "DISTANCE" if mode == "chase" else "FORWARD",
		"angle": "ANGLE"}
	_cam_lock = true
	for key in ["fov", "height", "dist", "angle"]:
		var sl: HSlider = _set["s_" + key]
		sl.min_value = rng[key][0]
		sl.max_value = rng[key][1]
		sl.step = 1.0 if key == "fov" or key == "angle" else 0.05
		sl.set_value_no_signal(cfg[key])
		_set["n_" + key].text = names[key]
		var unit := "°" if key == "fov" or key == "angle" else " m"
		var fmt := "%d" if unit == "°" else "%.2f"
		_set["v_" + key].text = (fmt % cfg[key]) + unit
	_cam_lock = false


# ---------------------------------------------------------------- camera adjuster

var _cam_adjusting := false  # the camera adjuster is open: the play HUD is put away so the view shows whole
var _camadj := {}


## The camera settings are two slim bars rather than a page of the settings sheet, which covered the view being adjusted:
## along the top, which view and its field of view and angle; along the bottom, its height and distance, and reset,
## shake and done. Everything between them is the game, as it will be driven.
func _build_camadj() -> void:
	var scr := Control.new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	scr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.set_meta("sheet", true)
	scr.visible = false
	root.add_child(scr)
	screens["camadj"] = scr
	# the top bar: the three views, then field of view and angle (side by side on a wide screen, one above the other on a tall one)
	var top := _cam_bar(true)
	scr.add_child(top)
	var tb := BoxContainer.new()
	tb.add_theme_constant_override("separation", 12)
	top.add_child(tb)
	var modes := _row(8)
	modes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modes.size_flags_stretch_ratio = 0.85
	tb.add_child(modes)
	for m in Data.CAM_MODES:
		var mb := Button.new()
		mb.text = String(Data.CAM_NAMES[m]).to_upper()
		mb.add_theme_font_override("font", display_font)
		mb.add_theme_font_size_override("font_size", 24)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size.y = 54
		var id: String = m
		mb.pressed.connect(func() -> void: act.emit("cam_mode", id))
		modes.add_child(mb)
		_set["mode_" + m] = mb
	var pair_a := _row(16)
	pair_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair_a.size_flags_stretch_ratio = 1.15
	tb.add_child(pair_a)
	pair_a.add_child(_cam_slider("fov"))
	pair_a.add_child(_cam_slider("angle"))
	# the bottom bar: height and distance, then reset, shake and done
	var bottom := _cam_bar(false)
	scr.add_child(bottom)
	var bb := BoxContainer.new()
	bb.add_theme_constant_override("separation", 12)
	bottom.add_child(bb)
	var pair_b := _row(16)
	pair_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair_b.size_flags_stretch_ratio = 1.15
	bb.add_child(pair_b)
	pair_b.add_child(_cam_slider("height"))
	pair_b.add_child(_cam_slider("dist"))
	var acts := _row(8)
	acts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.size_flags_stretch_ratio = 0.85
	bb.add_child(acts)
	var reset := _button("RESET", "ghost", "cam_reset")
	reset.add_theme_font_size_override("font_size", 22)
	reset.custom_minimum_size.y = 54
	acts.add_child(reset)
	var shake := _button("SHAKE", "ghost", "toggle", "shake")
	shake.add_theme_font_size_override("font_size", 22)
	shake.custom_minimum_size.y = 54
	shake.set_meta("base", "SHAKE")
	acts.add_child(shake)
	_set["t_shake"] = shake
	var done := _button("DONE", "amber", "cam_done")
	done.add_theme_font_size_override("font_size", 26)
	done.custom_minimum_size.y = 54
	acts.add_child(done)
	# a hint under the top bar for the first few seconds, and a pill at the bottom while the bars are put away
	var hint := _cam_pill("TAP THE VIEW TO HIDE THE BARS")
	hint.anchor_top = 0.0
	hint.anchor_bottom = 0.0
	hint.grow_vertical = Control.GROW_DIRECTION_END
	hint.visible = false
	scr.add_child(hint)
	var away := _cam_pill("TAP ANYWHERE TO ADJUST")
	away.anchor_top = 1.0
	away.anchor_bottom = 1.0
	away.grow_vertical = Control.GROW_DIRECTION_BEGIN
	away.visible = false
	scr.add_child(away)
	_camadj = {"top": top, "bottom": bottom, "top_box": tb, "bottom_box": bb, "hint": hint, "away": away}


## A small dark pill with a line of text, in the middle of the screen's width; it takes no touches.
func _cam_pill(text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _flat(Color(0.035, 0.045, 0.055, 0.78), 18)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	p.add_theme_stylebox_override("panel", sb)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_label(text, 17, LINE, mono_font))
	return p


## One of the bars: the sign's green, with only the edge that faces the game rounded and outlined.
func _cam_bar(top: bool) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _flat(Color(SIGN, 0.94), 0)
	if top:
		sb.corner_radius_bottom_left = 22
		sb.corner_radius_bottom_right = 22
		sb.border_width_bottom = 3
	else:
		sb.corner_radius_top_left = 22
		sb.corner_radius_top_right = 22
		sb.border_width_top = 3
	sb.border_color = Color(LINE, 0.9)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 5 if top else -5)
	p.add_theme_stylebox_override("panel", sb)
	p.anchor_left = 0.0
	p.anchor_right = 1.0
	p.anchor_top = 0.0 if top else 1.0
	p.anchor_bottom = 0.0 if top else 1.0
	p.grow_vertical = Control.GROW_DIRECTION_END if top else Control.GROW_DIRECTION_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_STOP  # (the bars take the touches; the view between them takes none)
	return p


## A slider cell for a bar: its name and value on one line and the slider under them, so it is small enough to leave the view alone.
func _cam_slider(key: String) -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 0)
	var line := _row(6)
	var nm := _label("", 16, MUTED, mono_font)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(nm)
	var val_l := _label("", 19, LINE, mono_font)
	val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(val_l)
	cell.add_child(line)
	var sl := _make_slider(key, "cam_set", "cam_save")
	sl.custom_minimum_size.y = 42
	cell.add_child(sl)
	_set["n_" + key] = nm
	_set["s_" + key] = sl
	_set["v_" + key] = val_l
	return cell


func _layout_camadj(vp: Vector2, top: float, bottom: float) -> void:
	var portrait := vp.y > vp.x
	(_camadj.top as Control).offset_top = top
	(_camadj.bottom as Control).offset_bottom = -bottom
	(_camadj.top_box as BoxContainer).vertical = portrait
	(_camadj.bottom_box as BoxContainer).vertical = portrait
	(_camadj.away as Control).offset_bottom = -(bottom + 28.0)
	(_camadj.hint as Control).offset_top = top + (150.0 if portrait else 92.0)


var _cam_peek := false      # the bars are put away to look at the whole view
var _cam_hint_tween: Tween


## Open the adjuster over the game: the play HUD is put away so that nothing but the two bars is over the view.
func enter_cam_adjust() -> void:
	_cam_adjusting = true
	play_layer.visible = false
	_set_cam_peek(false)
	render_cam()
	show_screen("camadj")
	# (once the bars have their size) a line under the top bar saying the bars can be put away, which goes by itself
	var hint: Control = _camadj.hint
	hint.visible = true
	hint.modulate.a = 1.0
	if _cam_hint_tween:
		_cam_hint_tween.kill()
	_cam_hint_tween = create_tween()
	_cam_hint_tween.tween_interval(3.5)
	_cam_hint_tween.tween_property(hint, "modulate:a", 0.0, 0.6)
	_cam_hint_tween.tween_callback(func() -> void: hint.visible = false)


func leave_cam_adjust() -> void:
	_cam_adjusting = false
	_set_cam_peek(false)
	if _cam_hint_tween:
		_cam_hint_tween.kill()
	(_camadj.hint as Control).visible = false
	if not _editing:
		play_layer.visible = _play_on


## Put the two bars away to see the whole view, or bring them back.
func _set_cam_peek(on: bool) -> void:
	_cam_peek = on
	(_camadj.top as Control).visible = not on
	(_camadj.bottom as Control).visible = not on
	(_camadj.away as Control).visible = on
	if on:
		(_camadj.hint as Control).visible = false
	else:
		for bar in [_camadj.top, _camadj.bottom]:
			(bar as Control).modulate.a = 0.0
			(bar as Control).create_tween().tween_property(bar, "modulate:a", 1.0, 0.18)


## A tap on the view (not on a bar) puts the bars away; a tap while they are away brings them back.
func _cam_peek_input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch) or not (event as InputEventScreenTouch).pressed:
		return
	var pos := (event as InputEventScreenTouch).position
	if _cam_peek:
		_set_cam_peek(false)
		get_viewport().set_input_as_handled()
		return
	for bar in [_camadj.top, _camadj.bottom]:
		if (bar as Control).get_global_rect().has_point(pos):
			return
	_set_cam_peek(true)


func show_pause(score: String, dist: String, stage: String) -> void:
	_pause.score.text = score
	_pause.dist.text = dist
	_pause.stage.text = stage
	show_screen("pause")


func _build_over() -> void:
	var v := _screen("over", RED_SIGN)
	_over["reason"] = _eyebrow("Run over")
	v.add_child(_over.reason)
	var trow := _row(18)
	v.add_child(trow)
	trow.add_child(_label("RUN OVER", 84, LINE, display_font))
	# a new best run gets an amber badge beside the title, which springs in as the figures count up
	var badge := PanelContainer.new()
	var bsb := _flat(AMBER, 10)
	bsb.content_margin_left = 14
	bsb.content_margin_right = 14
	bsb.content_margin_top = 6
	bsb.content_margin_bottom = 6
	bsb.shadow_color = Color(AMBER, 0.45)
	bsb.shadow_size = 14
	badge.add_theme_stylebox_override("panel", bsb)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_child(_label("NEW BEST", 26, AMBER_INK, display_font))
	badge.visible = false
	trow.add_child(badge)
	_over["best_badge"] = badge
	var stats := _row(12)
	v.add_child(stats)
	var deep := RED_SIGN.darkened(0.38)   # (the tiles in the run-over sign's own red, not the green signs')
	var a := _stat("0", "Score", LINE, deep)
	var b := _stat("0 km", "Distance", LINE, deep)
	var c := _stat("0", "Bosses", LINE, deep)
	for s in [a, b, c]:
		stats.add_child(s[0])
	_over["score"] = a[1]
	_over["dist"] = b[1]
	_over["boss"] = c[1]
	var pay := _stat("+$0", "Paid out", AMBER, deep)
	v.add_child(pay[0])
	_over["cash"] = pay[1]
	_over["note"] = _wrap("", 21, MUTED)
	v.add_child(_over.note)
	_over["again"] = _button("RUN AGAIN  →", "amber", "start")
	v.add_child(_over.again)
	_over["repair"] = _button("REPAIR CAR", "red", "repair_now", "over")
	_over.repair.visible = false
	v.add_child(_over.repair)
	var btns := _row(14)
	v.add_child(btns)
	btns.add_child(_button("GARAGE", "light", "garage"))
	btns.add_child(_button("WATCH REPLAY", "light", "replay"))
	_over["btns"] = btns
	_over["menu"] = _button("MAIN MENU", "ghost", "menu")
	_over["col"] = v
	v.add_child(_over.menu)


## The run's end on a wide screen: a wider sign with MAIN MENU in the row beside GARAGE and WATCH REPLAY, so it fits the
## height without being drawn small; on a tall one, MAIN MENU on its own row underneath.
func _layout_over(land: bool) -> void:
	if not _over.has("menu"):
		return
	var menu: Button = _over.menu
	var want: Node = _over.btns if land else _over.col
	if menu.get_parent() != want:
		menu.get_parent().remove_child(menu)
		want.add_child(menu)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin: MarginContainer = screens["over"].get_child(1).get_child(0)
	margin.set_meta("max_w", 900.0 if land else 660.0)


func show_over(reason: String, score: String, dist: String, bosses: String, cash: String, note: String, best := false) -> void:
	_over.reason.text = reason.to_upper()
	var badge: Control = _over.best_badge
	badge.visible = best
	if best:
		badge.pivot_offset = badge.get_combined_minimum_size() / 2.0
		badge.scale = Vector2(0.2, 0.2)
		badge.modulate.a = 0.0
		var tw := badge.create_tween()
		tw.tween_interval(0.9)
		tw.set_parallel(true)
		tw.tween_property(badge, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(badge, "modulate:a", 1.0, 0.2)
	_over.boss.text = bosses
	# the run's figures count up as the sign comes in, the payout last (the text they end on is exactly the given one)
	_count_up(_over.score, score, 0.9, 0.15)
	_count_up(_over.dist, dist, 0.9, 0.15)
	_count_up(_over.cash, cash, 0.8, 0.55)
	_over.note.text = note
	(_over.again as Button).text = "REPAIR YOUR CAR  →" if Save.wrecked(String(Save.data.selected)) else "RUN AGAIN  →"
	_repair_button(_over.repair)
	show_screen("over")


## A label's figure counts up from nothing to `final` (a number as the game writes it: "3,125", "+$1,200", "12.4 km"),
## over `dur` seconds after `delay`, easing out; it ends on `final` exactly.
func _count_up(l: Label, final: String, dur: float, delay: float) -> void:
	var rx := RegEx.create_from_string("[0-9][0-9,]*(\\.[0-9]+)?")
	var m := rx.search(final)
	if m == null:
		l.text = final
		return
	var num_s := m.get_string()
	var target := float(num_s.replace(",", ""))
	var decimals := num_s.get_slice(".", 1).length() if num_s.contains(".") else 0
	var pre := final.substr(0, m.get_start())
	var post := final.substr(m.get_end())
	if target <= 0.0:
		l.text = final
		return
	l.text = pre + ("%.*f" % [decimals, 0.0] if decimals > 0 else "0") + post
	var tw := l.create_tween()
	tw.tween_interval(delay)
	tw.tween_method(func(x: float) -> void:
		var shown := ("%.*f" % [decimals, x]) if decimals > 0 else Fmt.num(roundi(x))
		l.text = pre + shown + post, 0.0, target, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: l.text = final)


## A car more worn than this has a repair button on the garage's front panel and at the end of a run.
const REPAIR_SHOW := 0.10
const REPAIR_RED := Color("#c23a2b")


## The repair button for the car you drive: shown when it is more than REPAIR_SHOW worn (a wreck is sent to the
## repair by the main button already), with the price on it, or what is still missing when the cash falls short.
func _repair_button(b: Button) -> void:
	var id := String(Save.data.selected)
	var wear := Save.wear(id)
	b.visible = wear > REPAIR_SHOW and not Data.is_wrecked(wear)
	if not b.visible:
		return
	var cost := Save.repair_price(Data.car_by_id(id))
	var afford := int(Save.data.cash) >= cost
	b.text = ("REPAIR CAR  ·  $%s" % Fmt.num(cost)) if afford else _short_of("REPAIR ", cost)
	b.disabled = not afford


## The car was just repaired from one of those buttons (for `cost`): the end-of-run screen says so, the buttons go.
func repaired(cost: int) -> void:
	var c := Data.car_by_id(String(Save.data.selected))
	if screens.has("over") and (screens.over as Control).visible:
		_over.note.text = "Repaired for $%s: your %s is as good as new." % [Fmt.num(cost), c.name]
	_repair_button(_over.repair)
	render_menu()



# ---------------------------------------------------------------- settings

## A slider as the menus draw it (an amber fill, a round knob), reporting every change as `action` ("key=value") and the end
## of a drag as `save_action`.
func _make_slider(key: String, action: String, save_action: String) -> HSlider:
	var sl := HSlider.new()
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.custom_minimum_size.y = 48
	var track := _flat(Color(0, 0, 0, 0.3), 6)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", _flat(AMBER, 6))
	sl.add_theme_stylebox_override("grabber_area_highlight", _flat(AMBER, 6))
	sl.add_theme_icon_override("grabber", _knob())
	sl.add_theme_icon_override("grabber_highlight", _knob())
	sl.value_changed.connect(func(val: float) -> void:
		if not _cam_lock:
			act.emit(action, "%s=%s" % [key, val]))
	sl.drag_ended.connect(func(_changed: bool) -> void: act.emit(save_action, ""))
	return sl


func _slider_row(parent: Control, key: String, action: String, save_action: String) -> void:
	var r := _row(12)
	parent.add_child(r)
	var nm := _label("", 22, LINE)
	nm.custom_minimum_size.x = 165
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_child(nm)
	var sl := _make_slider(key, action, save_action)
	r.add_child(sl)
	var val_l := _label("", 20, LINE, mono_font)
	val_l.custom_minimum_size.x = 96
	val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(val_l)
	_set["n_" + key] = nm
	_set["s_" + key] = sl
	_set["v_" + key] = val_l
	_set["r_" + key] = r


const SETTINGS_TABS := [["controls", "CONTROLS"], ["camera", "CAMERA"], ["display", "DISPLAY"], ["dev", "DEV"]]
var settings_tab := "controls"


## One option: its name and a short explanation on the left, and its current
## value on the right (tap to change it).
func _option_row(parent: Control, key: String, title: String, hint: String) -> void:
	var r := _row(14)
	parent.add_child(r)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	tv.add_child(_label(title, 24, LINE))
	if hint != "":
		var h := _wrap(hint, 17, MUTED)
		tv.add_child(h)
	r.add_child(tv)
	var b := Button.new()
	b.add_theme_font_override("font", display_font)
	b.add_theme_font_size_override("font_size", 24)
	b.custom_minimum_size = Vector2(220, 58)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := _flat(SIGN_DEEP, 12, Color(LINE, 0.25), 2)
	sb.set_content_margin_all(12)
	var sh := sb.duplicate() as StyleBoxFlat
	sh.bg_color = SIGN_DEEP.lightened(0.08)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	b.add_theme_stylebox_override("disabled", sb)
	b.add_theme_stylebox_override("focus", _flat(Color.TRANSPARENT, 12, AMBER, 3))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, AMBER)
	b.add_theme_color_override("font_disabled_color", Color(MUTED, 0.6))
	b.pressed.connect(func() -> void: act.emit("toggle", key))
	b.set_meta("row", true)
	r.add_child(b)
	_set["t_" + key] = b
	_set["r_" + key] = r


## A group heading inside a settings tab.
func _group(parent: Control, title: String) -> void:
	var sp := Control.new()
	sp.custom_minimum_size.y = 4
	parent.add_child(sp)
	var eb := _eyebrow(title)
	eb.add_theme_color_override("font_color", AMBER.lerp(LINE, 0.2))   # (a section's caption carries the accent)
	parent.add_child(eb)
	var line := ColorRect.new()
	line.color = Color(LINE, 0.09)
	line.custom_minimum_size.y = 2
	parent.add_child(line)


## A modal sheet: a sign panel with a heading, a part that scrolls and a footer that stays where it is, so the button that
## closes it is always in reach however long the page is. Returns {scr, panel, head, scroll, content, foot}; the panel is
## sized by _layout_modal.
func _modal(name: String, max_w: float) -> Dictionary:
	var scr := Control.new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	scr.mouse_filter = Control.MOUSE_FILTER_STOP
	scr.set_meta("modal", true)
	scr.set_meta("max_w", max_w)
	scr.visible = false
	var scrim := ColorRect.new()
	scrim.color = Color(0.015, 0.02, 0.03, 0.6)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scr.add_child(scrim)
	var panel := PanelContainer.new()
	var sb := _sign_style(SIGN)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	scr.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	vb.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 100000  # touch scrolling is handled in _input instead
	vb.add_child(scroll)
	var gutter := MarginContainer.new()   # (room on the right for the scroll bar: the sliders' figures ran into it)
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 16)
	scroll.add_child(gutter)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	gutter.add_child(content)
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vb.add_child(foot)
	scr.set_meta("scroll", scroll)
	scr.set_meta("pop", panel)
	scr.set_meta("foot", foot)
	root.add_child(scr)
	screens[name] = scr
	return {"scr": scr, "panel": panel, "head": head, "scroll": scroll, "content": content, "foot": foot}


## The sheet fills the height of the screen (a long page scrolls inside it) and is as wide as it may be.
func _layout_modal(scr: Control, vp: Vector2, top: float, bottom: float) -> void:
	var panel: PanelContainer = scr.get_meta("pop")
	var portrait := vp.y > vp.x
	var w := minf(vp.x - 52.0, float(scr.get_meta("max_w")))
	var gap := 26.0 if portrait else 14.0
	panel.offset_left = -w / 2.0
	panel.offset_right = w / 2.0
	panel.offset_top = gap + top
	panel.offset_bottom = -(gap + bottom)
	# a wide screen is not a tall one: the title is smaller, the title and the tabs share a line, and the footer button is slimmer
	var sb := panel.get_theme_stylebox("panel") as StyleBoxFlat
	sb.set_content_margin_all(24.0 if portrait else 16.0)
	if scr.has_meta("title"):
		(scr.get_meta("title") as Label).add_theme_font_size_override("font_size", 60 if portrait else 44)
	if scr.has_meta("head_box"):
		var hb: BoxContainer = scr.get_meta("head_box")
		hb.vertical = portrait
	var foot: Control = scr.get_meta("foot")
	for b in foot.get_children():
		if b is Button:
			(b as Button).add_theme_font_size_override("font_size", 34 if portrait else 26)
			for k in ["normal", "hover", "pressed", "disabled"]:
				var bs := (b as Button).get_theme_stylebox(k) as StyleBoxFlat
				if bs:
					bs.set_content_margin_all(16.0 if portrait else 9.0)


func _build_settings() -> void:
	var m := _modal("settings", 900.0)
	var hb := BoxContainer.new()  # (the title above the tabs on a tall screen, beside them on a wide one)
	hb.add_theme_constant_override("separation", 14)
	(m.head as VBoxContainer).add_child(hb)
	(m.scr as Control).set_meta("head_box", hb)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", 0)
	var eb := _eyebrow("Glovebox · Owner's manual")
	eb.autowrap_mode = TextServer.AUTOWRAP_OFF  # (beside the tabs on a wide screen it wrapped to two lines)
	title.add_child(eb)
	var tl := _label("SETTINGS", 60, LINE, display_font)
	title.add_child(tl)
	(m.scr as Control).set_meta("title", tl)
	hb.add_child(title)
	# tabs: one area of settings at a time. CAMERA opens the camera adjuster rather than a page of the sheet: the sheet
	# would cover the view that is being adjusted.
	var tabs := _row(8)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_SHRINK_END
	hb.add_child(tabs)
	var pages := {}
	for t in SETTINGS_TABS:
		var tb := Button.new()
		tb.text = t[1] + ("  ›" if t[0] == "camera" else "")
		tb.add_theme_font_override("font", display_font)
		tb.add_theme_font_size_override("font_size", 20)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var id: String = t[0]
		var scroll: ScrollContainer = m.scroll
		tb.pressed.connect(func() -> void:
			if id == "camera":
				act.emit("cam_adjust", "")
				return
			settings_tab = id
			scroll.scroll_vertical = 0
			render_settings())
		tabs.add_child(tb)
		_set["tab_" + id] = tb
		if id != "camera":
			var page := VBoxContainer.new()
			page.add_theme_constant_override("separation", 14)
			(m.content as VBoxContainer).add_child(page)
			pages[id] = page
			_set["page_" + id] = page

	# --- controls
	var pc: VBoxContainer = pages.controls
	_group(pc, "Steering")
	_option_row(pc, "steer_mode", "Steering method", "Stick, swipe, on-screen wheel, left/right buttons or tilting the phone.")
	_slider_row(pc, "steer_sens", "set", "save")
	_option_row(pc, "steer_feel", "Steering response", "Relaxed, Standard or Sharp: how quickly the car answers. Try Sharp if it still feels slow.")
	_option_row(pc, "assist", "Steering assist", "On: let go and the car straightens up to the road and follows its bends. Off: it keeps its heading, like a real car, so you steer it round the bends.")
	_option_row(pc, "tilt_invert", "Tilt direction", "Flip tilt steering if it feels backwards (tilt only).")
	_group(pc, "Dead zones")
	pc.add_child(_wrap("How far a control has to move before the car starts to steer: bigger ignores small wobbles, smaller answers sooner. The one you are steering with is highlighted. Defaults: tilt 0.9°, stick 3.5%, wheel 3%, swipe 0%.", 17, MUTED))
	for dz in ["dz_tilt", "dz_stick", "dz_wheel", "dz_swipe"]:
		_slider_row(pc, dz, "set", "save")
	_group(pc, "Pedals and feel")
	_slider_row(pc, "pedal_scale", "set", "save")
	_option_row(pc, "haptics", "Vibration", "Buzz on near misses and crashes, on the verge, and when the tyres reach their limit.")
	pc.add_child(_button("EDIT ON-SCREEN LAYOUT", "amber", "pedal_edit"))
	var pr := _row(12)
	pc.add_child(pr)
	for b in [_button("SWAP PEDALS", "ghost", "pedal_swap"), _button("RESET LAYOUT", "ghost", "pedal_reset")]:
		b.add_theme_font_size_override("font_size", 24)
		pr.add_child(b)
	_group(pc, "Drift tune")
	_option_row(pc, "drift_assist", "Drift assist", "With the drift tune fitted. Light (the default): slower, weaker hands under yours that only hold the slide you threw it into: swinging it over is your hand, a lift and a dab of the handbrake, and the gas is yours until the angle runs well past. Full: a driver's hands and foot ride along: they counter-steer and feather the gas to hold about 30 degrees (more with your hand into the slide), swing the car over when you steer hard the other way (or by themselves, before an arc runs into the rail), and straighten it when you lift. A slide you did not throw it into (a quick lane change, a knock) they catch. Off: no help: the wheel and the gas are all yours, and so is catching a spin.")

	# --- display and audio
	var pd: VBoxContainer = pages.display
	_group(pd, "Screen")
	_option_row(pd, "orientation", "Orientation", "Portrait or landscape.")
	_option_row(pd, "gfx", "Graphics", "Lower it if the game stutters.")
	_option_row(pd, "fps_cap", "Frame rate", "60 FPS is smooth and keeps the phone cool. Screen draws every refresh of a 90 or 120 Hz display: smoother, and the phone runs a lot hotter. 30 FPS is the coolest.")
	_option_row(pd, "units", "Speed units", "")
	_group(pd, "Rear-view mirror")
	_option_row(pd, "mirror", "Mirror", "Move it with Edit on-screen layout (Controls).")
	_slider_row(pd, "mirror_scale", "set", "save")
	_group(pd, "Audio")
	_option_row(pd, "sound", "Sound", "All of the game's sound on or off.")
	pd.add_child(_wrap("How loud each part is. Music: the theme and the boss and police chase songs. Gameplay: the engine, tyres, wind, crashes, scoring and menus.", 17, MUTED))
	_slider_row(pd, "vol_music", "set", "save")
	_slider_row(pd, "vol_sfx", "set", "save")

	# --- developer tools
	var pdev: VBoxContainer = pages.dev
	_group(pdev, "Testing")
	pdev.add_child(_wrap("For testing. Unlocks change your saved progress.", 20, MUTED))
	_option_row(pdev, "dev_lives", "Infinite lives", "")
	_option_row(pdev, "dev_fps", "FPS counter", "")
	_option_row(pdev, "dev_hitch", "Hitch log", "While you drive, says in the corner when the game stops for a moment: how long, and what it was doing. Say what it shows.")
	_option_row(pdev, "dev_hitbox", "Show hit boxes", "")
	_option_row(pdev, "dev_drift", "Drift mode", "Every run starts with the drift tune fitted: rear-drive drift setup with the drift assist, every point x%d. Takes effect at once, mid-run too." % Data.DRIFT_SCORE)
	var dev := GridContainer.new()
	dev.columns = 2
	dev.add_theme_constant_override("h_separation", 12)
	dev.add_theme_constant_override("v_separation", 12)
	pdev.add_child(dev)
	for d in [["UNLOCK ALL CARS", "cars"], ["MAX ALL UPGRADES", "upgrades"], ["+$100,000 CASH", "cash"], ["RESET PROGRESS", "reset"]]:
		var b := _button(d[0], "ghost", "dev", d[1])
		b.add_theme_font_size_override("font_size", 22)
		dev.add_child(b)
		_set["dev_" + d[1]] = b
	_set["dev_note"] = _wrap("", 20, AMBER)
	pdev.add_child(_set.dev_note)

	(m.foot as VBoxContainer).add_child(_button("DONE", "light", "settings_back"))


## Feedback line under the developer tools.
func dev_note(text: String) -> void:
	_set.dev_note.text = text
	_set.dev_reset.text = "TAP AGAIN TO RESET" if text.begins_with("Tap") else "RESET PROGRESS"


func render_settings() -> void:
	render_cam()
	_cam_lock = true
	# name, smallest, largest, step, how the value reads, what it is multiplied by to read it
	var sliders := {
		"steer_sens": ["Sensitivity", 0.4, 2.0, 0.05, "x%.2f", 1.0],
		"pedal_scale": ["Pedal size", 0.7, 1.4, 0.05, "x%.2f", 1.0],
		"mirror_scale": ["Mirror size", 0.6, 1.8, 0.05, "x%.2f", 1.0],
		"vol_music": ["Music", 0.0, 1.0, 0.05, "%.0f%%", 100.0],
		"vol_sfx": ["Gameplay", 0.0, 1.0, 0.05, "%.0f%%", 100.0],
		"dz_tilt": ["Tilt", 0.0, 6.0, 0.1, "%.1f°", 1.0],
		"dz_stick": ["Stick", 0.0, 0.3, 0.005, "%.1f%%", 100.0],
		"dz_wheel": ["Wheel", 0.0, 0.3, 0.005, "%.1f%%", 100.0],
		"dz_swipe": ["Swipe", 0.0, 0.3, 0.005, "%.1f%%", 100.0],
	}
	for key in sliders:
		var cfg: Array = sliders[key]
		var sl: HSlider = _set["s_" + key]
		sl.min_value = cfg[1]
		sl.max_value = cfg[2]
		sl.step = cfg[3]
		var val := float(Save.setting(key))
		sl.set_value_no_signal(val)
		_set["n_" + key].text = cfg[0]
		_set["v_" + key].text = String(cfg[4]) % (val * float(cfg[5]))
	_cam_lock = false
	var states := {
		"assist": "ON" if Save.data.assist else "OFF (REAL)", "haptics": "ON" if Save.setting("haptics") else "OFF",
		"shake": "ON" if Save.setting("shake") else "OFF", "sound": "ON" if Save.data.sound else "OFF",
		"units": "MPH" if Save.setting("units") == "mph" else "KM/H",
		"steer_mode": {"swipe": "SWIPE", "wheel": "WHEEL", "buttons": "BUTTONS", "tilt": "TILT", "stick": "STICK"}.get(Save.setting("steer_mode"), "SWIPE"),
		"steer_feel": SteerModel.feel(Save.setting("steer_feel")).label,
		"tilt_invert": "REVERSED" if Save.setting("tilt_invert") else "NORMAL",
		"orientation": "LANDSCAPE" if Save.setting("orientation") == "landscape" else "PORTRAIT",
		"gfx": String(Save.setting("gfx")).to_upper(),
		"fps_cap": {0: "SCREEN", 60: "60 FPS", 30: "30 FPS"}.get(int(Save.setting("fps_cap")), "SCREEN"),
		"mirror": "ON" if Save.setting("mirror") else "OFF",
		"dev_lives": "ON" if Save.setting("dev_lives") else "OFF", "dev_fps": "ON" if Save.setting("dev_fps") else "OFF",
		"dev_hitbox": "ON" if Save.setting("dev_hitbox") else "OFF", "dev_hitch": "ON" if Save.setting("dev_hitch") else "OFF",
		"dev_drift": "ON" if Save.setting("dev_drift") else "OFF",
		"drift_assist": {"full": "FULL", "light": "LIGHT", "off": "OFF"}.get(Save.setting("drift_assist"), "LIGHT"),
	}
	for key in states:
		var b: Button = _set["t_" + key]
		if b.has_meta("row"):
			b.text = "%s  ›" % states[key]
		else:
			b.text = "%s:  %s" % [b.get_meta("base"), states[key]]
	# the dead zone of the steering method in use is the one that matters
	var method: String = Save.setting("steer_mode")
	for m in ["tilt", "stick", "wheel", "swipe"]:
		(_set["r_dz_" + m] as Control).modulate = Color(1, 1, 1, 1.0 if method == m else 0.5)
	# tilt direction only matters with tilt steering
	var tilt: bool = Save.setting("steer_mode") == "tilt"
	(_set.t_tilt_invert as Button).disabled = not tilt
	(_set.r_tilt_invert as Control).modulate = Color(1, 1, 1, 1.0 if tilt else 0.45)
	if screens.has("tutset") and screens.tutset.visible:
		render_tut_settings(int(_ts.get("page", 0)))   # (the tour's buttons and sliders change the same settings)
	for t in SETTINGS_TABS:
		var on: bool = settings_tab == t[0]
		if _set.has("page_" + t[0]):
			(_set["page_" + t[0]] as Control).visible = on
		_style_tab(_set["tab_" + t[0]] as Button, on)


# ---------------------------------------------------------------- pedal layout

func layout_pedals() -> void:
	if gas == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var k := float(Save.setting("pedal_scale"))
	var mode: String = Save.setting("steer_mode")
	var gsz := Vector2(140, 262) * k
	var bsz := Vector2(210, 176) * k
	var base_y := vp.y - _bottom - 30.0
	var gas_c := Vector2(vp.x - 26 - gsz.x / 2.0, base_y - gsz.y / 2.0)
	var brake_c := Vector2(26 + bsz.x / 2.0, base_y - bsz.y / 2.0)
	if mode == "wheel" or mode == "buttons":
		# steering control takes the bottom-left corner; the brake moves above the gas
		brake_c = Vector2(vp.x - 26 - bsz.x / 2.0, base_y - gsz.y - 24.0 - bsz.y / 2.0)
	_place_pedal(gas, gsz, Save.setting("gas_pos"), gas_c, vp)
	_place_pedal(brake, bsz, Save.setting("brake_pos"), brake_c, vp)
	wheel.visible = mode == "wheel"
	arrows.visible = mode == "buttons"
	steer_bar.visible = mode == "tilt"
	steer_bar.size = SteerBar.BAR_SIZE
	# just above the speedometer block (which is 196 units tall, anchored 26 above the bottom edge)
	steer_bar.position = Vector2(vp.x / 2.0 - steer_bar.size.x / 2.0, vp.y - _bottom - 196.0 - steer_bar.size.y - 4.0)
	var wd := 250.0 * k
	_place_pedal(wheel, Vector2(wd, wd), Save.setting("wheel_pos"), Vector2(26 + wd / 2.0, base_y - wd / 2.0), vp)
	var asz := Vector2(280, 130) * k
	_place_pedal(arrows, asz, Save.setting("arrows_pos"), Vector2(26 + asz.x / 2.0, base_y - asz.y / 2.0), vp)
	# rear-view mirror: top centre, just under the HUD band
	var msz := RearMirror.BASE * float(Save.setting("mirror_scale"))
	var band := float(_top_margin.get_theme_constant("margin_top")) + (78.0 if vp.x > vp.y else 104.0)
	_place_pedal(mirror, msz, Save.setting("mirror_pos"), Vector2(vp.x / 2.0, band + msz.y / 2.0), vp)
	mirror.visible = Save.setting("mirror")
	# keep the speedometer in the gap between the steering control and the pedals
	var spd: Control = _kmh.get_parent()
	var lft := 0.0
	var rgt := vp.x
	for c in [wheel, arrows]:
		if c.visible and c.position.y + c.size.y > vp.y * 0.7 and c.position.x < vp.x / 2.0:
			lft = maxf(lft, c.position.x + c.size.x + 8.0)
	for c in [gas, brake]:
		if c.position.y + c.size.y > vp.y - 220.0 and c.position.x > vp.x / 2.0:
			rgt = minf(rgt, c.position.x - 8.0)
	var mid := (lft + rgt) / 2.0 if lft > 0.0 else vp.x / 2.0
	if vp.x > vp.y:
		# landscape: to the right, beside the gas pedal. In the middle it sat over the car itself (the chase camera puts
		# the car low and in the middle of a wide screen), and the figures hid it.
		mid = (rgt if rgt < vp.x else vp.x - 20.0) - 140.0
	spd.anchor_left = 0.0
	spd.anchor_right = 0.0
	spd.offset_left = mid - 130.0
	spd.offset_right = mid + 130.0
	steer_bar.position.x = clampf(mid - steer_bar.size.x / 2.0, 8.0, vp.x - steer_bar.size.x - 8.0)   # (the tilt bar stays over the speedometer)
	_layout_drift(vp, k, mid)


## The drift tune's controls and readouts, laid out round the others: the handbrake button and the drift counter.
## The handbrake goes in the first of a few places by the pedals (above the gas, above the brake when it stands over
## the gas, beside them towards the middle) that is clear of every other control, the speedometer, the mirror and the
## top of the screen; the editor can move it anywhere (Settings › Controls › Edit on-screen layout). It shows only with
## the tune fitted (and in the editor, to be placed).
func _layout_drift(vp: Vector2, k: float, mid: float) -> void:
	var land := vp.x > vp.y
	var hsz := Vector2(150, 150) * k
	var gap := 40.0   # (more than the two hit areas grow by together: a thumb on one is never taken for the other)
	var spd := Rect2(mid - 130.0, vp.y - _bottom - 196.0, 260.0, 170.0)
	var busy: Array[Rect2] = [spd, Rect2(gas.position, gas.size), Rect2(brake.position, brake.size)]
	for c in [wheel, arrows, mirror, steer_bar]:
		if (c as Control).visible:
			busy.append(Rect2(c.position, c.size))
	var gr := Rect2(gas.position, gas.size)
	var br := Rect2(brake.position, brake.size)
	var inward := -1.0 if gr.get_center().x > vp.x / 2.0 else 1.0   # (towards the middle of the screen from the gas)
	var col_x := minf(gr.position.x, br.position.x) if inward < 0.0 else maxf(gr.end.x, br.end.x)   # (the pedals' column, its inner edge)
	var cands: Array[Vector2] = [
		Vector2(gr.get_center().x, gr.position.y - gap - hsz.y / 2.0),                              # above the gas
		Vector2(br.get_center().x, br.position.y - gap - hsz.y / 2.0),                              # above the brake
		Vector2(gr.get_center().x + inward * (gr.size.x / 2.0 + gap + hsz.x / 2.0), gr.end.y - hsz.y / 2.0),   # beside the gas, at its foot
		Vector2(col_x + inward * (gap + hsz.x / 2.0), spd.position.y - 12.0 - hsz.y / 2.0),          # beside the pedals, over the speedometer
		Vector2(col_x + inward * (gap + hsz.x / 2.0), br.get_center().y),                           # beside the brake
	]
	var top := vp.y * 0.3
	var pick := cands[0]
	for c in cands:
		var r := Rect2(c - hsz / 2.0, hsz)
		if r.position.x < 8.0 or r.end.x > vp.x - 8.0 or r.position.y < top or r.end.y > vp.y - _bottom - 8.0:
			continue
		var clear := true
		for b in busy:
			if r.grow(12.0).intersects(b):
				clear = false
				break
		if clear:
			pick = c
			break
	_place_pedal(handbrake, hsz, Save.setting("hb_pos"), pick, vp)
	handbrake.visible = drift_on or _editing
	# the drift counter, big, where it covers neither the road ahead nor the traffic: in portrait in the sky at the top
	# right, under the HUD band (and the mirror); in landscape at the left, off the road, between the score's feed above
	# and the brake or the steering control below. Wherever it would meet a control it moves clear of it.
	var dp: Control = _dr.panel
	var dsz := Vector2(290.0, dp.get_combined_minimum_size().y)
	var band := float(_top_margin.get_theme_constant("margin_top")) + (78.0 if land else 104.0)
	var obst: Array[Rect2] = [Rect2(gas.position, gas.size), Rect2(brake.position, brake.size), spd]
	for c in [wheel, arrows, handbrake, steer_bar, mirror]:
		if (c as Control).visible:
			obst.append(Rect2(c.position, c.size))
	var pos := Vector2(vp.x - 24.0 - dsz.x, band + 10.0)
	if land:
		# under the feed (the score's multiplier, the drift tune's tag and up to four lines of points)
		pos = Vector2(24.0, band + 240.0)
	for _pass in 3:
		for o in obst:
			var r := Rect2(pos, dsz)
			if r.grow(8.0).intersects(o):
				if land:
					pos.y = o.position.y - 8.0 - dsz.y   # (up, clear of what is below it)
				else:
					pos.y = o.end.y + 12.0               # (down, under the mirror)
	if land and pos.y < band + 150.0:
		# no room on the left (a big steering wheel there): at the bottom in the middle instead, over the controls
		pos = Vector2(vp.x / 2.0 - dsz.x / 2.0, vp.y - _bottom - 22.0 - dsz.y)
		for _pass in 3:
			for o in obst:
				if Rect2(pos, dsz).grow(8.0).intersects(o):
					pos.y = o.position.y - 8.0 - dsz.y
	dp.size = dsz
	dp.position = Vector2(clampf(pos.x, 8.0, vp.x - dsz.x - 8.0), clampf(pos.y, 8.0, vp.y - dsz.y - 8.0))
	dp.visible = _dr_mode != "" and not _editing
	_gear.visible = drift_on and not _editing and (_kmh.get_parent() as Control).visible


func _place_pedal(p: Control, sz: Vector2, pos: Variant, fallback: Vector2, vp: Vector2) -> void:
	var c := fallback
	if pos is Array and pos.size() == 2:
		c = Vector2(float(pos[0]) * vp.x, float(pos[1]) * vp.y)
	p.size = sz
	p.position = (c - sz / 2.0).clamp(Vector2(4, 4), vp - sz - Vector2(4, 28))
	p.queue_redraw()


func _store_pedal(p: Control) -> void:
	var vp := get_viewport().get_visible_rect().size
	var c := p.position + p.size / 2.0
	var key: String = {gas: "gas_pos", brake: "brake_pos", wheel: "wheel_pos", arrows: "arrows_pos", mirror: "mirror_pos", handbrake: "hb_pos"}[p]
	Save.data.settings[key] = [c.x / vp.x, c.y / vp.y]


func swap_pedals() -> void:
	var vp := get_viewport().get_visible_rect().size
	var cg := gas.position + gas.size / 2.0
	var cb := brake.position + brake.size / 2.0
	Save.data.settings.gas_pos = [cb.x / vp.x, cb.y / vp.y]
	Save.data.settings.brake_pos = [cg.x / vp.x, cg.y / vp.y]
	layout_pedals()


var _pedbar: PanelContainer


## The pedal layout editor is one slim bar along the top, so the whole screen is there to put things on (the panel it was
## covered the mirror's place, which is up there).
func _build_pedal_editor() -> void:
	var scr := Control.new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	scr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.set_meta("sheet", true)
	scr.visible = false
	root.add_child(scr)
	screens["pedals"] = scr
	_pedbar = _cam_bar(true)
	scr.add_child(_pedbar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_pedbar.add_child(v)
	var hint := _label("Drag the pedals, steering control and mirror where you want them. The handbrake shows only with the drift tune.", 17, MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 200
	v.add_child(hint)
	var r := _row(8)
	v.add_child(r)
	var btns := [["DONE", "amber", "pedal_done", ""], ["SWAP", "ghost", "pedal_swap", ""], ["RESET", "ghost", "pedal_reset", ""],
		["MIRROR −", "ghost", "mirror_size", "-"], ["MIRROR +", "ghost", "mirror_size", "+"]]
	for bd in btns:
		var b := _button(bd[0], bd[1], bd[2], bd[3])
		b.add_theme_font_size_override("font_size", 22)
		b.custom_minimum_size.y = 52
		r.add_child(b)


func _layout_pedal_bar(_vp: Vector2, top: float) -> void:
	_pedbar.offset_top = top


func begin_pedal_edit() -> void:
	_editing = true
	play_layer.visible = true
	for c in play_layer.get_children():
		c.visible = c == gas or c == brake
	layout_pedals()  # shows the steering control, the mirror and the handbrake as set
	set_pedals(false, false)
	show_screen("pedals")


func end_pedal_edit() -> void:
	_editing = false
	_drag = {}
	for c in play_layer.get_children():
		c.visible = true
	_hint.modulate.a = 0.0
	_drift_lbl.visible = false
	layout_pedals()
	play_layer.visible = _play_on


# ---------------------------------------------------------------- fuel stop

func _build_refuel() -> void:
	var v := _screen("refuel", Color("#123a5c"), 640)
	_rf["eyebrow"] = _eyebrow("Fuel stop")
	v.add_child(_rf.eyebrow)
	_rf["name"] = _label("SUNSET FUEL", 64, LINE, display_font)
	_rf.name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_rf.name)
	# price board: every grade, with yours picked out
	var board := VBoxContainer.new()
	board.add_theme_constant_override("separation", 4)
	v.add_child(board)
	for g in Data.FUEL_ORDER:
		var row := _row(10)
		board.add_child(row)
		var nm := _label(String(Data.FUEL_GRADES[g].name).to_upper(), 28, LINE, display_font)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		var tag := _label("", 16, AMBER, mono_font)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tag)
		var pr := _label("$0.00 /L", 30, AMBER, mono_font)
		row.add_child(pr)
		_rf["row_" + g] = [row, tag, pr]
	# the tank, and the pump's running total
	var tr := _row(10)
	v.add_child(tr)
	tr.add_child(_label("TANK", 18, MUTED, mono_font))
	_rf["tank"] = _bar(_fill_amber, 16)
	_rf.tank.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.add_child(_rf.tank)
	_rf["tank_l"] = _label("", 20, LINE, mono_font)
	_rf.tank_l.custom_minimum_size.x = 120
	_rf.tank_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(_rf.tank_l)
	var readout := PanelContainer.new()
	var rs := _flat(Color(0, 0, 0, 0.45), 10)
	rs.set_content_margin_all(12)
	readout.add_theme_stylebox_override("panel", rs)
	v.add_child(readout)
	_rf["pump"] = _label("0.0 L      $0.00", 40, Color("#7dff9a"), mono_font)
	_rf.pump.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	readout.add_child(_rf.pump)
	_rf["funds"] = _wrap("", 20, MUTED)
	v.add_child(_rf.funds)
	_rf["note"] = _wrap("", 20, AMBER)
	v.add_child(_rf.note)
	var r1 := _row(12)
	v.add_child(r1)
	var hold := _button("HOLD TO PUMP", "light", "")
	hold.button_down.connect(func() -> void: act.emit("pump", "on"))
	hold.button_up.connect(func() -> void: act.emit("pump", "off"))
	r1.add_child(hold)
	_rf["fill"] = _button("FILL UP", "amber", "fill")
	r1.add_child(_rf.fill)
	_rf["pay"] = _button("PAY & GO", "light", "pay")
	v.add_child(_rf.pay)


func show_refuel(d: Dictionary) -> void:
	update_refuel(d)
	show_screen("refuel")


func update_refuel(d: Dictionary) -> void:
	_rf.name.text = String(d.name).to_upper()
	var rise := roundi(float(d.get("rise", 0.0)) * 100.0)  # (how much dearer the fuel is than at the stop before: said in the heading, in amber)
	_rf.eyebrow.text = "FUEL STOP · PRICES UP %d%% ON THE LAST STOP" % rise if rise > 0 else "FUEL STOP"
	_rf.eyebrow.add_theme_color_override("font_color", AMBER if rise > 0 else MUTED)
	var p: Dictionary = d.prices
	for g in Data.FUEL_ORDER:
		var row: Array = _rf["row_" + g]
		var mine: bool = g == d.grade
		(row[0] as Control).modulate = Color(1, 1, 1, 1.0 if mine else 0.4)
		(row[1] as Label).text = "YOUR CAR" if mine else ""
		(row[2] as Label).text = "$%.2f /L" % float(p[g])
		if mine and absf(float(d.price) - float(p[g])) > 0.005:
			(row[2] as Label).text = "$%.2f /L  CARD" % float(d.price)   # (the Fuel card's price)
	_rf.tank.value = clampf(float(d.fuel) / float(d.tank), 0.0, 1.0)
	_rf.tank_l.text = "%.1f / %d L" % [d.fuel, int(d.tank)]
	_rf.pump.text = "%5.1f L      $%s" % [d.litres, "%.2f" % float(d.bill)]
	_rf.funds.text = "You have $%s: $%s in the bank and $%s earned this run so far. Filling the tank costs about $%s." % [
		Fmt.num(d.total), Fmt.num(d.bank), Fmt.num(d.run), Fmt.num(ceili(float(d.to_fill)))]
	var note: String = d.msg
	if note == "" and float(d.to_fill) > float(d.total) - float(d.bill):
		note = "Not enough money for a full tank: you can pump $%s more." % Fmt.num(maxi(0, int(float(d.total) - float(d.bill))))
	_rf.note.text = note
	_rf.note.visible = note != ""   # (an empty line still took its share of the spacing)
	_rf.fill.text = "PUMPING..." if d.pumping else "FILL UP"
	_rf.pay.text = ("PAY $%s & GO" % Fmt.num(ceili(float(d.bill) - 0.0001))) if float(d.bill) > 0.0 else "LEAVE"


# ---------------------------------------------------------------- replay editor

var replay_ui: Control
var _rp := {}


func _rp_button(text: String, arg: String, kind := "ghost") -> Button:
	var b := _button(text, kind, "rp", arg)
	b.add_theme_font_size_override("font_size", 23)
	b.custom_minimum_size.y = 62
	for k in ["normal", "hover", "pressed"]:
		var sb := (b.get_theme_stylebox(k) as StyleBoxFlat).duplicate() as StyleBoxFlat
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		b.add_theme_stylebox_override(k, sb)
	return b


func _build_replay() -> void:
	replay_ui = Control.new()
	replay_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	replay_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	replay_ui.visible = false
	root.add_child(replay_ui)
	# top: title, clip time, done
	var top := MarginContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	for side in ["left", "right"]:
		top.add_theme_constant_override("margin_" + side, 22)
	top.add_theme_constant_override("margin_top", 22)
	replay_ui.add_child(top)
	_rp["top"] = top
	var tr := _row(12)
	top.add_child(tr)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.add_child(tv)
	var title := _label("REPLAY", 46, LINE, display_font)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 3)
	tv.add_child(title)
	_rp["time"] = _label("0.0 s", 22, AMBER, mono_font)
	_rp.time.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	tv.add_child(_rp.time)
	var hide := _button("HIDE UI", "ghost", "rp", "hide")
	hide.add_theme_font_size_override("font_size", 24)
	hide.size_flags_horizontal = Control.SIZE_SHRINK_END
	hide.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tr.add_child(hide)
	var done := _button("DONE", "light", "rp", "done")
	done.add_theme_font_size_override("font_size", 28)
	done.size_flags_horizontal = Control.SIZE_SHRINK_END
	done.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tr.add_child(done)
	# bottom: timeline and controls
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var ps := _flat(Color(0.03, 0.04, 0.05, 0.72), 0)
	ps.set_content_margin_all(14)
	ps.content_margin_left = 20
	ps.content_margin_right = 20
	panel.add_theme_stylebox_override("panel", ps)
	replay_ui.add_child(panel)
	_rp["panel"] = panel
	_rp["panel_style"] = ps
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	panel.add_child(pv)
	var bar := ReplayBar.new()
	bar.scrub.connect(func(f: float) -> void: act.emit("rp_scrub", str(f)))
	pv.add_child(bar)
	_rp["bar"] = bar
	# playback and the clip's ends: two rows on a tall screen, one on a wide one (the controls took half of a landscape screen)
	var ra := BoxContainer.new()
	ra.add_theme_constant_override("separation", 10)
	pv.add_child(ra)
	_rp["ra"] = ra
	var r1 := _row(8)
	r1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.size_flags_stretch_ratio = 5.0
	ra.add_child(r1)
	r1.add_child(_rp_button("<", "back"))
	_rp["play"] = _rp_button("PAUSE", "play", "amber")
	_rp.play.size_flags_stretch_ratio = 1.6
	r1.add_child(_rp.play)
	r1.add_child(_rp_button(">", "fwd"))
	_rp["speed"] = _rp_button("1x", "speed")
	r1.add_child(_rp.speed)
	_rp["cam"] = _rp_button("CHASE", "cam", "light")
	_rp.cam.size_flags_stretch_ratio = 2.0
	r1.add_child(_rp.cam)
	var r2 := _row(8)
	r2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.size_flags_stretch_ratio = 3.0
	ra.add_child(r2)
	r2.add_child(_rp_button("SET IN", "in"))
	r2.add_child(_rp_button("SET OUT", "out"))
	r2.add_child(_rp_button("RESET CLIP", "clear"))

	var r3 := _row(8)
	pv.add_child(r3)
	var kadd := _rp_button("+ KEY", "key_add", "amber")
	kadd.size_flags_stretch_ratio = 1.3
	r3.add_child(kadd)
	r3.add_child(_rp_button("− KEY", "key_del"))
	r3.add_child(_rp_button("< KEY", "key_prev"))
	r3.add_child(_rp_button("KEY >", "key_next"))
	r3.add_child(_rp_button("CLEAR", "key_clear"))
	# with the controls hidden, only this faint button stays (a tap also works)
	var show := _button("SHOW UI", "ghost", "rp", "show")
	show.add_theme_font_size_override("font_size", 20)
	show.modulate.a = 0.45
	show.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	show.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	show.offset_left = -150
	show.offset_right = -18
	show.offset_top = 18
	show.size_flags_horizontal = Control.SIZE_SHRINK_END
	replay_ui.add_child(show)
	_rp["show"] = show
	_rp["help"] = _label("Drag the view to orbit the car  ·  clip %s", 18, MUTED, mono_font)
	_rp.help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rp.help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(_rp.help)


func show_replay(on: bool) -> void:
	replay_ui.visible = on
	replay_ui_visible(true)
	if on:
		_rp.top.add_theme_constant_override("margin_top", _top_margin.get_theme_constant("margin_top"))
		(_rp.panel_style as StyleBoxFlat).content_margin_bottom = 14 + _bottom


## HIDE UI: the clip plays full screen until the next tap.
func replay_ui_visible(on: bool) -> void:
	for c in replay_ui.get_children():
		c.visible = on if c != _rp.show else not on
	if not on:
		(_rp.show as Control).offset_top = 18 + _top_margin.get_theme_constant("margin_top") - 18


## True if a touch at pos lands on the replay controls rather than the view.
func replay_ui_at(pos: Vector2) -> bool:
	for k in ["panel", "top", "show"]:
		var c: Control = _rp[k]
		if c.visible and c.get_global_rect().grow(8).has_point(pos):
			return true
	return false


func update_replay(d: Dictionary) -> void:
	(_rp.bar as ReplayBar).set_state(d.pos, d.a, d.b, d.len)
	(_rp.bar as ReplayBar).set_keys(d.keys)
	_rp.time.text = "%s  /  %s" % [d.time, d.clip]
	_rp.play.text = "PAUSE" if d.play else "PLAY"
	_rp.speed.text = d.speed
	_rp.cam.text = d.cam
	if d.nkeys == 0:
		_rp.help.text = "Drag to swing the camera, pinch to zoom, two fingers to pan. Then + KEY to keyframe the shot."
	else:
		_rp.help.text = "%d keyframe%s · move the playhead, set up the view and + KEY again · KEYFRAMES camera plays them" % [d.nkeys, "" if d.nkeys == 1 else "s"]


# ---------------------------------------------------------------- menu scrolling

var _scroll := {}            # the touch currently scrolling a menu
var _block_clicks_until := 0  # a scroll ends without pressing the button under the finger


## The scroll area under a touch on the visible menu: the garage list if the
## touch is inside it, otherwise the whole screen.
func _scroll_at(pos: Vector2) -> ScrollContainer:
	for k in screens:
		var scr: Control = screens[k]
		if scr.visible:
			if k == "garage" and (_garage.scroll as ScrollContainer).is_visible_in_tree() and (_garage.scroll as ScrollContainer).get_global_rect().has_point(pos):
				return _garage.scroll
			if scr.has_meta("scroll"):  # a modal sheet: its middle part scrolls, its heading and footer do not
				var sc: ScrollContainer = scr.get_meta("scroll")
				return sc if sc.get_global_rect().has_point(pos) else null
			if scr.has_meta("sheet"):
				return null
			return scr.get_child(1) as ScrollContainer
	return null


## True when a touch at pos must not start the swipe in from the edge that goes back (the game asks before it takes a
## touch near the left or right edge for one): a menu slider, whose knob can sit at the very edge of the screen, or the
## replay's timeline, which runs to within 20 px of both edges and is scrubbed from its ends (its whole row, margins too).
func blocks_edge(pos: Vector2) -> bool:
	if _over_slider(pos):
		return true
	if replay_ui and replay_ui.visible and _rp.has("bar"):
		var bar := _rp.bar as Control
		var r := bar.get_global_rect().grow_individual(0, 10, 0, 10)
		return bar.is_visible_in_tree() and pos.y >= r.position.y and pos.y <= r.end.y
	return false


func _over_slider(pos: Vector2) -> bool:
	for key in _set:
		var c: Variant = _set[key]
		if c is HSlider and (c as HSlider).is_visible_in_tree() and (c as HSlider).get_global_rect().grow_individual(0, 10, 0, 10).has_point(pos):
			return true
	return false


## Drag anywhere on a menu to scroll it, including over buttons. Drags that
## start on a slider move the slider instead.
func _menu_scroll(event: InputEvent) -> void:
	_swipe_event(event)
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			var sc := _scroll_at(e.position)
			if sc and not _over_slider(e.position):
				_scroll = {"i": e.index, "y": e.position.y, "start": e.position.y, "on": false, "sc": sc}
		elif not _scroll.is_empty() and e.index == _scroll.i:
			if _scroll.on:
				_block_clicks_until = Time.get_ticks_msec() + 150
			_scroll = {}
	elif event is InputEventScreenDrag and not _scroll.is_empty():
		var e := event as InputEventScreenDrag
		if e.index != _scroll.i:
			return
		if not _scroll.on and absf(e.position.y - _scroll.start) > 14.0:
			_scroll.on = true
		if _scroll.on:
			(_scroll.sc as ScrollContainer).scroll_vertical -= int(e.position.y - _scroll.y)
			get_viewport().set_input_as_handled()
		_scroll.y = e.position.y


## True just after a menu scroll, so the button under the finger is not pressed.
func clicks_blocked() -> bool:
	return not _scroll.is_empty() and _scroll.on or Time.get_ticks_msec() < _block_clicks_until


## When a finger, the mouse or a key last did anything. The HUD gets input before the game does and takes
## the drags that scroll a menu or move a pedal, so it is the one that sees all of it; the game reads this
## to tell a menu somebody is using from one nobody has touched.
var last_input_ms := 0


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventKey:
		last_input_ms = Time.get_ticks_msec()
	if _cam_adjusting:
		_cam_peek_input(event)
	if not _editing:
		_menu_scroll(event)
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			for p in [gas, brake, handbrake, wheel, arrows, mirror]:
				if (p as Control).visible and (p as Control).get_global_rect().has_point(e.position):
					_drag = {"p": p, "off": p.position - e.position, "i": e.index}
					if p is Pedal:
						p.pressed = true
					get_viewport().set_input_as_handled()
					return
		elif not _drag.is_empty() and e.index == _drag.i:
			if _drag.p is Pedal:
				_drag.p.pressed = false
			_store_pedal(_drag.p)
			_drag = {}
			act.emit("pedal_moved", "")
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and not _drag.is_empty():
		var e := event as InputEventScreenDrag
		if e.index == _drag.i:
			var vp := get_viewport().get_visible_rect().size
			var p: Control = _drag.p
			p.position = (e.position + _drag.off).clamp(Vector2(4, 4), vp - p.size - Vector2(4, 28))
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- tutorial

var _tw_card: Control        # the first launch's welcome card (over the main menu)
var _tut_card: PanelContainer   # the lesson sign at the top of the screen while the tutorial drives
var _tc := {}
var _pulse_tw: Tween
var _ts := {}                # the settings tour's sheet


## The first time the game opens: an offer of the tutorial, over the main menu.
func tut_welcome() -> void:
	if _tw_card == null:
		_tw_card = Control.new()
		_tw_card.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tw_card.mouse_filter = Control.MOUSE_FILTER_STOP
		var scrim := ColorRect.new()
		scrim.color = SCRIM
		scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tw_card.add_child(scrim)
		_solid.append(scrim)
		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tw_card.add_child(cc)
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", _sign_style(SIGN))
		panel.custom_minimum_size.x = minf(get_viewport().get_visible_rect().size.x - 70.0, 600.0)
		cc.add_child(panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 16)
		panel.add_child(v)
		v.add_child(_eyebrow("First time here?"))
		v.add_child(_label("WELCOME, DRIVER", 50, LINE, display_font))
		v.add_child(_wrap("A three-minute tutorial shows you how to drive, weave through traffic and set up your controls: the steering method, where the pedals go and the mirror.", 21, LINE))
		v.add_child(_button("START THE TUTORIAL  →", "amber", "tutorial"))
		var no := _button("SKIP · I KNOW HOW TO PLAY", "ghost", "tut_decline")
		no.add_theme_font_size_override("font_size", 22)
		v.add_child(no)
		v.add_child(_label("You can play it any time: TUTORIAL on the main menu.", 15, MUTED, mono_font))
		root.add_child(_tw_card)
	_tw_card.visible = true
	_tw_card.modulate.a = 0.0
	_tw_card.create_tween().tween_property(_tw_card, "modulate:a", 1.0, 0.25)


func tut_welcome_hide() -> void:
	if _tw_card:
		_tw_card.visible = false


func tut_welcome_up() -> bool:
	return _tw_card != null and _tw_card.visible


func _build_tut_card() -> void:
	_tut_card = PanelContainer.new()
	var sb := _sign_style(SIGN)
	sb.set_content_margin_all(18)
	sb.expand_margin_left = 0
	sb.expand_margin_right = 0
	sb.expand_margin_top = 0
	sb.expand_margin_bottom = 0
	_tut_card.add_theme_stylebox_override("panel", sb)
	_tut_card.anchor_left = 0.5
	_tut_card.anchor_right = 0.5
	_tut_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_tut_card.add_child(v)
	var top := _row(10)
	v.add_child(top)
	_tc["step"] = _eyebrow("")
	_tc.step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_tc.step)
	var skip := Button.new()
	skip.text = "SKIP TUTORIAL"
	skip.flat = true
	skip.add_theme_font_override("font", mono_font)
	skip.add_theme_font_size_override("font_size", 15)
	skip.add_theme_color_override("font_color", MUTED)
	skip.add_theme_color_override("font_hover_color", LINE)
	skip.pressed.connect(func() -> void: act.emit("tut", "skip"))
	top.add_child(skip)
	_tc["title"] = _label("", 34, LINE, display_font)
	_tc.title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_tc.title)
	_tc["text"] = _wrap("", 20, LINE)
	v.add_child(_tc.text)
	var pr := _row(10)
	v.add_child(pr)
	_tc["pr"] = pr
	_tc["bar"] = _bar(_fill_amber, 10)
	pr.add_child(_tc.bar)
	_tc["count"] = _label("", 18, AMBER, mono_font)
	pr.add_child(_tc.count)
	_tc["next"] = _button("NEXT  →", "amber", "tut", "next")
	_tc.next.add_theme_font_size_override("font_size", 24)
	v.add_child(_tc.next)
	root.add_child(_tut_card)
	root.move_child(_tut_card, play_layer.get_index() + 1)   # (over the driving controls, under every menu screen)


## The lesson sign: {step, of, title, text, goal, n, next, next_text}.
func tut_show(d: Dictionary) -> void:
	if _tut_card == null:
		_build_tut_card()
	var vp := get_viewport().get_visible_rect().size
	var w := minf(vp.x - 40.0, 640.0)
	_tut_card.offset_left = -w / 2.0
	_tut_card.offset_right = w / 2.0
	_tut_card.offset_top = 92.0 + _top_inset()
	var was: bool = _tut_card.visible and (_tc.title as Label).text == String(d.title)
	_tc.step.text = ("TUTORIAL · STEP %d OF %d" % [d.step, d.of]) if int(d.step) > 0 else "TUTORIAL · SETTINGS"
	_tc.title.text = d.title
	_tc.text.text = d.text
	var goal: int = d.goal
	_tc.pr.visible = goal > 0
	if goal > 0:
		_tween_bar(_tc.bar, float(d.n) / float(goal))
		_tc.count.text = "%d / %d" % [d.n, goal] if goal > 1 else ("DONE" if int(d.n) >= 1 else "")
	_tc.next.visible = d.next
	_tc.next.text = d.get("next_text", "NEXT  →")
	_tut_card.visible = true
	if not was:   # a new lesson: the sign drops in
		_tut_card.modulate.a = 0.0
		_tut_card.pivot_offset = Vector2(w / 2.0, 0.0)
		_tut_card.scale = Vector2(0.96, 0.96)
		var tw := _tut_card.create_tween().set_parallel(true)
		tw.tween_property(_tut_card, "modulate:a", 1.0, 0.22)
		tw.tween_property(_tut_card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func tut_hide() -> void:
	if _tut_card:
		_tut_card.visible = false


## True if a touch at `pos` lands on the lesson sign (it does not steer).
func on_tut_card(pos: Vector2) -> bool:
	return _tut_card != null and _tut_card.visible and _tut_card.get_global_rect().has_point(pos)


func _top_inset() -> float:
	return float(_top_margin.get_theme_constant("margin_top")) if _top_margin else 0.0


## Make a pedal glow and pulse, to show where it is ("gas", "brake"; "" stops it).
func tut_pulse(which: String) -> void:
	if _pulse_tw:
		_pulse_tw.kill()
	for p in [gas, brake]:
		if p:
			p.modulate = Color.WHITE
	var p: Pedal = gas if which == "gas" else (brake if which == "brake" else null)
	if p == null:
		return
	_pulse_tw = p.create_tween().set_loops()
	_pulse_tw.tween_property(p, "modulate", Color(1.7, 1.35, 0.55), 0.45).set_trans(Tween.TRANS_SINE)
	_pulse_tw.tween_property(p, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_SINE)


## The settings tour: four pages over the paused drive.
func _build_tut_settings() -> void:
	var m := _modal("tutset", 760.0)
	_ts["eyebrow"] = _eyebrow("")
	(m.head as VBoxContainer).add_child(_ts.eyebrow)
	_ts["title"] = _label("", 52, LINE, display_font)
	_ts.title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(m.head as VBoxContainer).add_child(_ts.title)
	(m.scr as Control).set_meta("title", _ts.title)
	var content: VBoxContainer = m.content
	var pages := []
	for i in 4:
		var pg := VBoxContainer.new()
		pg.add_theme_constant_override("separation", 14)
		content.add_child(pg)
		pages.append(pg)
	_ts["pages"] = pages
	# 1: the steering method
	var p0: VBoxContainer = pages[0]
	p0.add_child(_wrap("There are five ways to steer. Tap the button to switch between them, then try the one you like on the road. You can change it any time in Settings › Controls.", 20, LINE))
	for row in [["SWIPE", "Slide a finger left or right anywhere on the screen."], ["STICK", "Touch anywhere: a stick appears under your thumb; push it left or right."],
			["WHEEL", "Turn an on-screen steering wheel with your thumb."], ["BUTTONS", "Hold a left and a right arrow button."], ["TILT", "Tilt the phone like a steering wheel."]]:
		var r := _row(12)
		r.set_meta("mode", String(row[0]).to_lower())
		_ts["rows"] = _ts.get("rows", []) + [r]
		var k := _label(row[0], 20, AMBER, display_font)
		k.custom_minimum_size.x = 120
		r.add_child(k)
		var t := _wrap(row[1], 18, MUTED)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(t)
		p0.add_child(r)
	_ts["mode"] = _button("", "light", "toggle", "steer_mode")
	p0.add_child(_ts.mode)
	p0.add_child(_button("TRY IT ON THE ROAD  →", "amber", "tut", "try"))
	# 2: the pedals
	var p1: VBoxContainer = pages[1]
	p1.add_child(_wrap("The GAS and BRAKE pedals can go anywhere on the screen, so they sit right under your thumbs. Tap REARRANGE, drag each pedal (and the mirror) where you want it, then tap DONE.", 20, LINE))
	p1.add_child(_button("REARRANGE PEDALS AND MIRROR", "amber", "pedal_edit"))
	var pr := _row(12)
	p1.add_child(pr)
	for b in [_button("SWAP SIDES", "ghost", "pedal_swap"), _button("RESET", "ghost", "pedal_reset")]:
		b.add_theme_font_size_override("font_size", 24)
		pr.add_child(b)
	p1.add_child(_wrap("Pedal size: bigger is easier to hit, smaller leaves more road to see.", 18, MUTED))
	_ts["pedal"] = _tut_slider(p1, "pedal_scale", "Pedals", 0.7, 1.4)
	# 3: the mirror
	var p2: VBoxContainer = pages[2]
	p2.add_child(_wrap("The rear-view mirror at the top shows what is coming up behind you: the boss, the police, a car changing lanes. Make it bigger or smaller here, turn it off, or move it somewhere else on the screen.", 20, LINE))
	_ts["mirror"] = _button("", "light", "toggle", "mirror")
	p2.add_child(_ts.mirror)
	_ts["msize"] = _tut_slider(p2, "mirror_scale", "Size", 0.6, 1.8)
	var mv := _button("MOVE THE MIRROR", "ghost", "pedal_edit")
	mv.add_theme_font_size_override("font_size", 24)
	p2.add_child(mv)
	# 4: done
	var p3: VBoxContainer = pages[3]
	p3.add_child(_wrap("That's everything. All of these settings, and more (camera, sound, graphics), are in SETTINGS on the main menu, and behind the pause button (top right) while you drive.", 20, LINE))
	p3.add_child(_wrap("Your first run: pick a highway on the map, drive, pass cars close for points, and beat the boss at the end of each stage.", 20, MUTED))
	p3.add_child(_button("START MY FIRST RUN  →", "amber", "tut", "run"))
	var g := _button("GO TO THE GARAGE", "ghost", "tut", "garage")
	g.add_theme_font_size_override("font_size", 24)
	p3.add_child(g)
	# footer: back, next and skip
	var fr := _row(12)
	(m.foot as VBoxContainer).add_child(fr)
	_ts["prev"] = _button("←  BACK", "ghost", "tut", "prev")
	_ts["next"] = _button("NEXT  →", "light", "tut", "next")
	for b in [_ts.prev, _ts.next]:
		b.add_theme_font_size_override("font_size", 28)
		fr.add_child(b)
	var skr := CenterContainer.new()   # (not a direct child of the footer: _layout_modal sizes those up)
	(m.foot as VBoxContainer).add_child(skr)
	var sk := Button.new()
	sk.text = "SKIP THE REST OF THE TUTORIAL"
	sk.flat = true
	sk.add_theme_font_override("font", mono_font)
	sk.add_theme_font_size_override("font_size", 16)
	sk.add_theme_color_override("font_color", MUTED)
	sk.pressed.connect(func() -> void: act.emit("tut", "skip"))
	skr.add_child(sk)
	_ts["skip"] = skr


## A labelled slider for the tour (its own, apart from the settings sheet's).
func _tut_slider(parent: Control, key: String, name: String, lo: float, hi: float) -> Dictionary:
	var r := _row(12)
	parent.add_child(r)
	var nm := _label(name, 22, LINE)
	nm.custom_minimum_size.x = 110
	r.add_child(nm)
	var sl := _make_slider(key, "set", "save")
	sl.min_value = lo
	sl.max_value = hi
	sl.step = 0.05
	r.add_child(sl)
	var vl := _label("", 20, LINE, mono_font)
	vl.custom_minimum_size.x = 80
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(vl)
	return {"s": sl, "v": vl, "key": key}


## Show page `page` (0..3) of the settings tour, with the settings as they are now.
func render_tut_settings(page: int) -> void:
	if _ts.is_empty():
		_build_tut_settings()
		_apply_safe_area()   # (it is sized like the other sheets)
	_ts["page"] = page
	var titles := ["CONTROL SYSTEMS", "THE PEDALS", "THE MIRROR", "YOU'RE READY"]
	_ts.eyebrow.text = "TUTORIAL · SETTINGS %d OF 4" % (page + 1)
	_ts.title.text = titles[page]
	for i in 4:
		(_ts.pages[i] as Control).visible = i == page
	var mode := String(Save.setting("steer_mode"))
	(_ts.mode as Button).text = "STEERING:  %s  ›" % mode.to_upper()
	for r in _ts.get("rows", []):   # (the method in use stands out)
		(r as Control).modulate = Color(1, 1, 1, 1.0 if String((r as Control).get_meta("mode")) == mode else 0.5)
	(_ts.mirror as Button).text = "MIRROR:  %s  ›" % ("ON" if Save.setting("mirror") else "OFF")
	_cam_lock = true
	for sd in [_ts.pedal, _ts.msize]:
		var val := float(Save.setting(String(sd.key)))
		(sd.s as HSlider).set_value_no_signal(val)
		(sd.v as Label).text = "x%.2f" % val
	_cam_lock = false
	(_ts.prev as Button).visible = page > 0
	(_ts.next as Button).visible = page < 3
	(_ts.skip as Control).visible = page < 3


# ---------------------------------------------------------------- the drift tune's counter

## The drift counter (built once): a band like the others, an amber stripe down its left edge. Its top line says DRIFT
## (or PROXIMITY while it slides close to something, LINK and the chain's count of them just after a transition) and the
## angle; the big number is what the chain going on is worth
## (the run's score it would add, x100 and all); under it the chain's multiplier and how far it is to the next step.
## Banked, it shows the grade and what it added; lost, DRIFT LOST in red. It stands off the road (see _layout_drift).
func _build_drift_counter() -> void:
	var p := PanelContainer.new()
	var sb := _band_style(AMBER, 0.6, 10)
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 9.0
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.visible = false
	play_layer.add_child(p)
	_dr["panel"] = p
	_dr["style"] = sb
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var top := _row(8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	_dr["cap"] = _label("DRIFT", 17, MUTED, mono_font)
	_dr.cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dr.cap.clip_text = true
	top.add_child(_dr.cap)
	_dr["ang"] = _label("0°", 24, LINE, mono_font)
	_dr.ang.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dr.ang.custom_minimum_size.x = 70
	top.add_child(_dr.ang)
	_dr["pts"] = _label("0", 56, AMBER, display_font)
	_dr.pts.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_dr.pts.add_theme_constant_override("shadow_offset_y", 3)
	_dr.pts.clip_text = true
	v.add_child(_dr.pts)
	var bot := _row(8)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bot)
	var badge := PanelContainer.new()
	var bsb := _flat(AMBER, 6)
	bsb.content_margin_left = 9
	bsb.content_margin_right = 9
	badge.add_theme_stylebox_override("panel", bsb)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot.add_child(badge)
	_dr["badge"] = badge
	_dr["mult"] = _label("x1", 22, AMBER_INK, mono_font)
	badge.add_child(_dr.mult)
	_dr["bar"] = _bar(_fill_amber, 9)
	(_dr.bar as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(_dr.bar as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bot.add_child(_dr.bar)
	_dr["next"] = _label("x2", 17, MUTED, mono_font)
	_dr.next.custom_minimum_size.x = 30
	bot.add_child(_dr.next)
	_gear = _label("", 40, AMBER, display_font)
	_gear.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_gear.add_theme_constant_override("shadow_offset_y", 3)
	_gear.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gear.custom_minimum_size.x = 40
	_gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gear.visible = false
	play_layer.add_child(_gear)


## The chain going on: {pts (its worth as text), mult, fill (0 .. 1 to the next step), ang (degrees), gap (0 .. 1: how
## far into the straight that ends it), prox (sliding close to something), link (the chain's links, just after one; else 0)}.
func _update_drift(r: Dictionary) -> void:
	var p: Control = _dr.panel
	if _dr_mode != "live":
		_dr_mode = "live"
		if _tip and _tip.visible:
			drift_tip_hide()   # (drifting: the how-to has done its job, and the counter is where it stood)
		if _dr_tw:
			_dr_tw.kill()
		_dr_key = []
		p.scale = Vector2.ONE
		p.modulate.a = 1.0
		(_dr.style as StyleBoxFlat).border_color = AMBER
		_set_font_color(_dr.pts, AMBER)
		p.visible = not _editing
		var tw := p.create_tween()
		p.modulate.a = 0.0
		tw.tween_property(p, "modulate:a", 1.0, 0.12)
		_dr_tw = tw
	var link := int(r.get("link", 0))
	var key := [r.pts, r.mult, r.ang, r.prox, link]
	if key != _dr_key:
		_dr_key = key
		_dr.pts.text = r.pts
		_dr.ang.text = "%d°" % r.ang
		_dr.mult.text = "x%d" % r.mult
		_dr.next.text = "x%d" % mini(int(r.mult) + 1, DriftScore.STEPS) if int(r.mult) < DriftScore.STEPS else "MAX"
		_dr.cap.text = "PROXIMITY" if r.prox else ("LINK %d" % link if link > 0 else "DRIFT")
		_set_font_color(_dr.cap, AMBER if r.prox or link > 0 else MUTED)
	_dr.bar.value = clampf(float(r.fill), 0.0, 1.0)
	if not (_dr_tw and _dr_tw.is_running()):
		p.modulate.a = lerpf(1.0, 0.55, clampf(float(r.gap), 0.0, 1.0))   # (it dims while the car runs straight: link the next one)


## The chain's multiplier stepped up: its badge jumps.
func drift_step() -> void:
	var b: Control = _dr.badge
	b.pivot_offset = b.size / 2.0
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(1.5, 1.5), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The chain was banked: the grade word over what it added to the score, for a moment, with a punch.
func drift_banked(word: String, pts: String, deg: int, mult: int) -> void:
	var p: Control = _dr.panel
	_dr_mode = "banked"
	_dr_key = []
	_dr.cap.text = word
	_set_font_color(_dr.cap, AMBER)
	(_dr.style as StyleBoxFlat).border_color = AMBER   # (a rail kiss just before may have left it red)
	_dr.pts.text = "+" + pts
	_set_font_color(_dr.pts, LINE)
	_dr.ang.text = "%d°" % deg
	_dr.mult.text = "x%d" % mult
	_dr.next.text = ""
	_dr.bar.value = 1.0
	p.visible = not _editing
	p.modulate.a = 1.0
	_dr_out(p, 1.7)
	p.pivot_offset = Vector2(p.size.x / 2.0, p.size.y)
	var tw := p.create_tween()
	tw.tween_property(p, "scale", Vector2(1.12, 1.12), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The rail kissed in a drift (it is halved): the counter flashes red and shakes, and goes on.
func drift_kiss() -> void:
	var p: Control = _dr.panel
	if _dr_mode != "live":
		return
	var sb: StyleBoxFlat = _dr.style
	sb.border_color = TAIL
	_set_font_color(_dr.pts, TAIL)
	var tw := p.create_tween()
	var x0 := p.position.x
	for i in 4:
		tw.tween_property(p, "position:x", x0 + (8.0 if i % 2 == 0 else -8.0) * (1.0 - i * 0.2), 0.04)
	tw.tween_property(p, "position:x", x0, 0.04)
	tw.tween_interval(0.25)
	tw.tween_callback(func() -> void:
		if _dr_mode == "live":
			sb.border_color = AMBER
			_set_font_color(_dr.pts, AMBER))


## The chain was lost (a hit, a crash: DRIFT LOST; a spin: SPUN OUT), in red for a moment.
func drift_lost(word := "DRIFT LOST") -> void:
	var p: Control = _dr.panel
	if _dr_mode == "":
		return
	_dr_mode = "lost"
	_dr_key = []
	_dr.cap.text = word
	_set_font_color(_dr.cap, TAIL)
	_set_font_color(_dr.pts, Color(LINE, 0.45))
	(_dr.style as StyleBoxFlat).border_color = TAIL
	p.modulate.a = 1.0
	p.scale = Vector2.ONE
	_dr_out(p, 1.2)


## The counter goes (no chain, and nothing to show of the last one).
func _dr_end() -> void:
	if _dr_mode == "live":
		_dr_out(_dr.panel, 0.0)


func _dr_out(p: Control, hold: float) -> void:
	if _dr_tw:
		_dr_tw.kill()
	_dr_tw = p.create_tween()
	_dr_tw.tween_interval(hold)
	_dr_tw.tween_property(p, "modulate:a", 0.0, 0.35)
	_dr_tw.tween_callback(func() -> void:
		_dr_mode = ""
		p.visible = false
		(_dr.style as StyleBoxFlat).border_color = AMBER)


## The drift tune fitted or taken off: the handbrake button and the gear show or go.
func set_drift(on: bool) -> void:
	if on == drift_on:
		return
	drift_on = on
	if not on and _dr_mode != "":
		if _dr_tw:
			_dr_tw.kill()
		_dr_mode = ""
		(_dr.panel as Control).visible = false
	layout_pedals()


## The drift tune's how-to, the first time it is fitted: a sign at the top like the tutorial's (in landscape at the top
## left, off the road ahead), for a few seconds, with the handbrake button pulsing meanwhile. GOT IT puts it away; a
## finger anywhere else on it steers as it would without it (role_at).
func drift_tip(text: String) -> void:
	if _tip == null:
		_tip = PanelContainer.new()
		var sb := _sign_style(SIGN)
		sb.set_content_margin_all(16)
		sb.expand_margin_left = 0
		sb.expand_margin_right = 0
		sb.expand_margin_top = 0
		sb.expand_margin_bottom = 0
		_tip.add_theme_stylebox_override("panel", sb)
		_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 6)
		_tip.add_child(v)
		var eb := _eyebrow("Drift tune · how to drift")
		v.add_child(eb)
		var t := _wrap("", 20, LINE)
		v.add_child(t)
		_tip.set_meta("text", t)
		var ok := _button("GOT IT", "amber", "drift_tip", "")
		ok.add_theme_font_size_override("font_size", 22)
		ok.custom_minimum_size.y = 50
		v.add_child(ok)
		_tip.set_meta("ok", ok)
		root.add_child(_tip)
		root.move_child(_tip, play_layer.get_index() + 1)
	var vp := get_viewport().get_visible_rect().size
	var tall := vp.y > vp.x
	var w := minf(vp.x - 40.0, 600.0) if tall else minf(vp.x * 0.36, 480.0)
	_tip.anchor_left = 0.5 if tall else 0.0
	_tip.anchor_right = _tip.anchor_left
	_tip.offset_left = -w / 2.0 if tall else 24.0
	_tip.offset_right = _tip.offset_left + w
	_tip.offset_top = (152.0 if tall else 84.0) + _top_inset()
	_tip.offset_bottom = _tip.offset_top   # (as tall as what is in it)
	var tl := _tip.get_meta("text") as Label
	tl.custom_minimum_size.x = w - 32.0    # (so the text wraps to the card's width from the first frame)
	tl.text = text
	_tip.visible = true
	_tip.modulate.a = 0.0
	if _tip_tw:
		_tip_tw.kill()
	_tip_tw = _tip.create_tween()
	_tip_tw.tween_property(_tip, "modulate:a", 1.0, 0.25)
	_tip_tw.tween_interval(9.0)
	_tip_tw.tween_callback(drift_tip_hide)
	if _hb_tw:
		_hb_tw.kill()
	_hb_tw = handbrake.create_tween().set_loops(8)
	_hb_tw.tween_property(handbrake, "modulate", Color(1.7, 1.35, 0.55), 0.45).set_trans(Tween.TRANS_SINE)
	_hb_tw.tween_property(handbrake, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_SINE)


func drift_tip_hide() -> void:
	if _tip_tw:
		_tip_tw.kill()
	if _tip:
		_tip.visible = false
	if _hb_tw:
		_hb_tw.kill()
	handbrake.modulate = Color.WHITE
