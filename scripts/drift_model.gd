class_name DriftModel
extends RefCounted
## The drift tune (a rare boss reward, or Settings › Dev › Drift mode): the player's car as a rear-wheel-drive drift
## car, worked out in fixed steps of 1/120 s (two a frame at 60 fps; a long frame takes longer steps, never more than
## MAX_SUB of them).
##
## The car: a body on four wheels in the plane, with its speed along and across and its yaw rate. Each tyre has its own
## load: the static share (the engine's place: front, mid or rear, from the car's blurb) plus what the accelerations
## move from axle to axle and side to side, part through the links at once and the rest as the body pitches and rolls
## on its springs (s.pitch, s.roll: damped, about 1.5 Hz), with the front's anti-roll bar taking more of the roll. A
## tyre's grip is its load times the car's grip, a little less per unit the more it carries (load sensitivity). Its
## force comes from one combined slip (how fast its tread runs against the road along it, and how far it slides
## across) on a Pacejka-shaped curve, and points against that slip, so driving, braking and sliding share one grip.
## The rear wheels are on one locked axle (a welded diff, as drift cars run) with a speed of their own (s.wr), worked out
## implicitly so it is steady at any step; the front wheels roll freely and steer.
##
## The drivetrain: the engine's torque curve peaks where the car's own pull says (CarStats: a car that pulls hard from
## low revs peaks low) and its power is the car's own; six gears (one for an electric car) share the top speed, and the
## engine's spinning mass counts against the wheels in each. A clutch joins them: locked, engine and wheels turn as one;
## slipping, it passes at most CLUTCH_CAP of the engine's torque. The automatic box changes up near the redline (on the
## road's speed, not on wheelspin), down when the revs sag; thrown into a drift it takes the gear whose redline the road
## speed is just under (ENTRY_X; for a power-over one with a little more headroom, POWER_X, so the wheels can flare past
## the road), and it holds that gear through the drift (no change up while sliding or while a power-over is asked for),
## so a held drift keeps its speed (an electric car's motor is capped at EV_HOLD times the speed it went in at, where a
## held gear would put its limiter). The limiter cuts at the redline (hard or soft, from the car). **The handbrake
## (hb)** locks the rear wheels and takes the clutch out while it is pulled, so the engine revs free and never stalls,
## and drops it back 0.08 s after it is let go; back on the gas within KICK_WINDOW of lifting, with the wheel turned or
## in a drift, is a **clutch kick** (the clutch out for KICK_T while the engine flares, then dropped). A kick is an entry:
## taps on the gas running straight are not one, nor are taps in a drift already past KICK_BETA (that is a phone's way of
## working the gas, and it stays the gas), nor a second one within KICK_GAP, nor a lift shorter than KICK_MIN, nor (out
## of a drift) one out of less than KICK_PRE on the gas (quick taps to hold a speed through a bend). **The footbrake
## (brk)** brakes all four wheels, more at the front.
##
## The drift assist (`assist`: 1 full, 0.5 light, 0 off; the counter-steer, the line and the yaw help below scale with
## its square root, so the light one does 71% of the full one's, the easing of the power and the traction control with
## the setting itself): in a slide the front wheels **counter-steer** for you (they point where
## the front of the car is going, less if the angle is short of the one asked for, more past it), and the hand **steers
## the line**: the front wheels turn either side of the counter-steer until the line turns as the hand asks. **The gas
## sets the angle** (41 degrees held, about 29 at half, none off it) and it eases the power off past that angle. It also
## **helps the yaw**: a moment on the car that is help, not the tyres, which closes the angle on the one asked for and
## takes up the tyres' own pull back straight (a drift on these tyres always curves: holding one down a straight road
## needs a hand like this), a little less in a flick from one side to the other and less again on a heavy car, and it
## leans on the car past 55 degrees. With no drift asked for it keeps the rear tyres under their grip (traction control)
## and steadies the car. A drift is asked for (faster than V_DRIFT) by the handbrake, a braking entry (turned in on the
## footbrake for BRAKE_MIN, then the gas with the wheel still turned that way), a clutch kick, a feint (the wheel hard
## one way off the gas, a short lift, then hard the other with the gas pressed again with it; a lane change on the gas or
## after a long coast is not one), or the wheel hard over on the gas once the rear lets go (power-over: the strong cars
## only, faster than V_POWER). It is over once the car runs straight (not within ENTRY_T of an entry) or slower than
## V_END. The wheel hard against a drift, off the gas or with the handbrake, flicks it into the other (once a swing of the
## hand, and at the full assist not within FLICK_GAP of the last). With the assist off, all of that is yours.

const G := 9.81
const MIN_V := 4.0          # m/s: slower than this the game drives the car as an ordinary one (SteerModel)
const SUB_HZ := 120.0       # substeps a second: two a frame at 60 fps
const MAX_SUB := 48         # a longer frame (a hitch) takes longer substeps rather than more than this

# ---------------------------------------------------------------- the body
const FRONT_W := 0.53       # the share of the weight on the front wheels of a front-engined car (mid-engined 0.45, rear 0.41)
const CG_K := 0.36          # the centre of gravity's height as a share of the body's height (0.53 m on a 1.46 m hatch)
const TRACK_K := 0.86       # the track (wheel centre to centre) as a share of the body's width
const IZ_K := 0.85          # the yaw inertia: this share of a uniform slab's m (l² + w²) / 12 ...
const IZ_MASS := 0.5        # ... times (kg / 1,400)^this: a heavier car carries more of its weight far from its middle
const REF_KG := 1400.0
# the springs: the body rolls and pitches towards where the accelerations push it, and the load follows the springs
const ROLL_K := 0.0050      # rad of roll per m/s² sideways for a 0.53 m high centre of gravity (2.8 deg per g)
const PITCH_K := 0.0032     # rad of pitch per m/s² along (1.8 deg per g)
const ROLL_W := 10.0        # rad/s: the body's roll frequency on its springs (1.6 Hz) ...
const PITCH_W := 9.0        # ... and pitch frequency (1.4 Hz)
const SUSP_Z := 0.6         # their damping (a share of critical)
const ROLL_F := 0.55        # the share of the sideways load transfer the front axle takes (its anti-roll bar)
const GEOM := 0.35          # the share of the load transfer that goes through the links at once; the rest goes through the springs

