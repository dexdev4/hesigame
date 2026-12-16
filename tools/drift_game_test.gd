extends Node
## The drift tune's game side, in the real game, no window needed (a scene, not a --script, as the game needs its
## autoloads):
##   godot --headless --path . tools/drift_game_test.tscn   (about 30 seconds to 2 minutes)
## tools/drift_test.gd tests the drift car itself (DriftModel); this tests what the game does round it:
##   - the scoring rules on their own (DriftScore): the angle and speed it takes to score, the sweet spot, points
##     flowing, the multiplier's steps, transitions keeping the chain and linking it (a wiggle of the tail is no link; a
##     link's worth by the slide's speed and angle), the rhythm it rewards (linked arcs over one long arc over separate
##     drifts; a crawl or a spin farms nothing), the proximity bonus, sliding along the rail, a rail kiss halving it, a
##     lost drift, banking with its grade;
##   - and in the game: the handbrake button (only with the tune, its own touch role, Space on the keyboard, the brake
##     pedal the footbrake), its place in every steering method in portrait and landscape (on the screen, clear of the
##     pedals, the steering control, the speedometer and the mirror) and in the pedal editor (moved, saved, reset), the
##     drift counter's place, the first-time how-to, the drift assist setting reaching the drift car, banking into the
##     score (x100) but not the money, a pass close by and a rail kiss in a drift, a hit losing the drift, where the
##     car turns (its model's own axles; its centre of mass moving at the drift car's speed along its course, frame by
##     frame, through the test driver's handbrake entries and changes of side), the drift chase camera (within its
##     bounds, smooth, the ordinary chase view when straight, following the centre of mass and not the tail swinging
##     out, a run of linked drifts an even sweep with no jolt or pumping of the field of view at the transitions, the
##     screen-shake setting), the hood view's look into a drift, the LINK on the drift counter, the test driver linking
##     arcs down the road (arcs of a second or more each way, chains of links, nothing hit), the engine's sound following the drift car's
##     drivetrain, the replay (its frames, a replayed drift's body where it was driven, and the drift's angle back as it
##     was after it), taking the tune off mid-run (Settings › Dev) and winning it from a boss (the rare card).
## The game saves as it goes; the save on disk is put back as it was when the test ends. Exits non-zero if a check fails.

const Game := preload("res://scripts/game.gd")
const MODES := ["swipe", "wheel", "buttons", "tilt", "stick"]

var _fails := 0
var _checks := 0
var _game: Node
var _had_save := false
var _save_bytes := PackedByteArray()


func check(ok: bool, what: String) -> void:
	_checks += 1
	print("  ", "ok      " if ok else "FAILED  ", what)
	if not ok:
		_fails += 1


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Where the drift car's centre of mass is on the road (x across, y along): ahead of the rear bumper (p.x, p.z) by the
## rear axle's distance (the model's) and DriftModel.cg_b, along the car.
func cg_of(p) -> Vector2:
	var d: float = _game._cg_ahead()
	return Vector2(p.x + sin(p.yaw) * d, p.z + cos(p.yaw) * d)


