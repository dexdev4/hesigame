class_name DriftScore
extends RefCounted
## The drift tune's scoring: one drift chain at a time, kept apart from the game so its rules can be tested alone
## (tools/drift_game_test.gd).
##
## While the car slides past ANGLE_MIN at more than SPEED_MIN, points flow into the chain (`pts`, base points): more the
## faster it goes and the wider the angle, most in a sweet spot from about 30 to 45 degrees (rate()): the assist holds
## about 31 and the hand into the slide takes it to about 44. Slides linked by less than GAP of running straight are one
## chain. A change of side in it (a transition) is a link once both slides are real ones: the slide it swings out of
## reached LINK_MIN, and the one it swings into reaches it too (a wiggle of the tail is not a transition). A link is
## worth LINK_PTS, by how fast and how wide the slide it swung out of was (as a second of that sliding is), so a chain of
## linked arcs scores more than the same sliding in one long arc, and far more than the same arcs as separate drifts.
## The chain has a multiplier that climbs in steps, x1 to x5 (`mult`): good sliding fills the meter to the next step
## (`fill`), over STEP_T seconds for each step, a link adds up to FLIP_STEP of a step (as much less as it is worth less:
## a crawl fills next to nothing) and a pass close by (a proximity bonus) PROX_STEP. A
## light kiss of the rail halves the chain and takes a step off; a hit loses it all (lose()), and so does a spin (the car
## swung past SPUN: it is not drifting any more, it is going round; nothing more is scored until it runs straight, and
## the sign of the angle turning over at the back is not a transition). When the car has run
## straight for GAP, or slowed under SPEED_MIN for that long, the chain ends and is banked: its points times its
## multiplier, with a grade word (bank()). The game puts that into the run's score (_add_score) with the drift tune's
## x100, and its money by the points without it, as every other score is.

const ANGLE_MIN := 0.175     # rad (10 degrees): less than this is not a drift
const SPEED_MIN := 10.0      # m/s (36 km/h): slower than this is not a drift
const GAP := 0.8             # s of running straight (or slow) that end a chain
const RATE := 10.0           # base points a second at REF_V in the sweet spot (before the multiplier)
const REF_V := 26.0          # m/s: the speed at which a drift earns RATE (faster earns more, up to V_CAP times)
const V_CAP := 1.6
const SWEET := 0.66          # rad (38 degrees): the middle of the sweet spot ...
const SWEET_W := 0.30        # ... and how wide it is either side (rad)
const SWEET_K := 0.3         # it earns this much more at its middle (about a fifth more at 31 and at 44 degrees)
const TOO_WIDE := 0.96       # rad (55 degrees): past this it earns less (a car nearly backwards is not drifting well) ...
const TOO_WIDE_K := 0.45     # ... down to this much less at 80 degrees
const STEPS := 5             # the multiplier's top step (x5)
const STEP_T: Array[float] = [2.0, 2.6, 3.2, 3.8]   # s of good sliding that fill the meter to x2, x3, x4 and x5
const LINK_MIN := 0.30       # rad (17 degrees): both slides of a transition reach this, or it is no link
const LINK_PTS := 8.0        # base points a link is worth, times quality() of the slide it swung out of
const FLIP_STEP := 0.35      # a link (a transition in the chain) fills up to this share of a step
const PROX_STEP := 0.5       # a proximity bonus (a near miss, a razor pass or a close cut in a drift) this share
const PROX_K := 1.5          # and is worth this many times what the same pass is on the grip (before the chain's multiplier)
const RAIL_STEP := 0.3       # sliding close along the rail fills this share of a step a second (at a hair's breadth)
const RAIL_RATE := 6.0       # base points a second sliding along the rail at a hair's breadth (RAIL_NEAR: none)
const RAIL_NEAR := 1.2       # m: closer to the rail than this, sliding, is a proximity bonus
const KISS_CUT := 0.5        # a light kiss of the rail keeps this share of the chain's points ...
const KISS_GAP := 0.6        # ... and counts once in this long (a scrape along the rail is one kiss)
const SPUN := 1.92           # rad (110 degrees): swung past this the car has spun, and the chain is lost
# the grade words by what a chain banks (its points times its multiplier, base points)
const GRADES := [[1000.0, "LEGENDARY DRIFT"], [450.0, "EPIC DRIFT"], [200.0, "GREAT DRIFT"], [75.0, "GOOD DRIFT"], [0.0, "DRIFT"]]

var pts := 0.0        # the chain's base points so far (before its multiplier)
var mult := 1         # its multiplier step, 1 .. STEPS
var fill := 0.0       # how far the meter is to the next step, 0 .. 1
var t := 0.0          # seconds it has slid
var off := 0.0        # seconds since it last slid
var peak := 0.0       # its widest angle (rad)
var ang_t := 0.0      # angle x time (for the mean angle)
var side := 0         # the side it slides to now (+1: sliding to the car's right), 0 before it starts
var side_peak := 0.0  # the widest angle on this side since it swung to it
var links := 0        # transitions in it (links)
var prox := 0         # proximity bonuses in it
var kisses := 0       # light kisses of the rail in it
var rail := 0.0       # how close it is sliding along the rail now (0 none .. 1 a hair's breadth), for the HUD
var sliding := false  # it slid in the last step
var _kiss_t := 9.0
var _from := -1.0     # a transition under way: the widest angle the slide it swung out of reached (-1: none)
var _spun := false    # spun out: nothing is scored until the car runs straight again


## True while a chain is going on (sliding, or in the GAP after a slide).
func live() -> bool:
	return t > 0.0


## What the chain would bank now (base points, with its multiplier).
func value() -> float:
	return pts * float(mult)