# ---------------------------------------------------------------- the tyres
const MF_C := 1.5           # the tyre curve's shape (Pacejka C): in a full slide it keeps about 75% of its peak ...
const MF_B := 1.7320508     # ... and B = tan(pi / 3), so it peaks at a normalised slip of 1
const TAN_F := 0.16         # tan of the front tyres' peak slip angle (9 degrees)
const TAN_R := 0.14         # the rear tyres' (8 degrees: stiffer)
const KAPPA := 0.10         # the slip ratio at which a tyre drives or brakes hardest
const V_FLOOR := 2.0        # m/s: slips are worked out against at least this speed (no infinite slip at a crawl)
const REAR_MU := 0.96       # the rear tyres grip this share of the fronts' (a drift car runs harder rears)
const MU_X := 1.25          # the tyres grip this much harder along than across (driving and braking)
const LOAD_SENS := 0.12     # each tyre's grip falls this share for each share of load over its static load

# ---------------------------------------------------------------- the steering
const LOCK := 0.9           # rad (52 degrees): the steering angle kit's full lock
const STEER_RATE := 6.0     # rad/s the front wheels turn
const GRIP_SPAN := 1.6      # in grip, the hand's full travel asks for this much more turn than the tyres can give

# ---------------------------------------------------------------- the drivetrain
const POWER_K := 1.0        # the tune's engine: this many times the power the car's own figures give (CarStats)
const GEARS := [0.30, 0.43, 0.56, 0.69, 0.84, 0.995]   # the road speed at the redline in each gear, as a share of the top speed
const TQ_K := 1.3           # the torque curve: 1 - TQ_K (x - peak)² of the peak torque at x of the redline
const ENG_F0 := 0.10        # engine braking with the throttle shut: this share of the peak torque ...
const ENG_F1 := 0.14        # ... plus this share at the redline
const M_WHEEL := 0.022      # the rear wheels, brakes and axles, as a mass at the tyres' tread: this share of the car's
const CLUTCH_CAP := 1.6     # the clutch holds this many times the engine's peak torque
const SHIFT_T := 0.14       # s a gear change takes (the clutch out, the revs matched, the clutch in)
const UP_X := 0.97          # it changes up at this share of the redline ...
const DOWN_X := 0.45        # ... and down below this
const ENTRY_X := 0.95       # thrown into a drift, it picks the lowest gear that keeps the revs at the road speed under
                            # this share of the redline ...
const POWER_X := 0.88       # ... and for a power-over (the wheel hard over on the gas), under this share
const LIM_HARD := 0.95      # a hard limiter cuts until the revs fall to this share (a soft one: LIM_SOFT)
const LIM_SOFT := 0.975
const EV_HOLD := 1.25       # an electric car in a drift: the motor capped at this many times the speed it went in at
const THR_TAU := 0.1        # s: the throttle opens and shuts this quickly
const HB_FORCE := 1.2       # the handbrake's hold on the rear wheels, in g of the car's weight (it locks them)
const BRAKE_REAR := 0.32    # the footbrake's share on the rear wheels
const KICK_WINDOW := 0.3    # s: back on the gas this soon after a lift is a clutch kick ...
const KICK_T := 0.12        # ... the clutch held out this long while the engine flares, then dropped ...
const KICK_HAND := 0.4      # ... with the wheel turned at least this far (or in a drift) ...
const KICK_BETA := 0.2      # ... and the car not already well sideways (rad: 11 degrees; a re-press of the gas in a held
                            # drift is the gas, not a kick) ...
const KICK_GAP := 0.6       # ... and not within this long (s) of the last one; the lift at least KICK_MIN (s) out of a
const KICK_MIN := 0.08      # stretch on the gas of at least KICK_PRE (s): quick taps to hold a speed are not a kick
const KICK_PRE := 0.3
const CLUTCH_OUT := 0.03    # s the clutch takes to come out ...
const CLUTCH_IN := 0.08     # ... and to go back in

# ---------------------------------------------------------------- the drift assist (scaled by assist 0 .. 1)
const ANG_HI := 0.72        # rad (41 degrees): the angle it holds with GAS held (less as the gas is feathered, none off it)
const THR_SLOW := 0.3       # s: how quickly the angle it asks for follows the gas (twice as quickly off it) ...
const THR_TAP := 0.8        # ... but over a lift shorter than TAP_T this share of THR_SLOW: a phone's gas tapped half
const TAP_T := 0.15         # the time asks for about half the angle, and a real lift still lets it go at once
const LINE_G := 0.8         # in a slide the hand steers the line: full travel asks for a turn of this share of the grip
const LINE_P := 0.5         # rad of front-wheel angle for each rad/s the line turns short of the turn asked for ...
const LINE_I := 2.0         # ... and its integral (1/s), so the front wheels find the angle that holds it
const LINE_IMAX := 0.3      # rad: the integral's reach
const ANGLE_STEER := 1.5    # rad of front-wheel angle for each rad the drift is short of (or past) the angle asked for
const ANGLE_RATE := 4.0     # 1/s: the yaw servo closes the gap to the angle asked for at this rate ...
const YAW_P := 12.0         # ... turning the car with this gain on its yaw rate's error (1/s) ...
const YAW_I := 30.0         # ... and this integral (1/s²), which takes up the tyres' own steady pull ...
const YAW_MAX := 5.5        # ... at most this hard (rad/s² on the reference hatch; it scales with each car's own grip and inertia)
const FLIP_HELP := 0.7      # in a flick from one side to the other it helps this share as hard ...
const FLIP_KG := 1.5        # ... times (1,400 kg / the car's weight)^this: a heavy car swings over slower
const MAX_ANG := 0.96       # rad (55 degrees): past this it leans on the car ...
const LIMIT_K := 20.0       # ... this hard (rad/s² for each rad past it)
const HOLD_SPAN := 0.2      # rad past the angle asked for over which it eases off the power
const HOLD_LEAD := 0.3      # s it looks ahead on the angle while easing
const TC_SLIP := 0.8        # with no drift asked for, it keeps the rear tyres' slip (along and across) under this share of their peak
const FEINT_T := 0.6        # s: the hand hard one way, then hard the other on the gas within this: a feint into a drift ...
const FEINT_HOLD := 0.2     # ... the first way held at least this long (s) off the gas, and the gas pressed again with the
const FEINT_GAS := 0.3      # swing (within this, s): a lane change made on the gas is not a feint; nor is one after
const FEINT_LIFT := 1.0     # coasting longer than this (s: the lift is the first swing's, not a coast to lose speed)
const BRAKE_T := 0.4        # s: turned in on the footbrake, then the gas within this: a braking entry ...
const BRAKE_MIN := 0.2      # ... turned in on the brake at least this long (s)
const ENTRY_T := 0.4        # s: a drift asked for is not over before this long after the ask
const V_DRIFT := 8.0        # m/s: a drift is asked for only faster than this ...
const V_END := 6.0          # ... and it is over slower than this (the assist straightens the car); a power-over
const V_POWER := 14.0       # needs this speed (m/s: pulling away, the wheels spin up without asking for a drift)
const FLICK_MIN := 0.15     # rad: a flick needs the drift this far under way ...
const V_FLICK := 10.0       # ... and this speed (m/s), and FLICK_GAP (s) since the last one
const FLICK_GAP := 1.3
const FLICK := 0.85         # the hand this far against the drift, off the gas or on the handbrake: a flick into the other ...
const FLICK_HB := 0.5       # ... (with the handbrake pulled, this far) ...
const FLIP_T := 1.0         # ... which lasts this long (s): the assist holds to the new side meanwhile