func _ready() -> void:
	_had_save = FileAccess.file_exists(Save.PATH)
	if _had_save:
		_save_bytes = FileAccess.get_file_as_bytes(Save.PATH)
	Save.data = Save.defaults()
	Save.data["tutorial_done"] = true
	Save.data.sound = true
	_rules()
	await _in_game()
	if _had_save:
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_buffer(_save_bytes)
		f.close()
	elif FileAccess.file_exists(Save.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("== %d checks, %d failed" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ---------------------------------------------------------------- the rules on their own

## `secs` of sliding at speed v and angle b (rad), in 1/120 s steps; returns the events seen (up: steps climbed).
func slide(ds: DriftScore, secs: float, v: float, b: float) -> Dictionary:
	var seen := {"up": 0, "flip": 0, "bank": {}}
	var n := roundi(secs * 120.0)
	for i in n:
		var ev := ds.step(1.0 / 120.0, v, b)
		if ev.up:
			seen.up += 1
		if ev.flip:
			seen.flip += 1
		if not (ev.bank as Dictionary).is_empty():
			seen.bank = ev.bank
	return seen


func _rules() -> void:
	print("== the scoring rules (DriftScore)")
	var ds := DriftScore.new()
	slide(ds, 2.0, 25.0, deg_to_rad(6.0))
	check(not ds.live() and ds.pts == 0.0, "under 10 degrees is not a drift (6 degrees at 90 km/h for 2 s: nothing)")
	slide(ds, 2.0, 8.0, deg_to_rad(40.0))
	check(not ds.live() and ds.pts == 0.0, "under 36 km/h is not a drift (40 degrees at 29 km/h: nothing)")
	var q12 := DriftScore.quality(25.0, deg_to_rad(12.0))
	var q20 := DriftScore.quality(25.0, deg_to_rad(20.0))
	var q31 := DriftScore.quality(25.0, deg_to_rad(31.0))
	var q38 := DriftScore.quality(25.0, deg_to_rad(38.0))
	var q44 := DriftScore.quality(25.0, deg_to_rad(44.0))
	var q70 := DriftScore.quality(25.0, deg_to_rad(70.0))
	check(q12 < 0.1 * q38 and q20 < 0.6 * q38, "barely sliding earns little: 12 deg %.2f, 20 deg %.2f of the 38 deg rate %.2f" % [q12 / q38, q20 / q38, q38])
	check(q31 > 0.88 * q38 and q44 > 0.88 * q38 and q31 > 1.5 * q20 and q38 > q70,
		"the sweet spot round the angles the car holds: 31 deg (the assist's) %.2f and 44 deg (the hand into the slide) %.2f of 38 deg's, 70 deg %.2f" % [q31 / q38, q44 / q38, q70 / q38])
	check(DriftScore.quality(35.0, 0.7) > DriftScore.quality(20.0, 0.7) * 1.4, "faster earns more (126 km/h %.2f, 72 km/h %.2f)" % [DriftScore.quality(35.0, 0.7), DriftScore.quality(20.0, 0.7)])
	ds = DriftScore.new()
	var ev := slide(ds, 1.0, 25.0, 0.7)
	var want := DriftScore.rate(25.0, 0.7)
	check(ds.live() and absf(ds.pts - want) < 0.5, "points flow: 1 s at 40 deg and 90 km/h is %.1f base points (rate %.1f)" % [ds.pts, want])
	ev = slide(ds, 1.6, 25.0, 0.7)
	check(ds.mult == 2 and ev.up == 1, "the multiplier steps up to x2 after about 2 s of good sliding (x%d at 2.6 s)" % ds.mult)
	var m0 := ds.mult
	var l0 := ds.links
	ev = slide(ds, 0.3, 25.0, 0.0)   # (through straight, under the gap)
	ev = slide(ds, 0.5, 25.0, -0.7)
	check(ds.live() and ds.mult >= m0 and ds.links == l0 + 1 and ev.flip == 1, "a transition keeps the chain and its multiplier, and links it (x%d, %d links)" % [ds.mult, ds.links])
	_link_rules()
	var f0 := ds.fill + float(ds.mult)
	var p0 := ds.pts
	ds.add_prox(100.0)
	check(is_equal_approx(ds.pts, p0 + 100.0 * DriftScore.PROX_K) and DriftScore.PROX_K > 1.0 and ds.fill + float(ds.mult) >= f0 + DriftScore.PROX_STEP - 0.001 and ds.prox == 1,
		"a pass close by goes into the chain, worth %.1f times as much as on the grip, and fills half a step" % DriftScore.PROX_K)
	slide(ds, 30.0, 30.0, 0.7)
	check(ds.mult == DriftScore.STEPS and ds.fill == 1.0, "the multiplier tops out at x%d" % DriftScore.STEPS)
	p0 = ds.pts
	ds.step(1.0 / 120.0, 25.0, 0.7)
	var flowed := ds.pts - p0
	p0 = ds.pts
	ds.near_rail(0.3, 1.0 / 120.0, 25.0)
	check(ds.rail > 0.5 and ds.pts > p0, "sliding 0.3 m from the rail is a proximity bonus while it lasts (%.0f%% close)" % (ds.rail * 100.0))
	ds.near_rail(2.0, 1.0 / 120.0, 25.0)
	check(ds.rail == 0.0, "2 m from it is not")
	var v0 := ds.value()
	var mm := ds.mult
	check(ds.kiss() and absf(ds.pts - p0 * 0.5) < flowed * 2.0 + 1.0 and ds.mult == mm - 1, "a light rail kiss halves the drift and takes a step off (%.0f -> %.0f, x%d -> x%d)" % [v0, ds.value(), mm, ds.mult])
	check(not ds.kiss(), "a scrape along the rail is one kiss, not one a frame")
	var lost := ds.lose()
	check(lost > 0.0 and not ds.live() and ds.pts == 0.0 and ds.mult == 1, "a hit loses the drift (%.0f base points gone)" % lost)
	ds = DriftScore.new()
	slide(ds, 3.0, 25.0, 0.7)
	var val := ds.value()
	ev = slide(ds, 0.5, 25.0, 0.0)
	check(ds.live() and (ev.bank as Dictionary).is_empty(), "half a second straight: the chain is still on (link the next one)")
	ev = slide(ds, 0.5, 25.0, 0.0)
	var bk: Dictionary = ev.bank
	check(not bk.is_empty() and not ds.live() and absf(float(bk.total) - val) < 0.01 and int(bk.mult) == 2 and int(bk.deg) == 40,
		"after %.1f s straight it banks its points times its multiplier (%.0f, x%d, %d deg, %s)" % [DriftScore.GAP, float(bk.get("total", 0)), int(bk.get("mult", 0)), int(bk.get("deg", 0)), bk.get("word", "")])
	check(DriftScore.grade(1200.0) == "LEGENDARY DRIFT" and DriftScore.grade(300.0) == "GREAT DRIFT" and DriftScore.grade(50.0) == "DRIFT", "grades by what it banks")
	ds = DriftScore.new()
	slide(ds, 2.0, 25.0, 0.7)
	ev = slide(ds, 1.0, 6.0, 0.7)
	check(not (ev.bank as Dictionary).is_empty(), "slowing under 36 km/h ends the chain and banks it")
	check(not ds.kiss() and not ds.add_prox(50.0) and ds.pts == 0.0, "with no drift going on a kiss or a pass close by does nothing to it")
	# (a spin: the car swings on past 110 degrees, round through backwards, the angle's sign turning over at the back)
	ds = DriftScore.new()
	slide(ds, 2.0, 25.0, 0.7)
	var spun := -1.0
	var sflips := 0
	for i in 240:
		var a := 0.7 + 3.0 * float(i) / 240.0   # (40 degrees on round to 212: -148 once past the back)
		var sev := ds.step(1.0 / 120.0, 20.0, wrapf(a, -PI, PI))
		if float(sev.spun) >= 0.0:
			spun = float(sev.spun)
		sflips += 1 if sev.flip else 0
	var after := ds.pts
	slide(ds, 1.0, 20.0, 1.2)
	check(spun > 0.0 and not ds.live() and sflips == 0 and after == 0.0 and ds.pts == 0.0,
		"a spin loses the drift past %d degrees (%.0f base points gone), going round backwards is not a transition, and nothing scores until the car runs straight" % [roundi(rad_to_deg(DriftScore.SPUN)), spun])
	slide(ds, 0.2, 20.0, 0.0)
	slide(ds, 1.0, 25.0, 0.7)
	check(ds.live() and ds.pts > 0.0, "once straight again a new drift scores")


## From angle b0 to b1 (rad) over `secs` at speed v, evenly: a swing from one side to the other.
func swing(ds: DriftScore, secs: float, v: float, b0: float, b1: float) -> Dictionary:
	var seen := {"up": 0, "flip": 0, "link": 0.0}
	var n := roundi(secs * 120.0)
	for i in n:
		var ev := ds.step(1.0 / 120.0, v, lerpf(b0, b1, float(i + 1) / float(n)))
		seen.flip += 1 if ev.flip else 0
		seen.link += float(ev.link)
	return seen


## What a chain driven so is worth in all (base points: what it banked and what it holds), and its links.
func weave(v: float, b: float, arcs: int, arc_t: float, swing_t: float, gap_t := 0.0) -> Vector2:
	var ds := DriftScore.new()
	var banked := 0.0
	var side := 1.0
	for k in arcs:
		var seen := slide(ds, arc_t, v, b * side)
		banked += float((seen.bank as Dictionary).get("total", 0.0))
		if k == arcs - 1:
			break
		if gap_t > 0.0:   # (straight between: separate drifts)
			seen = slide(ds, gap_t, v, 0.0)
			banked += float((seen.bank as Dictionary).get("total", 0.0))
		else:
			swing(ds, swing_t, v, b * side, -b * side)
		side = -side
	return Vector2(banked + (ds.value() if ds.live() else 0.0), ds.links)


func _link_rules() -> void:
	# a link needs both slides to be real ones: a wiggle of the tail either side of straight is no transition
	var ds := DriftScore.new()
	var b := deg_to_rad(14.0)
	var flips := 0
	for k in 20:
		flips += swing(ds, 0.3, 27.0, b, -b).flip
		b = -b
	check(flips == 0 and ds.links == 0 and ds.mult == 1, "a wiggle of the tail (14 deg either way, three times a second) links nothing (%d links, x%d)" % [ds.links, ds.mult])
	# a link is worth LINK_PTS by how fast and how wide the slide it swung out of was, and fills the meter as much
	var a31 := deg_to_rad(31.0)
	var worth := []
	for v in [27.0, 11.0]:
		ds = DriftScore.new()
		slide(ds, 1.5, v, a31)
		var f0 := ds.fill + float(ds.mult)
		var seen := swing(ds, 0.4, v, a31, -a31)
		worth.append([seen.link, ds.fill + float(ds.mult) - f0, seen.flip])
	var want := DriftScore.LINK_PTS * DriftScore.quality(27.0, a31)
	check(int(worth[0][2]) == 1 and absf(float(worth[0][0]) - want) < 0.01 and float(worth[1][0]) < 0.25 * float(worth[0][0]) and float(worth[1][1]) < 0.4 * float(worth[0][1]),
		"a link from a 31 deg slide at 97 km/h is worth %.1f base points; at 40 km/h %.1f, and fills %.0f%% as much of the meter" % [float(worth[0][0]), float(worth[1][0]), 100.0 * float(worth[1][1]) / maxf(float(worth[0][1]), 0.001)])
	# the rhythm it rewards: about 13 s of sliding at 31 degrees and 97 km/h, as five arcs linked by quick swings, as one
	# long arc, and as five separate drifts with a straight between
	var linked := weave(27.0, a31, 5, 2.4, 0.3)
	var one := weave(27.0, a31, 1, 13.2, 0.0)
	var apart := weave(27.0, a31, 5, 2.4, 0.0, 1.2)
	var crawl := weave(11.0, a31, 5, 2.4, 0.3)
	var wide := weave(27.0, deg_to_rad(38.0), 5, 2.4, 0.3)
	print("    13 s of drifting: linked %.0f (%d links), one long arc %.0f, five separate drifts %.0f; at 38 deg linked %.0f; the same linked at 40 km/h %.0f" % [linked.x, linked.y, one.x, apart.x, wide.x, crawl.x])
	check(linked.y == 4 and linked.x > one.x * 1.12 and one.x > apart.x * 2.0, "linking transitions scores best: linked arcs %.0f, one long arc %.0f, separate drifts %.0f" % [linked.x, one.x, apart.x])
	check(wide.x > linked.x, "and more angle in the sweet spot more (%.0f at 38 deg)" % wide.x)
	check(crawl.x < linked.x * 0.08, "a crawl farms nothing: the same linked arcs at 40 km/h %.0f (%.1f%%)" % [crawl.x, 100.0 * crawl.x / linked.x])


# ---------------------------------------------------------------- in the game

func rect(c: Control) -> Rect2:
	return Rect2(c.position, c.size)


## Turn the phone: the game's own setting, and the window the shape a phone's screen is (headless, the game leaves the
## window as it is).
func orient(o: String) -> void:
	Save.data.settings.orientation = o
	_game._apply_orientation()
	get_tree().root.size = Vector2i(768, 432) if o == "landscape" else Vector2i(432, 768)
	await get_tree().process_frame
	_game.hud.layout_pedals()


func _in_game() -> void:
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_game)
	await wait(0.5)
	var hud: Hud = _game.hud
	await orient("portrait")
	print("    the screen: %s" % hud.get_viewport().get_visible_rect().size)

	print("== without the drift tune")
	_game._start_run()
	await wait(0.4)
	check(_game.state == _game.S.PLAY and not _game.run.drift, "a run without the tune")
	check(not hud.handbrake.visible and not hud._gear.visible, "no handbrake button and no gear on the screen")
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	_game._input(space)
	check(_game.in_brake and not _game.in_hb, "Space is the brake, as it always was")
	space.pressed = false
	_game._input(space)
	await wait(0.3)
	check(not _game._drifting and _game.sound.gear >= 1, "the engine's sound keeps its own gearbox")
	var puff_mat := _game.dsmoke.material_override as StandardMaterial3D
	check(puff_mat.albedo_texture == null, "the tyre smoke's puff is not made in a run without the tune")

	print("== the tune fitted")
	check(not Save.setting("drift_tip"), "the how-to has not been seen yet")
	_game._drift_fit(true)
	check(puff_mat.albedo_texture != null, "fitting the tune makes it")
	check(_game.run.drift and hud.handbrake.visible and hud.drift_on, "the handbrake button shows with the tune")
	check(hud._tip != null and hud._tip.visible and Save.setting("drift_tip"), "the first time, the how-to shows (and is saved as seen)")
	await get_tree().process_frame
	await get_tree().process_frame
	var tip_r := hud._tip.get_global_rect()
	var vp := hud.get_viewport().get_visible_rect().size
	check(tip_r.position.y >= 0.0 and tip_r.end.y < vp.y * 0.6 and tip_r.position.x >= 0.0 and tip_r.end.x <= vp.x, "it stands at the top of the screen, on it (%s)" % tip_r)
	# (only its GOT IT is a button: a finger anywhere else on it steers, as it would without the sign)
	var ok_r := (hud._tip.get_meta("ok") as Control).get_global_rect()
	var on_card := Vector2(tip_r.get_center().x, tip_r.position.y + 12.0)
	check(not ok_r.has_point(on_card) and hud.role_at(on_card) == "" and hud.role_at(ok_r.get_center()) == "ui",
		"a swipe that lands on it steers; only GOT IT is a button (%s, GOT IT %s)" % [hud.role_at(on_card), hud.role_at(ok_r.get_center())])
	await orient("landscape")
	hud.drift_tip("Pull the HANDBRAKE to throw the tail out, the gas holds the angle, steer to aim. Link drifts for the multiplier.")
	await get_tree().process_frame
	await get_tree().process_frame
	var tip_l := hud._tip.get_global_rect()
	var vpl := hud.get_viewport().get_visible_rect().size
	check(tip_l.position.x >= 0.0 and tip_l.end.x < vpl.x * 0.42 and tip_l.position.y >= 0.0 and tip_l.end.y < vpl.y * 0.75 and not tip_l.intersects(hud.handbrake.get_global_rect()),
		"in landscape it stands at the top left, off the road ahead and clear of the handbrake (%s on %s)" % [tip_l, vpl])
	await orient("portrait")
	_game._on_act("drift_tip", "")
	check(not hud._tip.visible, "GOT IT puts it away")
	_game._drift_fit(false)
	_game._drift_fit(true)
	check(not hud._tip.visible, "and it does not come back")
	_game._input(space.duplicate())
	var sp_down := space.duplicate() as InputEventKey
	sp_down.pressed = true
	_game._input(sp_down)
	check(_game.in_hb and not _game.in_brake, "with the tune Space is the handbrake")
	sp_down.pressed = false
	_game._input(sp_down)
	var skey := InputEventKey.new()
	skey.physical_keycode = KEY_S
	skey.pressed = true
	_game._input(skey)
	check(_game.in_brake and not _game.in_hb, "and S (or Down) the footbrake")
	skey.pressed = false
	_game._input(skey)
	var hc := hud.handbrake.get_global_rect().get_center()
	check(hud.role_at(hc) == "handbrake", "a touch on the button is the handbrake's")
	_game.touches[77] = {"role": "handbrake"}
	_game._refresh_inputs()
	check(_game.in_hb and not _game.in_brake and hud.handbrake.pressed, "held: the handbrake, not the footbrake, and the button shows it pressed")
	_game.touches.erase(77)
	_game.touches[78] = {"role": "brake"}
	_game._refresh_inputs()
	check(_game.in_brake and not _game.in_hb, "the brake pedal is the footbrake only")
	_game.touches.clear()
	_game._refresh_inputs()

	print("== where the handbrake button and the drift counter go")
	var r := {"pts": "123,400", "mult": 3, "fill": 0.4, "ang": 38, "gap": 0.0, "prox": false}
	hud._update_drift(r)
	for o in ["portrait", "landscape"]:
		await orient(o)
		print("    %s: the screen %s" % [o, hud.get_viewport().get_visible_rect().size])
		for mode in MODES:
			Save.data.settings.steer_mode = mode
			Save.data.settings.mirror = true
			hud.layout_pedals()
			await get_tree().process_frame
			await get_tree().process_frame
			vp = hud.get_viewport().get_visible_rect().size
			var screen := Rect2(Vector2.ZERO, vp)
			var hb := rect(hud.handbrake)
			var dp := rect(hud._dr.panel)
			dp.size = (hud._dr.panel as Control).get_combined_minimum_size().max(dp.size)
			var spd := (hud._kmh.get_parent() as Control).get_global_rect()
			var others := {"gas": rect(hud.gas), "brake": rect(hud.brake), "speedometer": spd}
			for nm in ["wheel", "arrows", "mirror", "steer_bar"]:
				var c: Control = hud.get(nm)
				if c.visible:
					others[nm] = rect(c)
			var hits := []
			for nm in others:
				if hb.grow(8.0).intersects(others[nm]):
					hits.append(nm)
			var dhits := []
			others["handbrake"] = hb
			for nm in others:
				if nm != "mirror" and dp.intersects(others[nm]):
					dhits.append(nm)
			var gr := hud._gear.get_global_rect()
			check(screen.encloses(hb) and hits.is_empty() and screen.encloses(dp) and dhits.is_empty() and screen.grow(-2.0).has_point(gr.get_center()),
				"%s, %s: the handbrake %s and the counter %s on the screen, clear of the rest%s" % [o, mode, hb, dp,
				("" if hits.is_empty() else " (handbrake meets %s)" % ", ".join(hits)) + ("" if dhits.is_empty() else " (counter meets %s)" % ", ".join(dhits))])
			check(hb.size.x >= 100.0 and hb.position.y > vp.y * 0.3, "%s, %s: big enough for a thumb (%.0f px) and down where the thumbs are" % [o, mode, hb.size.x])
			print("      (%s)" % ", ".join(others.keys().map(func(k: String) -> String: return "%s %s" % [k, others[k]])))
		# the score's feed full of long lines: the counter stays clear of it
		Save.data.settings.steer_mode = "swipe"
		hud.layout_pedals()
		for i in 4:
			hud.pop_feed("DRIFT RAZOR PASS +24,500", "hot", 24500)
		await wait(0.5)
		var feed := Rect2()
		for c: Control in hud._feed.get_children():
			feed = c.get_global_rect() if feed.size == Vector2.ZERO else feed.merge(c.get_global_rect())
		var dpr := (hud._dr.panel as Control).get_global_rect()
		check(not feed.intersects(dpr), "%s: the counter %s is clear of a full feed %s" % [o, dpr, feed])
		# the banners that slide in from the right (a stage, a boss, the police) pass clear of it too
		var old_bands := hud._bands.duplicate()   # (any still going from the run's start, before the tune was fitted)
		hud.banner("I-10", "PORT HALDEN → ASHFORD · STAGE 1")
		hud.banner("STAGE 2", "THE BOSS WAITS AHEAD")
		await wait(0.4)
		var bands := Rect2()
		for b: Control in hud._bands:
			if is_instance_valid(b) and not old_bands.has(b):
				bands = b.get_global_rect() if bands.size == Vector2.ZERO else bands.merge(b.get_global_rect())
		check(bands.size != Vector2.ZERO and not bands.intersects(dpr), "%s: the counter %s is clear of two banners %s" % [o, dpr, bands])
		# (and of the handbrake button, in every steering method: a banner over it would hide it while it slides by)
		var bhits := []
		for mode in MODES:
			Save.data.settings.steer_mode = mode
			hud.layout_pedals()
			await get_tree().process_frame
			hud.banner("I-10", "PORT HALDEN → ASHFORD · STAGE 1")
			hud.banner("STAGE 2", "THE BOSS WAITS AHEAD")
			hud.banner("POLICE", "THEY ARE ON YOUR TAIL", "alert")
			await wait(0.4)
			var hbr := hud.handbrake.get_global_rect()
			for b: Control in hud._bands.duplicate():
				if is_instance_valid(b) and not old_bands.has(b):
					if b.get_global_rect().intersects(hbr):
						bhits.append("%s %s over %s" % [mode, b.get_global_rect(), hbr])
					hud._bands.erase(b)
					b.queue_free()
		Save.data.settings.steer_mode = "swipe"
		hud.layout_pedals()
		check(bhits.is_empty(), "%s: three banners at once pass clear of the handbrake in every steering method%s" % [o, "" if bhits.is_empty() else " (%s)" % "; ".join(bhits)])
		await wait(3.5)
		# the pedal editor: it shows, it moves and it is saved, RESET puts it back
		var home := hud.handbrake.position
		hud.begin_pedal_edit()
		check(hud.handbrake.visible, "%s: the pedal editor shows the handbrake to place" % o)
		hud.handbrake.position = home + Vector2(-60.0, -80.0)
		hud._store_pedal(hud.handbrake)
		hud.end_pedal_edit()
		var moved := hud.handbrake.position
		check((Save.setting("hb_pos") as Array).size() == 2 and moved.distance_to(home + Vector2(-60.0, -80.0)) < 2.0, "%s: moved, it is saved where it was put" % o)
		_game._on_act("pedal_reset", "")
		check((Save.setting("hb_pos") as Array).is_empty() and hud.handbrake.position.distance_to(home) < 2.0, "%s: RESET puts it back" % o)
	Save.data.settings.steer_mode = "swipe"
	await orient("portrait")
	hud.set_speedo_visible(false)
	check(not hud._gear.visible, "in the cockpit view (no speedometer) the gear goes too: the dashboard has its own")
	hud.set_speedo_visible(true)
	check(hud._gear.visible, "and it comes back with the speedometer")

	print("== the drift assist (Settings › Controls)")
	check(Save.setting("drift_assist") == "light", "light by default")
	_game.key_gas = true
	_game._refresh_inputs()
	for a in [["full", 1.0], ["light", 0.5], ["off", 0.0]]:
		Save.data.settings.drift_assist = a[0]
		await wait(0.25)
		check(_game._drifting and _game._drift_used == a[1], "%s: the drift car gets %.1f" % [a[0], a[1]])
	Save.data.settings.drift_assist = "light"
	_game._on_act("toggle", "drift_assist")
	var c1: String = Save.setting("drift_assist")
	_game._on_act("toggle", "drift_assist")
	var c2: String = Save.setting("drift_assist")
	_game._on_act("toggle", "drift_assist")
	check(c1 == "full" and c2 == "off" and Save.setting("drift_assist") == "light", "the button steps light, full, off and round again")
	# (a save from before light was the default: full, which every save then held, moves to light once; a choice made
	# since, or light or off, stays)
	var keep_save: Dictionary = Save.data.duplicate(true)
	var had := FileAccess.file_exists(Save.PATH)
	var was_file := FileAccess.get_file_as_string(Save.PATH) if had else ""
	var assist_moved := []
	for saved in [{"drift_assist": "full"}, {"drift_assist": "full", "drift_assist_ver": 1}, {"drift_assist": "off"}, {}]:
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_string(JSON.stringify({"cash": 5, "settings": saved}))
		f.close()
		Save.load_data()
		assist_moved.append("%s/%d" % [Save.setting("drift_assist"), int(Save.setting("drift_assist_ver"))])
	if had:
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_string(was_file)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	Save.data = keep_save
	check(assist_moved == ["light/1", "full/1", "off/1", "light/1"], "an old save on full moves to light once; full chosen since, off, or no setting stay as they are (%s)" % [assist_moved])
	_game.key_gas = false
	_game._refresh_inputs()

	print("== where the drift car turns")
	var ax: Vector2 = _game.player.model.axles()
	var prof: Array = CarModel.PROFILES[_game.player.shape_id].wheel
	check(absf(ax.x - float(prof[1])) < 0.002 and absf(ax.y - (float(prof[2]) - float(prof[1]))) < 0.002 and _game._wheelbase() == ax.y,
		"the drift car gets its model's own axles: the rear one %.3f m ahead of the rear bumper, the wheelbase %.3f m" % [ax.x, ax.y])
	var table: Dictionary = (load("res://tools/drift_test.gd") as GDScript).get_script_constant_map().AXLES
	var off_table := []
	for c in Data.CARS:
		var w: Array = CarModel.PROFILES[c.shape].wheel
		var row: Array = table.get(c.shape, [0.0, 0.0])
		if absf(float(row[0]) - float(w[1])) > 0.001 or absf(float(row[1]) - (float(w[2]) - float(w[1]))) > 0.001:
			off_table.append(c.id)
	check(off_table.is_empty(), "tools/drift_test.gd's table of the axles is every car's model's%s" % ("" if off_table.is_empty() else " (not %s)" % ", ".join(off_table)))
	var cg_d: float = _game._cg_ahead()
	check(cg_d > ax.x + 0.35 * ax.y and cg_d < ax.x + 0.65 * ax.y, "it turns about its centre of mass, %.2f m ahead of the rear bumper (between the axles)" % cg_d)
	# (what the game does to the drift car in a frame, worked by hand: the game stands still meanwhile)
	var pl = _game.player
	var keep: Array = [pl.x, pl.z, pl.yaw, pl.course, pl.yaw_rate, pl.v, _game._drifting]
	_game._drifting = true
	pl.yaw = 0.3
	pl.course = 0.6
	var cg0: Vector2 = _game._cg_of()
	_game._bend_player(0.02, true)
	var cg_moved: float = cg0.distance_to(_game._cg_of())
	check(cg_moved < 0.000001 and absf(pl.yaw - 0.28) < 0.000001 and absf(pl.course - 0.58) < 0.000001,
		"the road's bend turns the drift car's heading and course about its centre of mass (which moves %.6f m)" % cg_moved)
	# (a blow in a slide: the body the blow works on moves as a rigid body does, its middle and every point of it with the
	# centre of mass's velocity and the car's turn about it: the tail swinging out at the yaw rate times its distance)
	pl.v = 25.0
	pl.yaw_rate = 2.5
	var bod = _game._body_of(pl)
	var cgp: Vector2 = _game._cg_of()
	var v_cg: Vector2 = Vector2(sin(pl.course), cos(pl.course)) * pl.v
	var r_mid: Vector2 = bod.pos - cgp
	var r_rb: Vector2 = Vector2(pl.x, pl.z) - cgp
	var want_mid: Vector2 = v_cg + pl.yaw_rate * Vector2(r_mid.y, -r_mid.x)
	var want_rb: Vector2 = v_cg + pl.yaw_rate * Vector2(r_rb.y, -r_rb.x)
	var rb_err: float = bod.point_vel(Vector2(pl.x, pl.z)).distance_to(want_rb)
	print("    a blow at 25 m/s turning at 2.5 rad/s: the rear bumper moves %.2f m/s across the course (the centre of mass %.2f m ahead of it), off by %.5f" % [
		absf((want_rb - v_cg).length()), r_rb.length(), rb_err])
	check(bod.vel.distance_to(want_mid) < 0.0001 and rb_err < 0.0001, "a blow in a slide meets the drift car's body as a rigid body: each point at the centre of mass's velocity plus the turn about it")
	pl.x = keep[0]
	pl.z = keep[1]
	pl.yaw = keep[2]
	pl.course = keep[3]
	pl.yaw_rate = keep[4]
	pl.v = keep[5]
	_game._drifting = keep[6]

	print("== scoring in the game")
	_game.process_mode = Node.PROCESS_MODE_DISABLED   # (the game stands still while the test works its drift by hand)
	var run = _game.run
	var ds: DriftScore = run.ds
	ds.lose()
	slide(ds, 3.0, 25.0, 0.7)
	_game.player.v = 25.0
	var cash0: int = run.cash_pts
	var score0: int = run.score
	var combo0: int = run.combo
	var car: Game.Vehicle = Game.Vehicle.new()
	car.x = _game.player.x + 2.4
	car.z = _game.player.z
	var pv := ds.pts
	_game._award("pass", car, 0.2)
	check(ds.prox == 1 and ds.pts > pv + 100.0 and run.score == score0 and run.cash_pts == cash0, "a razor pass in a drift goes into the drift (+%.0f base points), not straight into the score" % (ds.pts - pv))
	check(run.combo == combo0 + 2, "and links the run's combo as a razor pass does (+2)")
	# a light rail kiss: the car slid gently into the rail on the right
	var p = _game.player
	var lives0: int = run.lives
	var lim: float = Data.RAIL - HitShape.of(p.shape_id).x_reach(p.yaw).y
	p.yaw = 0.05
	p.course = 0.06
	p.yaw_rate = 0.0
	p.x = lim + 0.05
	pv = ds.pts
	check(_game._rail_kiss(1.0, lim) and run.lives == lives0 and absf(ds.pts - pv * 0.5) < 0.01 and ds.kisses == 1, "a light kiss of the rail (%.1f m/s into it) halves the drift and costs no life" % (p.v * sin(0.06)))
	p.x = lim + 0.05
	p.course = 0.35
	p.yaw = 0.3
	check(not _game._rail_kiss(1.0, lim), "a hard one (%.1f m/s into it) is not a kiss: the rail as always" % (p.v * sin(0.35)))
	p.x = 0.0
	p.yaw = 0.0
	p.course = 0.0
	# banked
	slide(ds, 1.0, 25.0, 0.7)
	cash0 = run.cash_pts
	score0 = run.score
	combo0 = run.combo
	var stage0: int = run.stage_score
	var bk := ds.bank()
	_game._drift_bank(bk)
	var links := clampi(int(float(bk.t) / 1.2), 0, 3)
	var base := roundi(float(bk.total) * _game._mult() * float(run.mods.score))   # (the run's multiplier with the drift's links in it)
	check(run.score - score0 == base * Data.DRIFT_SCORE and run.cash_pts - cash0 == base and run.stage_score - stage0 == base,
		"banked: %d into the score (x%d), %d into the money and the stage's target (without it)" % [run.score - score0, Data.DRIFT_SCORE, run.cash_pts - cash0])
	check(run.combo == combo0 + links and links == 3, "and a link in the run's combo for every 1.2 s it lasted (%d)" % links)
	check(hud._dr_mode == "banked" and String(hud._dr.cap.text).ends_with("DRIFT") and String(hud._dr.pts.text).begins_with("+"), "the counter shows its grade (%s) and what it added (%s)" % [hud._dr.cap.text, hud._dr.pts.text])
	# a light touch of the rail with no drift going on (the car just straightened near it), in the game's own frame: a
	# scrape too, no hit and no life lost, and nothing to halve
	var inv0: float = run.invuln
	run.invuln = 0.0
	var hits0: int = run.hits
	var kisses0: int = ds.kisses
	p.yaw = 0.04
	p.course = 0.05
	p.yaw_rate = 0.0
	p.x = lim + 0.02
	_game._update_player(1.0 / 60.0)
	check(not ds.live() and run.hits == hits0 and run.lives == lives0 and ds.kisses == kisses0 and absf(p.x) <= lim + 0.01,
		"a light touch of the rail (%.1f m/s into it) with no drift going on is a scrape: no hit, no life lost" % (p.v * sin(0.05)))
	run.invuln = inv0
	p.x = 0.0
	p.yaw = 0.0
	p.course = 0.0
	# lost
	slide(ds, 2.0, 25.0, 0.7)
	score0 = run.score
	run.invuln = 0.0
	_game.process_mode = Node.PROCESS_MODE_INHERIT
	_game._hit("TEST")
	check(not ds.live() and run.score == score0 and hud._dr_mode == "lost" and hud._dr.cap.text == "DRIFT LOST", "a hit in a drift loses it: DRIFT LOST, nothing banked")
	await wait(0.2)
	# a transition in the game: the car slides 31 degrees one way, swings over to 31 the other: the chain links, and the
	# counter says so for a moment
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	run.invuln = 5.0
	p.v = 27.0
	p.x = 0.0
	var caps := {}
	for i in 300:
		var b := deg_to_rad(31.0) * (1.0 if i < 150 else (-1.0 if i >= 186 else lerpf(1.0, -1.0, float(i - 150) / 36.0)))
		p.course = 0.0
		p.yaw = -b
		_game._drift_score(1.0 / 120.0)
		if i % 6 == 0 and ds.live():
			hud._update_drift(_game._drift_hud())
			caps[String(hud._dr.cap.text)] = true
	check(ds.links == 1 and caps.has("LINK 1") and caps.has("DRIFT"), "a transition in the game links the chain, and the counter says LINK 1 for a moment (%s)" % ", ".join(caps.keys()))
	for i in 120:
		_game._drift_score(1.0 / 120.0)
	hud._update_drift(_game._drift_hud())
	check(hud._dr.cap.text == "DRIFT", "then DRIFT again")
	ds.lose()
	hud.drift_lost()
	p.yaw = 0.0
	_game.process_mode = Node.PROCESS_MODE_INHERIT
	await wait(0.2)

	print("== the drift chase camera")
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	var cfg := Save.cam("chase")
	run.drift = false
	_game._dc_yaw = 0.0
	_game._dc_yaw_v = 0.0
	_game._dc_fov = 0.0
	_game._dc_z = 0.0
	_game._dc_z_v = 0.0
	_game.shake = 0.0
	p.v = 25.0
	p.x = 0.0
	p.yaw = 0.0
	p.course = 0.0
	_game.cam_x = 0.0
	_game._update_camera(1.0 / 60.0, "chase")
	var plain: Transform3D = _game.cam.global_transform
	var plain_fov: float = _game.cam.fov
	run.drift = true
	_game.player_accel = 0.0
	_game._update_camera(1.0 / 60.0, "chase")
	check(_game.cam.global_transform.is_equal_approx(plain) and absf(_game.cam.fov - plain_fov) < 0.01, "driving straight it is the ordinary chase view")
	# into a 40 degree drift and out of it again: how far and how quickly the view turns (the car turned about its centre
	# of mass, as the drift car turns, which stays where it is; the world is drawn from the rear bumper, so the camera's
	# movement is measured on the road)
	var d0: float = _game._cg_ahead()
	var cg_z: float = p.z + d0
	var max_step := 0.0
	var max_move := 0.0
	var max_yaw := 0.0
	var max_fov := 0.0
	var prev: Transform3D = _game.cam.global_transform
	var prev_at := Vector3(prev.origin.x, prev.origin.y, p.z - prev.origin.z)
	var behind := true
	for i in 240:
		var into := i < 120
		p.course = 0.12 if into else 0.0
		p.yaw = (0.12 - 0.7) if into else 0.0
		p.x = -sin(p.yaw) * d0
		p.z = cg_z - cos(p.yaw) * d0
		_game._update_camera(1.0 / 60.0, "chase")
		var tr: Transform3D = _game.cam.global_transform
		var at := Vector3(tr.origin.x, tr.origin.y, p.z - tr.origin.z)   # (on the road)
		var y0 := atan2(-prev.basis.z.x, prev.basis.z.z)   # (the way it looks, + to the right of straight down the road)
		var y1 := atan2(-tr.basis.z.x, tr.basis.z.z)
		max_step = maxf(max_step, absf(y1 - y0))
		max_move = maxf(max_move, at.distance_to(prev_at))
		prev_at = at
		max_yaw = maxf(max_yaw, absf(y1))
		max_fov = maxf(max_fov, _game.cam.fov)
		behind = behind and tr.origin.z > 0.0 and tr.origin.y > 2.0
		prev = tr
		if i == 119:
			print("    in the drift: the view turned %.1f deg (the car's course %.1f, its nose %.1f), fov %.1f" % [rad_to_deg(y1), rad_to_deg(0.12), rad_to_deg(0.12 - 0.7), _game.cam.fov])
			var share := (y1 - (0.12 - 0.7)) / 0.7   # (0 looking where the nose points, 1 down its course)
			check(share > 0.95 and share <= 1.001, "in a drift it looks down the car's course (where its centre of mass goes), not where its nose points (%.0f%% of the way from the nose to the course)" % (share * 100.0))
	check(max_yaw <= _game.DC_YAW_MAX + 0.001, "it never turns more than %.0f deg from the road (%.1f)" % [rad_to_deg(_game.DC_YAW_MAX), rad_to_deg(max_yaw)])
	check(max_step < 0.012 and max_move < 0.25, "smoothly: at most %.2f deg and %.2f m a frame" % [rad_to_deg(max_step), max_move])
	check(max_fov <= (float(cfg.fov) + 12.0 + _game.DC_FOV) + 0.01 and max_fov > plain_fov + 1.0, "the field of view opens a little with the drift (%.1f, %.1f straight)" % [max_fov, plain_fov])
	check(behind, "always behind the car and above it")
	check(absf(_game._dc_yaw) < 0.01 and _game.cam.global_transform.origin.distance_to(plain.origin) < 0.3, "back to the ordinary view after the drift")
	# the tail swinging out round the middle of the car and back, 0.6 rad either way once a second, the centre of mass
	# running straight down the middle: the view follows the centre of mass, not the tail
	var cxs := []
	var tails := []
	for i in 120:
		p.course = 0.0
		p.yaw = 0.6 * sin(TAU * float(i) / 60.0)
		p.x = -sin(p.yaw) * d0
		p.z = cg_z - cos(p.yaw) * d0
		_game._update_camera(1.0 / 60.0, "chase")
		if i >= 30:
			cxs.append(_game.cam_x)
			tails.append(p.x)
	print("    the tail swinging %.1f m from side to side: the camera's x %.2f .. %.2f" % [tails.max() - tails.min(), cxs.min(), cxs.max()])
	check(tails.max() - tails.min() > 2.0 and cxs.max() - cxs.min() < 0.05, "the chase view follows the centre of mass, not the tail swinging out round it (it moves %.2f m)" % (cxs.max() - cxs.min()))
	# a run of linked drifts as the test driver drives them: the course weaving 0.2 rad either way every 5 s, the car
	# swung over from 31 degrees one way to 31 the other in 0.4 s as each arc turns round. The view sweeps evenly with the
	# course (no jolt as the car swings over), keeps up with it, and the field of view holds open through the swings
	var yaws := []
	var fovs := []
	var crs := []
	var yaw_acc := 0.0
	for i in 720:
		var tt := float(i) / 60.0
		p.course = 0.2 * sin(TAU * tt / 5.0)
		var ph := fposmod(tt + 1.25, 2.5)   # (the arcs turn round at the course's extremes: there the car swings over)
		var sgn := 1.0 if fposmod(tt + 1.25, 5.0) < 2.5 else -1.0
		var bb := deg_to_rad(31.0) * sgn * (clampf((ph - 0.2) / 0.4, -1.0, 1.0) if ph < 0.6 else 1.0)
		p.yaw = p.course - bb
		p.x = -sin(p.yaw) * d0
		p.z = cg_z - cos(p.yaw) * d0
		_game._update_camera(1.0 / 60.0, "chase")
		var tr: Transform3D = _game.cam.global_transform
		yaws.append(atan2(-tr.basis.z.x, tr.basis.z.z))
		fovs.append(_game.cam.fov)
		crs.append(p.course)
		if i > 120 and yaws.size() >= 3:
			yaw_acc = maxf(yaw_acc, absf(yaws[-1] - 2.0 * yaws[-2] + yaws[-3]) * 3600.0)
	var sweep: Array = yaws.slice(240)
	var fsl: Array = fovs.slice(240)
	var lag := 0
	var best := -1e9
	for k in 60:   # (how far behind the course it is: the shift that matches it best)
		var sum := 0.0
		for i in range(240, 720 - k):
			sum += float(crs[i]) * float(yaws[i + k])
		if sum > best:
			best = sum
			lag = k
	print("    linked drifts: the view sweeps %.1f .. %.1f deg (the course 11.5 either way), %.2f s behind it; at most %.2f rad/s² of turn; fov %.1f .. %.1f" % [rad_to_deg(sweep.min()), rad_to_deg(sweep.max()), lag / 60.0, yaw_acc, fsl.min(), fsl.max()])
	check(yaw_acc < 0.8 and sweep.max() > 0.16 and sweep.min() < -0.16 and lag <= 33, "a run of linked drifts is an even sweep with the course, under half a second behind it (%.2f s), with no jolt as the car swings over (%.2f rad/s² at most)" % [lag / 60.0, yaw_acc])
	check(fsl.max() - fsl.min() < 1.0 and fsl.min() > plain_fov + 3.0, "and the field of view holds open through the swings (%.1f .. %.1f)" % [fsl.min(), fsl.max()])
	p.yaw = 0.0
	p.x = 0.0
	p.z = cg_z - d0
	for i in 120:
		_game._update_camera(1.0 / 60.0, "chase")
	# the screen-shake setting
	Save.data.settings.shake = false
	_game.shake = 1.0
	_game._update_camera(1.0 / 60.0, "chase")
	var s1: Transform3D = _game.cam.global_transform
	_game._update_camera(0.0, "chase")
	check(_game.cam.global_transform.is_equal_approx(s1), "screen shake off: no shake")
	Save.data.settings.shake = true
	_game.shake = 0.0
	# the hood view looks a little into the drift
	p.course = 0.1
	p.yaw = 0.1 - 0.6
	for i in 120:
		_game._update_camera(1.0 / 60.0, "hood")
	check(_game._dc_look < -0.1 and _game._dc_look >= -_game.DC_LOOK_MAX, "the hood view looks %.1f deg to the right of the nose, into the drift (the car goes 34 deg to the right of it)" % -rad_to_deg(_game._dc_look))
	p.course = 0.0
	p.yaw = 0.0
	for i in 120:
		_game._update_camera(1.0 / 60.0, "hood")
	check(absf(_game._dc_look) < 0.01, "and straight ahead again after it")
	_game._update_camera(1.0 / 60.0, "chase")
	_game.process_mode = Node.PROCESS_MODE_INHERIT

	# (the handbrake button reaches the car: a finger held on it at speed, a player's run with no test driver, the wheel
	# turned)
	var was_at: bool = _game.autotest
	var pp = _game.player
	var was_keys := [_game.key_gas, _game.key_right]
	_game.autotest = false
	_game.run.invuln = 5.0
	_game.player.v = 25.0
	_game.key_gas = true
	_game.key_right = true
	_game.touches[77] = {"role": "handbrake"}
	_game._refresh_inputs()
	var hb_seen := false
	var hb_ang := 0.0
	for i in 40:
		await get_tree().process_frame
		if i == 25:
			_game.touches.erase(77)
			_game._refresh_inputs()
		if _game._drifting and bool(_game._drift_s.get("handbrake", false)):
			hb_seen = true
		hb_ang = maxf(hb_ang, absf(DriftModel.angle(_game.player)))
	_game.key_gas = was_keys[0]
	_game.key_right = was_keys[1]
	_game.touches.clear()
	_game._refresh_inputs()
	_game.autotest = was_at
	# (the car straight again, its drift state afresh and no drift chain going on)
	pp.yaw = pp.course
	pp.yaw_rate = 0.0
	_game._drift_s = {}
	_game.run.ds.lose()
	hud.drift_lost()
	check(hb_seen and hb_ang > deg_to_rad(10.0), "a finger on it at speed pulls the drift car's handbrake and the tail comes out (%.0f deg)" % rad_to_deg(hb_ang))

	print("== the full assist looks down the road")
	# (a player's drift at the full assist, no test driver: thrown in to the right with the handbrake from left of the
	# middle at 25 m/s, then hands off on the gas, on a clear road. The arc would carry it across into the right rail:
	# before it does, the hands swing the car over, and the next arc turns it back)
	var was_at2: bool = _game.autotest
	var was_as: String = _game._test_assist
	_game._test_assist = "full"
	_game.autotest = false
	run.invuln = 99.0
	for i in range(_game.traffic.size() - 1, -1, -1):
		var tc = _game.traffic[i]
		if tc.z > pp.z - 60.0 and tc.z < pp.z + 300.0:
			_game._retire(tc)
			_game.traffic.remove_at(i)
	pp.v = 25.0
	pp.x = -2.0
	pp.yaw = 0.0
	pp.course = 0.0
	pp.yaw_rate = 0.0
	_game.target_x = pp.x
	_game._drift_s = {}
	_game.key_gas = true
	_game.key_right = true
	_game.touches[78] = {"role": "handbrake"}
	_game._refresh_inputs()
	var cg_far := 0.0
	var rg_sides := {}
	var t_rg: float = _game.t
	var thrown_in := true
	var until_rg := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until_rg and _game.t - t_rg < 5.0:
		await get_tree().process_frame
		if thrown_in and _game.t - t_rg > 0.3:
			thrown_in = false
			_game.touches.erase(78)
			_game.key_right = false
			_game._refresh_inputs()
		var a_rg := DriftModel.angle(pp)
		if absf(a_rg) > 0.3:
			rg_sides[signf(a_rg)] = true
		cg_far = maxf(cg_far, absf(_game._cg_of().x))
	_game.key_gas = was_keys[0]
	_game.key_right = was_keys[1]
	_game.touches.clear()
	_game._refresh_inputs()
	_game.autotest = was_at2
	_game._test_assist = was_as
	pp.yaw = pp.course
	pp.yaw_rate = 0.0
	_game._drift_s = {}
	_game.run.ds.lose()
	hud.drift_lost()
	print("    thrown in towards the right rail, then hands off on the gas: the centre of mass at most %.2f m from the middle of the road (the rail at %.1f); slid both ways: %s" % [cg_far, Data.RAIL, rg_sides.size() == 2])
	check(rg_sides.size() == 2 and cg_far < 6.6, "a drift held hands off at the full assist is swung over before its arc carries the car into the rail")

	print("== the engine follows the drift car's drivetrain (the test driver drives, in drifts)")
	run.invuln = 99.0
	_game.godmode = true
	_game.autotest = true
	_game._drift_drive = true
	var frames := 0
	var same_gear := 0
	var rpm_err := 0.0
	var gears := {}
	var smoke_on := 0
	var drifted := 0
	var until := Time.get_ticks_msec() + 90000   # (it drifts only on a clear stretch: give heavy traffic time)
	# (and a clear road ahead to start with, so it gets to throw a slide and link a few: the cars within 250 m go)
	for i in range(_game.traffic.size() - 1, -1, -1):
		var c = _game.traffic[i]
		if c.z > p.z - 30.0 and c.z < p.z + 250.0:
			_game._retire(c)
			_game.traffic.remove_at(i)
	# (each frame the drift car drives: the sim's clock, its centre of mass, that point's velocity as the drift car has it,
	# its yaw rate and angle, the handbrake; and what the replay recorded)
	var seen := []
	var rec := {}
	var flips := 0       # (changes of side, past 17 degrees each way)
	var hb_in := 0       # (handbrake entries from running straight)
	var side := 0.0      # (the side of the last slide past 17 degrees; none once it has run straight for 0.6 s)
	var calm := 9.0
	var hb_was := false
	var t_was: float = _game.t
	var fast := 0        # (frames turning faster than 1.5 rad/s: it drives on till it has swung the car round hard a few times)
	var chain_links := 0   # (the most links in a chain)
	var arcs := []       # (how long each arc lasted, change of side to change of side)
	var flip_t := -1.0
	var lost := 0        # (chains lost: a hit)
	var mode_was: String = hud._dr_mode
	# (only frames recorded from here on: the last one before was recorded before the car was straightened above)
	var rec_from: float = _game.replay.frames[-1].t if not _game.replay.frames.is_empty() else -1.0
	while Time.get_ticks_msec() < until and (drifted < 60 or frames < 600 or flips < 2 or hb_in < 1 or fast < 12 or chain_links < 3):
		await get_tree().process_frame
		chain_links = maxi(chain_links, ds.links)
		if hud._dr_mode == "lost" and mode_was != "lost":
			lost += 1
		mode_was = hud._dr_mode
		if not _game.replay.frames.is_empty() and float(_game.replay.frames[-1].t) > rec_from and not rec.has(_game.replay.frames[-1].t):
			rec[_game.replay.frames[-1].t] = [p.x, p.z, p.yaw, cg_of(p)]
		if not (_game._drifting and not _game._drift_s.is_empty()):
			seen.append(null)
			t_was = _game.t
		else:
			seen.append([_game.t, cg_of(p), Vector2(sin(p.course), cos(p.course)) * p.v, p.yaw_rate, DriftModel.angle(p), bool(_game._drift_s.handbrake)])
			var ang := DriftModel.angle(p)
			calm = calm + (_game.t - t_was) if absf(ang) < 0.1 else 0.0
			var hb_now := bool(_game._drift_s.handbrake)
			if hb_now and not hb_was and absf(ang) < 0.1 and side == 0.0:
				hb_in += 1
			hb_was = hb_now
			if absf(p.yaw_rate) > 1.5:
				fast += 1
			if absf(ang) > 0.3:
				if side != 0.0 and signf(ang) != side:
					flips += 1
					if flip_t >= 0.0:
						arcs.append(_game.t - flip_t)
					flip_t = _game.t
				side = signf(ang)
			if calm > 0.6:
				side = 0.0
				flip_t = -1.0
			t_was = _game.t
			frames += 1
			var s: Dictionary = _game._drift_s
			if _game.sound.gear == int(s.gear):
				same_gear += 1
			gears[int(s.gear)] = true
			# (from the 10th frame: the first ones still carry the revs of the test's last section in the sound)
			rpm_err = maxf(rpm_err, absf(_game.sound.rpm - float(s.rpm)) / float(s.redline)) if not bool(s.limiter) and frames > 10 else rpm_err
			if _game.dsmoke.emitting:
				smoke_on += 1
			if absf(DriftModel.angle(p)) > 0.3:
				drifted += 1
	print("    %d frames, %d of them past 17 deg; gears %s; smoke on in %d" % [frames, drifted, gears.keys(), smoke_on])
	check(frames > 200 and same_gear >= frames - 3, "the sound's gear is the drivetrain's (%d of %d frames)" % [same_gear, frames])
	check(rpm_err < 0.08, "and its revs, off the limiter, within %.1f%% of the redline" % (rpm_err * 100.0))
	check(drifted > 30 and smoke_on > 20, "the driver drifts, and the tyres smoke")
	# the car turns about its centre of mass: frame by frame, that point moves at the drift car's speed along its course
	# (as a rigid body's centre of mass does), through the entries and the transitions, however fast the car turns
	var errs := []
	var e_turn := []   # (while it turns at more than 1.5 rad/s: a transition, or an entry's swing)
	var tail := []     # (how fast the rear bumper moves across the car meanwhile: the tail swinging out)
	for i in range(1, seen.size()):
		var a = seen[i - 1]
		var b = seen[i]
		if a == null or b == null or float(b[0]) - float(a[0]) <= 0.0:
			continue
		var h: float = float(b[0]) - float(a[0])
		var moved: Vector2 = (b[1] - a[1]) / h
		var want: Vector2 = (a[2] + 3.0 * b[2]) / 4.0   # (the game moves it twice a frame: at the half and the end)
		var e := moved.distance_to(want)
		errs.append(e)
		if absf(float(b[3])) > 1.5:
			e_turn.append(e)
			tail.append(absf(float(b[3])) * _game._cg_ahead())
	errs.sort()
	e_turn.sort()
	var good := errs.filter(func(e: float) -> bool: return e < 0.06).size()
	var p50: float = errs[errs.size() / 2] if not errs.is_empty() else 99.0
	print("    %d frame pairs (%d handbrake entries, %d changes of side; %d turning faster than 1.5 rad/s): the centre of mass's velocity off the drift car's by %.3f m/s (median), %.3f (worst turning); %d%% within 0.06 m/s; the tail swings out at up to %.1f m/s meanwhile" % [
		errs.size(), hb_in, flips, e_turn.size(), p50, e_turn.max() if not e_turn.is_empty() else 0.0, roundi(100.0 * good / maxf(errs.size(), 1.0)), tail.max() if not tail.is_empty() else 0.0])
	check(hb_in >= 1 and flips >= 2 and e_turn.size() >= 10, "the test driver threw it in with the handbrake and swung it from side to side (%d, %d)" % [hb_in, flips])
	arcs.sort()
	var arc_mid: float = arcs[arcs.size() / 2] if not arcs.is_empty() else 0.0
	print("    the test driver's arcs, change of side to change of side: %s s" % ", ".join(arcs.map(func(x: float) -> String: return "%.1f" % x)))
	check(chain_links >= 3 and arcs.size() >= 2 and arc_mid > 1.2 and arcs[0] > 0.8 and lost == 0,
		"it links arcs down the road like a player: %d links in a chain, the arcs %.1f s each (the middle one), no wiggles, nothing hit (%d lost)" % [chain_links, arc_mid, lost])
	check(p50 < 0.01 and good >= errs.size() * 0.97 and not e_turn.is_empty() and float(e_turn[e_turn.size() / 2]) < 0.03,
		"the car turns about its centre of mass: that point moves at the drift car's speed along its course, frame by frame, through entries and transitions (%d%% of frames within 0.06 m/s)" % roundi(100.0 * good / maxf(errs.size(), 1.0)))
	var with_d := 0
	for f in _game.replay.frames:
		if f.has("d"):
			with_d += 1
	check(with_d > 20, "the replay keeps the drift car's course, drivetrain and tyres (%d frames)" % with_d)
	var live := [p.x, p.yaw, p.course, p.yaw_rate]
	_game.autotest = false
	_game._drift_drive = false
	_game._pause()
	live = [p.x, p.yaw, p.course, p.yaw_rate]
	_game._open_replay()
	await wait(1.5)
	check(_game.state == _game.S.REPLAY and _game.sound.gear >= 1, "the replay plays")
	# a replayed drift is where it was driven: the body (its rear bumper and heading, as recorded) and so its centre of mass
	var n_rp := 0
	var rp_err := 0.0
	for f in _game.replay.frames:
		if f.has("d") and rec.has(f.t) and n_rp < 120:
			_game._replay_show(float(f.t), 0.0)
			var lv: Array = rec[f.t]
			var pm: Node3D = p.model
			rp_err = maxf(rp_err, maxf(cg_of(p).distance_to(lv[3]), maxf(absf(pm.position.x - float(lv[0])), absf(pm.rotation.y + float(lv[2])) * 4.0)))
			n_rp += 1
	check(n_rp > 20 and rp_err < 0.02, "a replayed drift's body and centre of mass are where they were driven (%d frames, %.3f m at most)" % [n_rp, rp_err])
	_game._close_replay()
	check(p.x == live[0] and p.yaw == live[1] and p.course == live[2] and p.yaw_rate == live[3], "after it the car is as it was, its drift angle too (%.1f deg)" % rad_to_deg(DriftModel.angle(p)))
	_game._resume()
	await wait(0.3)

	print("== spun round at a crawl")
	# (sliding backwards at 6 m/s: below MIN_V the drift car stops on its brakes, is turned to face down the road and
	# handed to the ordinary steering, never snapping round in a frame)
	run.invuln = 99.0
	p.v = 6.0
	p.yaw = 2.6
	p.course = 0.3
	p.yaw_rate = 1.0
	var spin_rate := 0.0
	var yaw_was: float = p.yaw
	var tt_was: float = _game.t
	var handed := -1.0
	var t_spin: float = _game.t
	var until_s := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < until_s:
		await get_tree().process_frame
		var h: float = _game.t - tt_was
		if h > 0.0:
			spin_rate = maxf(spin_rate, absf(wrapf(p.yaw - yaw_was, -PI, PI)) / h)
		yaw_was = p.yaw
		tt_was = _game.t
		if not _game._drifting:
			handed = _game.t - t_spin
			break
	print("    handed to the ordinary steering after %.2f s, facing %.1f deg off the road; the body turned at most %.1f rad/s" % [handed, rad_to_deg(p.yaw), spin_rate])
	check(handed > 0.0 and absf(p.yaw) <= 0.7 and absf(p.course) <= 0.7 and spin_rate < 6.0,
		"spun round at a crawl, the car stops and turns to face down the road before the ordinary steering takes it (at most %.1f rad/s, no snap)" % spin_rate)
	# (and drives off again, the test driver on the gas: the drift car and the ordinary steering do not take turns at
	# MIN_V, the car never getting going)
	_game.autotest = true
	_game._drift_drive = true
	var t_off: float = _game.t
	var off_in := -1.0
	var until_o := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until_o and _game.t - t_off < 10.0:
		await get_tree().process_frame
		if p.v > 10.0:
			off_in = _game.t - t_off
			break
	print("    and away again: past 10 m/s %.1f s after the hand-over" % off_in)
	check(off_in > 0.0 and off_in < 4.0, "then it drives off again (past 10 m/s in %.1f s)" % off_in)

	print("== the tune taken off, and won from a boss")
	# (a real slide going on as it is taken off: the test driver drifting, whose ordinary steering (when the tune is
	# off) points the car's course where its nose points)
	run.invuln = 99.0
	_game.autotest = true
	_game._drift_drive = true
	var until_d := Time.get_ticks_msec() + 60000   # (the test driver throws a slide only on a clear stretch: in heavy traffic that can take a while)
	while Time.get_ticks_msec() < until_d and not (_game._drifting and absf(DriftModel.angle(p)) > 0.5 and p.v > 14.0):
		await get_tree().process_frame
	var off_ang := absf(DriftModel.angle(p))
	slide(ds, 1.0, 25.0, 0.7)
	score0 = run.score
	Save.data.settings.dev_drift = true
	_game._on_act("toggle", "dev_drift")   # (on -> off: the run had it from the test, as from Settings › Dev)
	check(not run.drift and run.score > score0 and not ds.live(), "Settings › Dev › Drift mode off mid-run: a drift going on is banked, the tune is off")
	check(not hud.handbrake.visible and not hud._gear.visible, "the handbrake button and the gear go")
	# (the car slid on as the drift car, off the gas, until it was straight: its nose and its course never jump)
	var last := [p.yaw, p.course]
	var jump := 0.0
	var hand_f := 0
	for i in 240:
		await get_tree().process_frame
		jump = maxf(jump, maxf(absf(p.yaw - last[0]), absf(p.course - last[1])))
		last = [p.yaw, p.course]
		if _game._drifting:
			hand_f += 1
		elif i > 10:
			break
	_game.autotest = false
	_game._drift_drive = false
	print("    taken off at %.0f deg: handed over after %d frames, the most the nose or the course moved in a frame %.2f deg" % [rad_to_deg(off_ang), hand_f, rad_to_deg(jump)])
	check(off_ang > deg_to_rad(15.0) and jump < deg_to_rad(3.0), "taken off mid-slide, the car straightens before the ordinary steering takes it: no jump of its nose or course (%.2f deg a frame at most)" % rad_to_deg(jump))
	await wait(0.3)
	check(not _game._drifting, "the car is driven as ever")
	_game._apply_boon("drift")
	check(run.drift and hud.handbrake.visible and not hud._tip.visible, "the rare card fits it again (the how-to was seen already)")
	_game._pause()
	_game._on_act("quit", "")
	_game.godmode = false