## How well the car is drifting at speed `v` (m/s) and angle `ang` (rad, either side): 0 .. about 1.25 x V_CAP.
static func quality(v: float, ang: float) -> float:
	ang = absf(ang)
	if ang < ANGLE_MIN or v < SPEED_MIN:
		return 0.0
	var sf := minf(v / REF_V, V_CAP) * smoothstep(SPEED_MIN - 2.0, SPEED_MIN + 6.0, v)
	var af := smoothstep(ANGLE_MIN, 0.49, ang)                                   # (from 10 to 28 degrees it comes in)
	af *= 1.0 + SWEET_K * maxf(0.0, 1.0 - absf(ang - SWEET) / SWEET_W)          # (more from 21 to 55, most at 38)
	af *= 1.0 - TOO_WIDE_K * smoothstep(TOO_WIDE, 1.40, ang)                    # (less past 55, down to 0.55 at 80)
	return sf * af


## Base points a second at speed `v` and angle `ang`.
static func rate(v: float, ang: float) -> float:
	return RATE * quality(v, ang)


## One step of `dt` seconds with the car at speed `v` and drift angle `beta` (rad, + sliding to its right). Returns what
## happened: {"up": the multiplier stepped up, "flip": a link (a transition counted), "link": what it was worth (base
## points), "bank": a banked chain (bank()) or empty, "spun": the chain was lost in a spin (what it would have banked,
## base points; -1 if not)}.
func step(dt: float, v: float, beta: float) -> Dictionary:
	var ev := {"up": false, "flip": false, "link": 0.0, "bank": {}, "spun": -1.0}
	_kiss_t += dt
	var ang := absf(beta)
	if ang > SPUN and not _spun:
		_spun = true
		if live():
			ev.spun = lose()
	elif _spun and ang < ANGLE_MIN:
		_spun = false
	var q := 0.0 if _spun else quality(v, ang)
	sliding = q > 0.0
	if sliding:
		var s := 1 if beta > 0.0 else -1
		if t > 0.0 and side != 0 and s != side and ang < PI * 0.5:
			_from = side_peak   # (swung over: a link once this side reaches LINK_MIN too)
			side_peak = 0.0
		elif s != side:
			_from = -1.0
			side_peak = 0.0
		side = s
		side_peak = maxf(side_peak, ang)
		if _from >= LINK_MIN and ang >= LINK_MIN:
			var lq := quality(v, _from)
			links += 1
			ev.flip = true
			ev.link = LINK_PTS * lq
			pts += LINK_PTS * lq
			_fill(FLIP_STEP * minf(lq, 1.0), ev)
			_from = -1.0
		t += dt
		off = 0.0
		peak = maxf(peak, ang)
		ang_t += ang * dt
		pts += RATE * q * dt
		_fill(dt * minf(q, 1.25) / STEP_T[mini(mult, STEPS - 1) - 1], ev)
	elif t > 0.0:
		off += dt
		rail = 0.0
		if off > GAP:
			ev.bank = bank()
	return ev


## Sliding along the rail `gap` metres from it (outline to steel) for `dt` seconds: a proximity bonus that flows while it
## lasts. Only while sliding in a chain.
func near_rail(gap: float, dt: float, v: float) -> void:
	rail = 0.0
	if not sliding or gap < 0.0 or gap >= RAIL_NEAR:
		return
	rail = 1.0 - gap / RAIL_NEAR
	pts += RAIL_RATE * rail * minf(v / REF_V, V_CAP) * dt
	var ev := {}
	_fill(RAIL_STEP * rail * dt, ev)


## A pass close by in the chain (a near miss, a razor pass or a close cut): its points, PROX_K times what they are on the
## grip, go into the chain and fill PROX_STEP of a step. Returns whether the multiplier stepped up.
func add_prox(base: float) -> bool:
	if not live():
		return false
	prox += 1
	pts += base * PROX_K
	var ev := {"up": false}
	_fill(PROX_STEP, ev)
	return ev.up


## A light kiss of the rail: the chain keeps KISS_CUT of its points and drops a step. Returns whether it counted (once in
## KISS_GAP; nothing without a chain).
func kiss() -> bool:
	if not live() or _kiss_t < KISS_GAP:
		return false
	_kiss_t = 0.0
	kisses += 1
	pts *= KISS_CUT
	mult = maxi(1, mult - 1)
	fill = 0.0
	return true


## A hit or a crash: the chain is lost. Returns what it would have banked (base points).
func lose() -> float:
	var was := value()
	_reset()
	return was


## The chain ends: {total (base points: its points times its multiplier), word, deg (its widest angle), mean (its mean
## angle, degrees), mult, t, links, prox}. The chain starts afresh.
func bank() -> Dictionary:
	var total := value()
	var out := {"total": total, "word": grade(total), "deg": roundi(rad_to_deg(peak)), "mean": roundi(rad_to_deg(ang_t / maxf(t, 0.001))),
		"mult": mult, "t": t, "links": links, "prox": prox}
	_reset()
	return out


## The grade word for a chain that banks `total` base points.
static func grade(total: float) -> String:
	for g in GRADES:
		if total >= float(g[0]):
			return String(g[1])
	return "DRIFT"


func _fill(k: float, ev: Dictionary) -> void:
	if mult >= STEPS:
		fill = 1.0
		return
	fill += k
	while fill >= 1.0 and mult < STEPS:
		fill -= 1.0
		mult += 1
		ev["up"] = true
	if mult >= STEPS:
		fill = 1.0


func _reset() -> void:
	pts = 0.0
	mult = 1
	fill = 0.0
	t = 0.0
	off = 0.0
	peak = 0.0
	ang_t = 0.0
	side = 0
	side_peak = 0.0
	_from = -1.0
	links = 0
	prox = 0
	kisses = 0
	rail = 0.0
	sliding = false