## A fresh state for a car with the tune. `st` is CarStats.compute(...) for the car, `car` its row in Data.CARS (for
## its engine's idle and redline, its shape and its layout). Both may be empty: then it is a 1,400 kg hatch.
static func state(st: Dictionary = {}, car: Dictionary = {}) -> Dictionary:
	var eng: Dictionary = car.get("engine", {})
	var s := {"slide": 0.0, "spin": 0.0, "lat": 0.0, "handbrake": false, "beta": 0.0, "wr": -1.0, "rpm": float(eng.get("idle", 850)), "gear": 1,
		"redline": float(eng.get("redline", 7000)), "limiter": false, "throttle": 0.0, "clutch": 1.0, "roll": 0.0, "pitch": 0.0, "assist_mz": 0.0,
		"_car": car, "_key": -1.0, "_k": PackedFloat64Array(), "_x": PackedFloat64Array()}
	_setup(s, st, 2.6, 4.4, 1.9)
	return s


# indices of the car's constants in s._k
enum {K_M, K_A, K_B, K_TW, K_H, K_IZ, K_MU, K_FZF, K_FZR, K_PK, K_XPK, K_IDLE, K_RED, K_ME, K_MW, K_TOP, K_ROLL, K_PITCH,
	K_LIMDROP, K_BRAKE, K_GRIP, K_NG, K_V1, K_V2, K_V3, K_V4, K_V5, K_V6, K_COUNT}
# indices of the dynamic state in s._x
enum {X_PHI, X_DPHI, X_TH, X_DTH, X_AX, X_AY, X_C, X_LOCK, X_SHIFT, X_SHIFT_TO, X_THS, X_BRK, X_GOFF, X_KICK, X_HBT, X_VL, X_LIM,
	X_SINCE, X_GASP, X_D, X_DT, X_SIDE, X_FLIP, X_YI, X_LI, X_SLT, X_HL, X_HR, X_KT, X_GON, X_GONP, X_HLN, X_HRN, X_BRT, X_FARM,
	X_AT, X_GOFFP, X_FT, X_EVC, X_BRS, X_BRN, X_COUNT}


## Works out the car's constants (once, and again when its stats change in the run: boons, wear).
static func _setup(s: Dictionary, st: Dictionary, wheelbase: float, length: float, width: float) -> void:
	var car: Dictionary = s.get("_car", {})
	var eng: Dictionary = car.get("engine", {})
	var shape: Dictionary = {}
	if car.has("shape") and Data.SHAPES.has(car.shape):
		shape = Data.SHAPES[car.shape]
	var kg := float(st.get("kg", REF_KG))
	var accel := float(st.get("accel", 5.4))
	var top := float(st.get("top", 50.0))
	var pull := float(st.get("pull", 3.0))
	var grip := float(st.get("grip", 9.2))
	var blurb := String(car.get("blurb", "")).to_lower()
	var fw := FRONT_W
	if blurb.contains("mid-engine"):
		fw = 0.45
	elif blurb.contains("rear-engine"):
		fw = 0.41
	var L := maxf(wheelbase, 1.5)
	var l := float(shape.get("l", length))
	var w := float(shape.get("w", width))
	var hgt := float(shape.get("t", 1.45))
	var k := PackedFloat64Array()
	k.resize(K_COUNT)
	k[K_M] = kg
	k[K_A] = L * (1.0 - fw)
	k[K_B] = L * fw
	k[K_TW] = clampf(w * TRACK_K, 1.3, 1.9)
	k[K_H] = clampf(hgt * CG_K, 0.38, 0.7)
	k[K_IZ] = IZ_K * (l * l + w * w) / 12.0 * pow(kg / REF_KG, IZ_MASS)
	k[K_MU] = grip / G
	k[K_FZF] = kg * G * fw * 0.5
	k[K_FZR] = kg * G * (1.0 - fw) * 0.5
	# the engine: its peak power from the car's own pull (CarStats.thrust's best), its torque curve's shape from the same
	var p_game := kg * accel * top * pow(1.0 / (1.0 + pull), 1.0 / pull) * pull / (1.0 + pull)
	var xpk := clampf(0.40 + 0.07 * pull, 0.5, 0.8)
	var best := 0.0
	for i in range(1, 41):
		var x := float(i) / 40.0
		best = maxf(best, x * (1.0 - TQ_K * (x - xpk) * (x - xpk)))
	k[K_PK] = POWER_K * p_game / best   # (N m/s: the force at the tyres in a gear is this x the curve / that gear's speed at the redline)
	k[K_XPK] = xpk
	var idle := float(eng.get("idle", 850))
	var red := maxf(float(eng.get("redline", 7000)), 3000.0)
	k[K_IDLE] = idle
	k[K_RED] = red
	var cyl := float(eng.get("cyl", 4))
	var je := 0.12 + 0.015 * cyl   # kg m²: the flywheel, the crank and the clutch (a big V8's heavier)
	var wred := red * TAU / 60.0
	k[K_ME] = je * wred * wred   # (the engine's inertia at the tyres in a gear: this / that gear's speed at the redline²)
	k[K_MW] = kg * M_WHEEL
	k[K_TOP] = top
	k[K_ROLL] = ROLL_K * k[K_H] / 0.53
	k[K_PITCH] = PITCH_K * k[K_H] / 0.53
	k[K_LIMDROP] = LIM_SOFT if String(eng.get("limiter", "hard")) == "soft" else LIM_HARD
	k[K_BRAKE] = float(st.get("brake", 9.0))
	k[K_GRIP] = grip
	var ev := idle <= 0.0
	k[K_NG] = 1.0 if ev else 6.0
	for i in 6:
		k[K_V1 + i] = top * (0.995 if ev else float(GEARS[i]))
	s._k = k
	s._key = accel * 7.0 + top * 0.013 + grip * 0.37 + kg * 0.0001 + wheelbase * 3.1 + float(st.get("brake", 9.0)) * 0.17
	s.redline = red
	if (s._x as PackedFloat64Array).size() != X_COUNT:
		var x := PackedFloat64Array()
		x.resize(X_COUNT)
		x[X_C] = 1.0
		x[X_LOCK] = 1.0
		x[X_HBT] = 9.0
		x[X_HL] = 9.0
		x[X_HR] = 9.0
		x[X_GOFF] = 9.0
		x[X_VL] = -1.0
		x[X_SINCE] = 9.0
		x[X_KT] = 9.0
		x[X_BRT] = 9.0
		x[X_AT] = 9.0
		x[X_FT] = 9.0
		s._x = x


## How far the centre of mass is ahead of the rear axle (m), for the car as it is set up (the wheelbase last given to
## drive(), and the engine's place): the car turns about it, so the game puts the body round it (the rear bumper is the
## rear axle's distance from it further back).
static func cg_b(s: Dictionary) -> float:
	return (s._k as PackedFloat64Array)[K_B]


## The drift angle: how far the car's direction of travel is from where its nose points (radians, + = sliding to its
## right, which is the nose pointing left of where it goes).
static func angle(p: Object) -> float:
	return wrapf(float(p.course) - float(p.yaw), -PI, PI)


## The tyre curve, 0 .. 1 of the grip, for a slip normalised to its peak (1 at the peak).
static func _mf(sg: float) -> float:
	return sin(MF_C * atan(MF_B * sg))


## One tyre: x the force along the wheel and y across it (N), z the slope of x against the wheel's own speed (N per m/s,
## for the implicit wheel), w the slope of y against the sideways speed (N per m/s, for the implicit body), from its speed
## along (vx) and across (vy) the wheel, its tread's speed `wt` (wt = vx: rolling freely), its grip `cap` (N) and `tpk`
## the tan of its peak slip angle. Combined slip: the slip along and across make one slip, and the force points against it.
static func _tyre(vx: float, vy: float, wt: float, cap: float, tpk: float) -> Vector4:
	var vn := maxf(absf(vx), V_FLOOR)
	var sx := (wt - vx) / (vn * KAPPA)
	var sy := vy / (vn * tpk)
	var sm := sqrt(sx * sx + sy * sy)
	if sm < 0.000001:
		var k0 := cap * MF_C * MF_B
		return Vector4(0.0, 0.0, k0 * MU_X / (vn * KAPPA), k0 / (vn * tpk))
	var at := atan(MF_B * sm)
	var fs := cap * sin(MF_C * at) / sm                                     # (the force per unit of slip: the secant)
	var fp := cap * MF_C * MF_B * cos(MF_C * at) / (1.0 + MF_B * MF_B * sm * sm)   # (the curve's slope)
	var cx := sx / sm
	var cy := sy / sm
	return Vector4(fs * sx * MU_X, -fs * sy, maxf(fp * cx * cx + fs * cy * cy, 0.0) * MU_X / (vn * KAPPA), fs / (vn * tpk))


## One step. `p` is the player's car (v: the speed of its centre of mass, yaw: heading, course: the direction its centre
## of mass travels, yaw_rate, steer: the front wheels' angle; radians, + to the right; it may have l and w, its length and
## width); `st` its stats (CarStats.compute); `wheelbase` the distance between its axles (m: the model's own); `cmd` the
## hand (-1 .. 1), `gas`, `brk` (the footbrake) and `hb` (the handbrake) the pedals; `assist` the drift assist (1 full,
## 0.5 light, 0 off); `s` the model's state (state()). Moves nothing: the game moves the centre of mass (cg_b ahead of the
## rear axle) along p.course at p.v and turns the body about it. s.assist_mz is the biggest yaw moment (N m) in the step
## that came from the assist rather than the tyres and the air.
static func drive(p: Object, dt: float, st: Dictionary, wheelbase: float, cmd: float, gas: bool, brk: bool, hb: bool, assist: float, s: Dictionary) -> void:
	if dt <= 0.0:
		return
	var key := float(st.get("accel", 5.4)) * 7.0 + float(st.get("top", 50.0)) * 0.013 + float(st.get("grip", 9.2)) * 0.37 + float(st.get("kg", REF_KG)) * 0.0001 + wheelbase * 3.1 + float(st.get("brake", 9.0)) * 0.17
	if key != float(s._key):
		var pl = p.get("l")
		var pw = p.get("w")
		_setup(s, st, wheelbase, float(pl) if pl != null else 4.4, float(pw) if pw != null else 1.9)
	var k: PackedFloat64Array = s._k
	var x: PackedFloat64Array = s._x
	var A := clampf(assist, 0.0, 1.0)
	cmd = clampf(cmd, -1.0, 1.0)
	# the car's constants
	var m := k[K_M]
	var a := k[K_A]
	var b := k[K_B]
	var tw2 := k[K_TW] * 0.5
	var hcg := k[K_H]
	var iz := k[K_IZ] * m
	var mu := k[K_MU]
	var fzf := k[K_FZF]
	var fzr := k[K_FZR]
	var red := k[K_RED]
	var idle := k[K_IDLE]
	var top := k[K_TOP]
	var ng := int(k[K_NG])
	var L := a + b
	# the car as it is
	var v: float = p.v
	var yaw: float = p.yaw
	var beta := wrapf(float(p.course) - yaw, -PI, PI)
	var r: float = p.yaw_rate
	var steer: float = p.steer
	var u := v * cos(beta)
	var vy := v * sin(beta)
	var wr: float = s.wr
	var rpm: float = s.rpm
	var gear: int = clampi(int(s.gear), 1, ng)
	var thr: float = s.throttle
	# a jump in speed since the last step (the game drove it below MIN_V, or a crash): the wheels and the engine catch up
	if wr < 0.0 or absf(v - x[X_VL]) > 3.0:
		wr = maxf(u, 0.0)
		gear = _gear_for(k, wr, ng, ENTRY_X)
		rpm = maxf(wr / k[K_V1 + gear - 1] * red, idle)
		x[X_LOCK] = 1.0
		x[X_C] = 1.0
		x[X_SHIFT] = 0.0
		x[X_D] = 0.0   # (and whatever drift there was is over; one still going is taken up again below)
		x[X_FLIP] = 0.0
		x[X_FARM] = 0.0
	# the pedals: the throttle follows GAS over a tenth of a second; the angle the assist asks for follows it more slowly
	thr += ((1.0 if gas else 0.0) - thr) * (1.0 - exp(-dt / THR_TAU))
	x[X_THS] += ((1.0 if gas else 0.0) - x[X_THS]) * (1.0 - exp(-dt / (THR_SLOW if gas else THR_SLOW * (THR_TAP if x[X_GOFF] < TAP_T else 0.5))))
	x[X_BRK] = move_toward(x[X_BRK], 1.0 if brk else 0.0, dt / 0.08)
	var handbrake := hb and v > 3.0
	x[X_HBT] = 0.0 if handbrake else x[X_HBT] + dt
	# the clutch kick: a short, deliberate lift (KICK_MIN .. KICK_WINDOW) out of a stretch on the gas (KICK_PRE), at speed:
	# the clutch stays out while the engine flares, then drops (taps on the gas to hold a speed are not one; in a drift
	# going on, under KICK_BETA, each tap after a real lift is: that is how a phone's on/off gas works a shallow drift)
	x[X_KT] += dt
	if gas and x[X_GASP] < 0.5 and x[X_GOFF] >= KICK_MIN and x[X_GOFF] < KICK_WINDOW and (x[X_GONP] >= KICK_PRE or x[X_D] > 0.5) and v > 8.0 \
			and (absf(cmd) > KICK_HAND or x[X_D] > 0.5) and absf(beta) < KICK_BETA and x[X_KT] > KICK_GAP:
		x[X_KICK] = KICK_T
		x[X_KT] = 0.0
	if gas:
		if x[X_GASP] < 0.5:
			x[X_GOFFP] = x[X_GOFF]   # (how long the lift before this press was)
		x[X_GON] += dt
	elif x[X_GASP] > 0.5:
		x[X_GONP] = x[X_GON]   # (how long the gas was held before this lift)
		x[X_GON] = 0.0
	x[X_GOFF] = 0.0 if gas else x[X_GOFF] + dt
	x[X_GASP] = 1.0 if gas else 0.0
	x[X_KICK] = maxf(x[X_KICK] - dt, 0.0)
	# a drift asked for: the handbrake, a hard turn on the gas, a turn on the brakes, a clutch kick, or already well sideways;
	# over once the car runs straight again. Its side is where the tail is going; a flick (the hand hard against the drift,
	# off the gas or on the handbrake) asks for the other.
	var absb0 := absf(beta)
	var was_drift := x[X_D] > 0.5
	var power_ask := absf(cmd) > 0.7 and gas   # (power-over: armed; a drift once the rear lets go)
	# a feint: the hand held hard one way for FEINT_HOLD off the gas (a lift at least as long, and under FEINT_LIFT), then
	# within FEINT_T hard the other with the gas pressed again with it (the weight swinging back throws the tail; a lane
	# change on the gas, held or tapped to keep a speed, is not one)
	if cmd <= -0.5:
		x[X_HLN] = (x[X_HLN] if x[X_HL] <= 0.0 else 0.0) + dt
		x[X_HL] = 0.0
	else:
		x[X_HL] += dt
	if cmd >= 0.5:
		x[X_HRN] = (x[X_HRN] if x[X_HR] <= 0.0 else 0.0) + dt
		x[X_HR] = 0.0
	else:
		x[X_HR] += dt
	var feint := power_ask and x[X_GON] < FEINT_GAS and x[X_GOFFP] >= FEINT_HOLD and x[X_GOFFP] < FEINT_LIFT \
			and ((x[X_HL] < FEINT_T and x[X_HLN] >= FEINT_HOLD) if cmd > 0.0 else (x[X_HR] < FEINT_T and x[X_HRN] >= FEINT_HOLD))
	# a braking entry: turned in on the footbrake, then the gas within BRAKE_T with the wheel still turned the same way
	# (braking alone with the wheel turned, round traffic, is not one, nor a swerve the other way on the gas after it)
	if brk and cmd * x[X_BRS] > 0.5:
		x[X_BRN] = (x[X_BRN] if x[X_BRT] <= 0.0 else 0.0) + dt
		x[X_BRT] = 0.0
	elif brk and absf(cmd) > 0.5:
		x[X_BRS] = signf(cmd)
		x[X_BRN] = dt
		x[X_BRT] = 0.0
	else:
		x[X_BRT] += dt
	var brake_in := gas and cmd * x[X_BRS] > 0.5 and x[X_BRT] < BRAKE_T and x[X_BRN] >= BRAKE_MIN and x[X_GON] < BRAKE_T
	var spin0 := (wr - u) / maxf(absf(u), 3.0)
	var rear_slip := absf(vy - r * k[K_B]) / (maxf(absf(u), V_FLOOR) * TAN_R)   # (the rear tyres' slip angle, 1 at their peak)
	# an entry asks for a drift outright; a power-over once the rear lets go (spinning up, or sliding past its peak)
	var entry := v > V_DRIFT and (handbrake or brake_in or x[X_KICK] > 0.0 or feint)
	var asks := entry or (v > V_POWER and power_ask and (spin0 > 0.25 or rear_slip > 1.0))
	x[X_FLIP] = maxf(x[X_FLIP] - dt, 0.0)
	# over once the car runs on the grip again: nearly straight with its rear tyres under their peak slip for 0.25 s (an
	# entry has ENTRY_T to get going first), or slowed right down
	x[X_DT] = x[X_DT] + dt if absb0 < 0.1 and rear_slip < 0.8 else 0.0
	x[X_AT] = 0.0 if entry else x[X_AT] + dt
	if x[X_AT] < ENTRY_T:
		x[X_DT] = 0.0
	if asks or (absb0 > 0.3 and v > V_DRIFT):
		if x[X_D] < 0.5:
			x[X_SIDE] = -signf(cmd) if absb0 < 0.1 and cmd != 0.0 else signf(beta)
		x[X_D] = 1.0
	elif (x[X_DT] > 0.25 and x[X_FLIP] <= 0.0) or v < V_END:
		x[X_D] = 0.0
		x[X_FLIP] = 0.0
	# a flick: the hand hard against a drift that is well under way, off the gas or on the handbrake; once only for each
	# swing of the hand (it is armed again when the hand comes back), and with the full assist not within FLICK_GAP of the
	# last one, so a hand chasing the line from lock to lock does not rock the car from side to side (with less assist the
	# hand that counter-steers by itself needs every flick it asks for)
	if x[X_FARM] != 0.0 and cmd * x[X_FARM] < 0.5:
		x[X_FARM] = 0.0
	x[X_FT] += dt
	if x[X_D] > 0.5:
		if x[X_FLIP] <= 0.0 and absb0 > 0.15:
			x[X_SIDE] = signf(beta)
		if cmd * x[X_SIDE] > (FLICK_HB if handbrake else FLICK) and (not gas or handbrake) and x[X_FLIP] <= 0.0 \
				and x[X_FARM] == 0.0 and absb0 > FLICK_MIN and v > V_FLICK and (x[X_FT] > FLICK_GAP or A < 0.75):
			x[X_SIDE] = -x[X_SIDE]
			x[X_FLIP] = FLIP_T
			x[X_FARM] = signf(cmd)
			x[X_FT] = 0.0
	var drift := x[X_D] > 0.5
	var side := x[X_SIDE]
	var a_steer := sqrt(A)   # (the light assist does 71% of the full one's counter-steer, line and yaw help)
	# the gearbox: an automatic that holds its gear through a drift
	var sliding := absb0 > 0.12 or x[X_HBT] < 0.5
	x[X_SLT] = 0.0 if sliding else x[X_SLT] + dt
	x[X_SINCE] += dt
	# (thrown in: an entry, not a flick or a re-press in a drift already going)
	var thrown := not was_drift and (x[X_HBT] < 0.4 or (brk and absf(cmd) > 0.5) or (power_ask and v > 8.0) or x[X_KICK] > 0.0)
	if x[X_SHIFT] <= 0.0 and (x[X_SINCE] > 0.4 or thrown):
		var to := gear
		var xr0 := rpm / red
		var vg0 := k[K_V1 + gear - 1]   # (it changes up on the road's speed, not on wheelspin: spinning, it bounces off the limiter)
		if thrown:
			# (thrown in: to the gear whose redline the road speed is just under; asked for a power-over, one with the
			# revs low enough to flare the wheels well past the road speed)
			to = _gear_for(k, v, ng, POWER_X if power_ask and x[X_HBT] > 0.4 and not brk else ENTRY_X)
		if to == gear and x[X_SINCE] > 0.4:
			if gear < ng and minf(wr, u * 1.1) / vg0 >= UP_X and gas and x[X_SLT] > 1.0 and not drift and not power_ask:
				to = gear + 1   # (not in a slide, nor just after one, nor asked for a power-over: the gear is held through a drift)
			elif gear > 1 and xr0 < (0.3 if x[X_SLT] < 1.0 else DOWN_X) and wr / k[K_V1 + gear - 2] < 0.9:
				to = gear - 1
		if to != gear:
			x[X_SHIFT] = SHIFT_T
			x[X_SINCE] = 0.0
			gear = to   # (the box shows the new gear at once; the clutch and revs follow over SHIFT_T)
	# the clutch: out while the handbrake is pulled (the engine revs free), through a gear change and a kick
	var c_want := 1.0
	if handbrake or x[X_HBT] < 0.08 or x[X_SHIFT] > SHIFT_T * 0.4 or x[X_KICK] > 0.0:
		c_want = 0.0
	var vg := k[K_V1 + gear - 1]
	var kr := red / vg            # rpm per m/s of the rear wheels' tread in this gear
	var pk := k[K_PK] / vg        # N: the engine's full force at the tyres in this gear (x the torque curve)
	var me := k[K_ME] / (vg * vg) # kg: the engine's inertia at the tyres in this gear
	var mw := k[K_MW]
	var cap_c := CLUTCH_CAP * pk
	var xpk := k[K_XPK]
	var lim := x[X_LIM] > 0.5
	var limdrop := k[K_LIMDROP]
	# (an electric car has no gear to hold: in a drift its controller caps the motor where a held gear would put the
	# limiter, EV_HOLD times the speed it went in at, so a held drift keeps its speed as the other cars' do)
	if drift and not was_drift:
		x[X_EVC] = v
	var red_c := minf(red, x[X_EVC] * EV_HOLD * kr) if drift and ng == 1 else red
	# the steering's span: in grip the hand asks for up to GRIP_SPAN the turn the tyres can give; in a slide, at a crawl
	# or with the handbrake pulled it has the full lock
	var span := clampf(atan(mu * G * L / maxf(v * v, 1.0)) * GRIP_SPAN, 0.04, LOCK)
	var w_line := LINE_G * mu * G / maxf(v, 10.0)
	var phi := x[X_PHI]
	var dphi := x[X_DPHI]
	var th := x[X_TH]
	var dth := x[X_DTH]
	var ax := x[X_AX]
	var ay := x[X_AY]
	var c := x[X_C]
	var locked := x[X_LOCK] > 0.5
	var yi := x[X_YI]
	var li := x[X_LI]
	var fb_tot := k[K_BRAKE] * m * x[X_BRK]
	var tgt := ANG_HI * sqrt(x[X_THS])   # (half the gas asks for 70% of the angle: a drift still holds at a quarter)
	var bt := side * tgt if drift else 0.0
	var ymax := YAW_MAX * mu * G * a / k[K_IZ] / 7.1
	if x[X_FLIP] > 0.0:
		# (swinging from one side to the other it helps less, and less on a heavy car; back to the full help over the
		# flick's last 0.6 s, so the catch is not a jolt)
		ymax *= lerpf(1.0, FLIP_HELP * minf(pow(REF_KG / m, FLIP_KG), 1.0), clampf(x[X_FLIP] / 0.6, 0.0, 1.0))
	var n := clampi(ceili(dt * SUB_HZ - 0.0001), 1, MAX_SUB)
	var h := dt / float(n)
	var mx_phi := k[K_ROLL]
	var mx_th := k[K_PITCH]
	var lat_out := 0.0
	var spin_out := 0.0
	var mz_help := 0.0
	for _i in n:
		var vv := sqrt(u * u + vy * vy)
		beta = atan2(vy, u)
		var absb := absf(beta)
		var sgb := signf(beta)
		var slide := smoothstep(0.06, 0.30, absb)
		var uu := maxf(absf(u), 0.5)
		var front_dir := atan2(vy + a * r, uu)
		# how fast the angle and the line are turning (from the last accelerations)
		var dbeta := (u * (ay - u * r) - vy * (ax + vy * r)) / maxf(vv * vv, 1.0)
		var wc := r + dbeta
		# --- the steering
		var open := maxf(maxf(slide if cmd * beta > 0.0 else 0.0, 1.0 - smoothstep(6.0, 14.0, vv)), 0.6 if x[X_HBT] < 0.3 else 0.0)
		var want := cmd * lerpf(span, LOCK, open)   # (the full lock opens to the hand counter-steering a slide, not to it steering into one)
		var wl := a_steer * slide
		if wl > 0.0:
			# the assist in a slide: the front wheels follow where the front of the car is going (the counter-steer), and the
			# hand steers the line: the front wheels turn either side of the counter-steer until the line turns as asked
			var e_line := cmd * w_line - wc
			var e_ang := beta - (bt if drift else 0.0)
			var w_a := front_dir + ANGLE_STEER * e_ang + LINE_P * e_line
			var li_n := clampf(li + LINE_I * e_line * h * wl, -LINE_IMAX, LINE_IMAX)
			if absf(w_a + li_n) <= LOCK or absf(w_a + li_n) < absf(w_a + li) or x[X_FLIP] > 0.0:
				li = li_n   # (not winding up against the lock in a held drift: a hand turned back is answered at once)
			want = lerpf(want, w_a + li, wl)
		else:
			li = move_toward(li, 0.0, h)
		steer = move_toward(steer, clampf(want, -LOCK, LOCK), STEER_RATE * h)
		var cd := cos(steer)
		var sd := sin(steer)
		# --- the load on each wheel: the static share, and what the accelerations move through the links (at once) and
		# the springs (as the body pitches and rolls)
		var ax_e := GEOM * ax - (1.0 - GEOM) * th / mx_th
		var ay_e := GEOM * ay + (1.0 - GEOM) * phi / mx_phi
		var dl := m * ax_e * hcg / L * 0.5
		var dlf := m * ay_e * hcg / (2.0 * tw2) * ROLL_F
		var dlr := m * ay_e * hcg / (2.0 * tw2) * (1.0 - ROLL_F)
		var n_fl := maxf(fzf - dl + dlf, 0.0)
		var n_fr := maxf(fzf - dl - dlf, 0.0)
		var n_rl := maxf(fzr + dl + dlr, 0.0)
		var n_rr := maxf(fzr + dl - dlr, 0.0)
		# each tyre's grip, less per unit of load the more it carries
		var c_fl := mu * n_fl * maxf(1.0 - LOAD_SENS * (n_fl / fzf - 1.0), 0.3)
		var c_fr := mu * n_fr * maxf(1.0 - LOAD_SENS * (n_fr / fzf - 1.0), 0.3)
		var c_rl := mu * REAR_MU * n_rl * maxf(1.0 - LOAD_SENS * (n_rl / fzr - 1.0), 0.3)
		var c_rr := mu * REAR_MU * n_rr * maxf(1.0 - LOAD_SENS * (n_rr / fzr - 1.0), 0.3)
		# --- the front tyres (rolling freely; the footbrake takes part of their grip)
		var fbf := fb_tot * (1.0 - lerpf(BRAKE_REAR, BRAKE_REAR * 0.6, slide)) * 0.5
		var vyf := vy + r * a
		var vx_l := u + r * tw2
		var vx_r := u - r * tw2
		var wxl := vx_l * cd + vyf * sd
		var wyl := -vx_l * sd + vyf * cd
		var bl := minf(fbf, c_fl * 0.95) * signf(wxl)
		var tl := _tyre(wxl, wyl, wxl, sqrt(maxf(c_fl * c_fl - bl * bl, 0.0)), TAN_F)
		var wxr := vx_r * cd + vyf * sd
		var wyr := -vx_r * sd + vyf * cd
		var br := minf(fbf, c_fr * 0.95) * signf(wxr)
		var tr := _tyre(wxr, wyr, wxr, sqrt(maxf(c_fr * c_fr - br * br, 0.0)), TAN_F)
		var fxl := -bl * cd - tl.y * sd
		var fyl := -bl * sd + tl.y * cd
		var fxr := -br * cd - tr.y * sd
		var fyr := -br * sd + tr.y * cd
		# --- the rear tyres, on one locked axle (a welded diff): each with the axle's tread speed wr
		var vyr := vy - r * b
		var rl := _tyre(vx_l, vyr, wr, c_rl, TAN_R)
		var rr := _tyre(vx_r, vyr, wr, c_rr, TAN_R)
		var fx_rear := rl.x + rr.x
		var kx := rl.z + rr.z
		# --- the engine and the clutch
		var xr := rpm / red
		var tq := maxf(1.0 - TQ_K * (xr - xpk) * (xr - xpk), 0.2)
		var fr := ENG_F0 + ENG_F1 * xr
		if rpm >= red_c:
			lim = true
		elif rpm < red_c * limdrop:
			lim = false
		var te := thr
		if lim or x[X_SHIFT] > SHIFT_T * 0.4:
			te = 0.0
		if A > 0.0:
			if drift:
				# the assist eases off the power as the angle passes the one asked for (looking ahead on the way it is going)
				var ahead := absb + sgb * dbeta * HOLD_LEAD
				te *= lerpf(1.0, clampf(1.0 - (ahead - tgt) / HOLD_SPAN, 0.1, 1.0), A * slide)
			elif not power_ask:
				# no drift asked for: it keeps the rear tyres under their grip (the slip along and across together)
				var vn := maxf(absf(u), V_FLOOR)
				var sxr := (wr - u) / (vn * KAPPA)
				var syr := (vy - r * b) / (vn * TAN_R)
				var sr := sqrt(sxr * sxr + syr * syr)
				te *= lerpf(1.0, clampf(1.0 - (sr - TC_SLIP) / 0.4, 0.0, 1.0), A)
		if rpm < idle * 1.05:
			te = maxf(te, clampf((idle * 1.05 - rpm) / (idle * 0.2), 0.0, 0.4))   # (the idle: it keeps itself running)
		var fe := pk * (te * (tq + fr) - fr)
		c = move_toward(c, c_want, h / (CLUTCH_OUT if c_want < c else CLUTCH_IN))
		# brakes on the rear axle: the handbrake, and the footbrake's share
		var fbr := (HB_FORCE * m * G if handbrake else 0.0) + fb_tot * lerpf(BRAKE_REAR, BRAKE_REAR * 0.6, slide)
		var we := rpm / kr   # (the engine's speed as a tread speed in this gear)
		var wr0 := wr
		if locked and c > 0.98:
			# engine and wheels turn together
			var wn := wr + h * (fe - fx_rear) / (mw + me + h * kx)
			var fc := fe - me * (wn - wr) / h   # (what the clutch passes)
			if absf(fc) > cap_c * c:
				locked = false
			else:
				wr = wn
				we = wn
		if not (locked and c > 0.98):
			locked = false
			var fcl := cap_c * c * signf(we - wr)
			if fcl > 0.0 and rpm < idle * 0.95:
				fcl *= clampf((rpm - idle * 0.8) / (idle * 0.15), 0.0, 1.0)   # (the clutch eases so the engine is not dragged under its idle)
			we += h * (fe - fcl) / me
			wr = wr + h * (fcl - fx_rear) / (mw + h * kx)
			if c > 0.98 and (we - wr) * signf(fcl) <= 0.0:
				var vc := (me * we + mw * wr) / (me + mw)
				we = vc
				wr = vc
				locked = true
		if fbr > 0.0:
			var mm := mw + (me if locked and c > 0.98 else 0.0)
			if wr > 0.0:
				wr = maxf(wr - h * fbr / mm, 0.0)
			if locked and c > 0.98:
				we = wr
		wr = maxf(wr, 0.0)
		if x[X_SHIFT] > 0.0 and c < 0.98:
			we += (maxf(wr, u) - we) * minf(1.0, h / 0.04)   # (through a gear change the revs are matched to the new gear at the road's speed)
		rpm = maxf(we * kr, 0.0)
		if locked and c > 0.98 and rpm < idle * 0.9 and ng > 1:
			locked = false   # (it would stall: the clutch slips)
			c = 0.5
		# the rear forces again at the new wheel speed
		if wr != wr0:
			rl = _tyre(vx_l, vyr, wr, c_rl, TAN_R)
			rr = _tyre(vx_r, vyr, wr, c_rr, TAN_R)
		# --- the body
		var dg := CarStats.drag(vv) * m / maxf(vv, 0.5)
		var fx := fxl + fxr + rl.x + rr.x - dg * u
		var fy := fyl + fyr + rl.y + rr.y - dg * vy
		var mz := a * (fyl + fyr) - b * (rl.y + rr.y) + tw2 * (fxl - fxr + rl.x - rr.x)
		var ky := tl.w + tr.w + rl.w + rr.w
		var kr2 := (tl.w + tr.w) * a * a + (rl.w + rr.w) * b * b
		var dr := mz / iz
		var wy := a_steer * (1.0 if drift else smoothstep(0.02, 0.08, absb))
		if wy > 0.0:
			# the assist steadies the yaw (help, not the tyres): it turns the car so the angle closes on the one asked for
			# (with no drift asked for: on a couple of degrees at most) at ANGLE_RATE, its integral taking up the tyres'
			# own steady pull
			var e_r := wc + ANGLE_RATE * (beta - (bt if drift else clampf(beta, -0.035, 0.035))) - r
			yi = clampf(yi + YAW_I * e_r * h * wy, -ymax, ymax)
			var help := clampf(YAW_P * e_r + yi, -ymax, ymax)
			var over := absb - MAX_ANG
			if over > 0.0:
				help += sgb * LIMIT_K * over
			dr += wy * help
			mz_help = maxf(mz_help, absf(wy * help) * iz)
		else:
			yi = move_toward(yi, 0.0, ymax * 4.0 * h)
		ax = fx / m
		ay = fy / m
		u += (ax + vy * r) * h
		vy += (ay - u * r) * h / (1.0 + h * ky / m)
		r += dr * h / (1.0 + h * kr2 / iz)
		yaw += r * h
		# --- the springs
		dphi += (ROLL_W * ROLL_W * (mx_phi * ay - phi) - 2.0 * SUSP_Z * ROLL_W * dphi) * h
		phi += dphi * h
		dth += (PITCH_W * PITCH_W * (-mx_th * ax - th) - 2.0 * SUSP_Z * PITCH_W * dth) * h
		th += dth * h
		lat_out = ay
		spin_out = (wr - u) / maxf(absf(u), 3.0)
		x[X_SHIFT] = maxf(x[X_SHIFT] - h, 0.0)
	# back to the game's terms
	v = sqrt(u * u + vy * vy)
	if v > top:
		u *= top / v
		vy *= top / v
		v = top
	p.v = v
	p.yaw = yaw
	p.yaw_rate = r
	p.steer = steer
	if v > 0.05:
		p.course = yaw + atan2(vy, u)
	x[X_PHI] = phi
	x[X_DPHI] = dphi
	x[X_TH] = th
	x[X_DTH] = dth
	x[X_AX] = ax
	x[X_AY] = ay
	x[X_C] = c
	x[X_LOCK] = 1.0 if locked else 0.0
	x[X_LIM] = 1.0 if lim else 0.0
	x[X_VL] = v
	x[X_YI] = yi
	x[X_LI] = li
	s.wr = wr
	s.rpm = rpm
	s.gear = gear
	s.throttle = thr
	s.clutch = c
	s.limiter = lim
	s.handbrake = handbrake
	s.lat = lat_out
	s.spin = clampf((spin_out - KAPPA) / 0.4, 0.0, 1.0)
	var b_out := wrapf(float(p.course) - yaw, -PI, PI)
	s.beta = b_out
	s.slide = smoothstep(0.06, 0.30, absf(b_out))
	s.roll = phi
	s.pitch = th
	s.assist_mz = mz_help


## The gear a driver would pick for a tread speed: the lowest that keeps the revs under `share` of the redline.
static func _gear_for(k: PackedFloat64Array, w: float, ng: int, share: float) -> int:
	for g in ng:
		if w <= k[K_V1 + g] * share:
			return g + 1
	return ng
