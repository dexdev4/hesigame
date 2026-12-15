class_name DriftModel
extends RefCounted
## The drift tune (a rare boss reward, or Settings › Dev › Drift mode): the player's car as a rear-wheel-drive drift
## car, worked out in fixed steps of 1/120 s (two a frame at 60 fps; a long frame takes longer steps, never more than
## MAX_SUB of them).
##
## The car: a rigid body on four wheels in the plane, with its speed along and across and its yaw rate. Every force on it
## comes from the four tyres and the air, and every turning moment from where those forces act: nothing else turns the
## car. Each tyre has its own load: the static share (the engine's place: front, mid or rear, from the car's blurb) plus
## what the accelerations move from axle to axle and side to side, part through the links at once and the rest as the
## body pitches and rolls on its springs (s.pitch, s.roll: damped, about 1.5 Hz), with the front's anti-roll bar taking
## more of the roll. A tyre's grip is its load times the car's grip, a little less per unit the more it carries (load
## sensitivity). Its force comes from one combined slip (how fast its tread runs against the road along it, and how far
## it slides across) on a Pacejka-shaped curve, and points against that slip, so driving, braking and sliding share one
## grip; sliding sideways, a tyre still pulls, so a car held in a slide is pulled round on an arc by its tyres and a
## drift on a straight road crosses it in a few seconds. The rear wheels are on one locked axle (a welded diff, as drift
## cars run) with a speed of their own (s.wr), worked out implicitly so it is steady at any step; the front wheels roll
## freely and steer, turned by a rack at most RACK_RATE rad/s to at most LOCK either way.
##
## The drivetrain: the engine's torque curve peaks where the car's own pull says (CarStats: a car that pulls hard from
## low revs peaks low) and its power is the car's own; six gears (one for an electric car) share the top speed, and the
## engine's spinning mass counts against the wheels in each. A clutch joins them: locked, engine and wheels turn as one;
## slipping, it passes at most CLUTCH_CAP of the engine's torque. The automatic box changes up near the redline (on the
## road's speed, not on wheelspin), down when the revs sag, and holds its gear while the car slides (and 1 s after); when
## the driver throws the car (the handbrake, a clutch kick, the hand hard over as the gas goes on or below POWER_V, a
## turn on the brakes) it drops to the gear whose redline the road speed is just under (ENTRY_X; POWER_X for a
## power-over), as a driver picking the drift gear would; a hand flicked over with the gas long held at highway speed is
## a lane change, and the box stays in its gear. The limiter cuts at the redline (hard or soft, from the car); an
## electric car's motor is capped at EV_HOLD times the speed it went into a slide at, where a held gear would put its
## limiter. **The handbrake (hb)** locks the rear wheels and takes the clutch out while it is pulled, so the engine revs
## free and never stalls, and drops it back 0.08 s after it is let go. **A clutch kick** is the phone's gesture for the
## clutch: back on the gas within KICK_WINDOW of a lift (at least KICK_MIN, out of at least KICK_PRE on the gas), with
## the wheel turned or the car already sliding a little: the clutch is held out for KICK_T while the engine flares, then
## dropped. **The footbrake (brk)** brakes all four wheels, more at the front.
##
## The drift assist (`assist`: 1 full, 0.5 light, 0 off) is a driver's hands and foot, never a hand on the car: it acts
## only through the front wheels' angle (on the same rack, no faster) and the throttle (0 .. 1 under the GAS button), as
## an expert sitting in the car would. Off: the hand is the steering (cmd x the span: in grip a span that grows with the
## grip and shrinks with speed, down to SPAN_MIN at top speed, counter-steering a slide up to the full lock) and GAS is
## full throttle. Full: once the car slides the virtual hands steer it: the front wheels point where the front of the car
## is going (the counter-steer a driver's hands let the wheel find) and either side of that to bring the slip angle to
## the one the player asks for (`aim`: the hand off, AIM_HOLD with GAS held; the hand into the slide, more; the hand the
## other way, less (the counter-steer opened); turned right through to the other lock and held there (SWAP_HAND for
## SWAP_HOLD), the same on the other side, which swings the car over; GAS off, none: it straightens); a car coming round
## into a slide the player asked for (thrown in, or swung over) they let carry its momentum all the way (SWING_K), a
## slide nobody asked for they ease in. A slide is asked for while it goes on from a throw (the handbrake, a clutch kick,
## a power-over: X_ASK remembers it for ASK_HOLD after the slide drops under ASK_SLIDE); a slide that just happens (a
## lane change at speed, a knock) the hands catch and drive out of, and only one already past BIG_LO they gather up into
## a drift rather than fight. Below CRAWL_HI the hands and foot hand the car back to the player (none at CRAWL_LO), so a
## slow car is never held sideways. The virtual foot, while GAS is held, feathers the throttle to keep the rear wheels
## spinning enough to hold that angle (more throttle, more angle): it lifts while the car swings across from one side to
## the other and comes back in to catch it; on the grip it keeps the rear tyres under their grip (traction control)
## unless the player has just thrown the car. Light: the same hands slower and weaker, with the player's own hand added
## on top and the side always the one the car slides to (so the hand does more of the work), and the foot only easing the
## throttle once the angle runs well past the aim. Nothing here turns the car but the tyres: s.assist_mz (the yaw moment
## from anything but the tyres and the air) is always 0.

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
const SUSP_Z := 0.6         # their damping (a share of critical: the body settles a beat after each swing, on its springs)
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
const LOCK := 1.05          # rad (60 degrees): the steering angle kit's full lock
const RACK_RATE := 5.0      # rad/s: the fastest the front wheels turn (the wheel let spin through the hands)
const HAND_LOCK := 0.85     # rad (49 degrees): the hand's full travel counter-steering a slide (the hands can go to LOCK)
const GRIP_SPAN := 1.6      # in grip, the hand's full travel asks for this much more turn than the tyres can give ...
const R_HAND := 9.0         # ... and with the assist on, at a crawl, no tighter a turn than this (m): a hand hard over
                            # changes lanes at 5 m/s rather than turning the car round in its length
const SPAN_MIN := 0.006     # rad: the least it asks for (at top speed: 0.34 degrees of front wheel)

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
const ENTRY_X := 0.95       # thrown into a slide, it picks the lowest gear that keeps the revs at the road speed under
                            # this share of the redline ...
const POWER_X := 0.88       # ... and for a power-over (the wheel hard over on the gas), under this share (only with the
const POWER_V := 25.0       # gas just pressed, or below this speed, m/s: a hand hard over in a lane change at speed with
                            # GAS held is not a power-over)
const LIM_HARD := 0.95      # a hard limiter cuts until the revs fall to this share (a soft one: LIM_SOFT)
const LIM_SOFT := 0.975
const EV_HOLD := 1.25       # an electric car in a slide: the motor capped at this many times the speed it went in at
const THR_TAU := 0.07       # s: the throttle follows the foot this quickly
const HB_FORCE := 1.2       # the handbrake's hold on the rear wheels, in g of the car's weight (it locks them)
const BRAKE_REAR := 0.32    # the footbrake's share on the rear wheels
const KICK_WINDOW := 0.3    # s: back on the gas this soon after a lift is a clutch kick ...
const KICK_T := 0.12        # ... the clutch held out this long while the engine flares, then dropped ...
const KICK_HAND := 0.4      # ... with the wheel turned at least this far (or the car sliding a little) ...
const KICK_BETA := 0.35     # ... and the car not already well sideways (rad: 20 degrees) ...
const KICK_GAP := 0.6       # ... and not within this long (s) of the last one; the lift at least KICK_MIN (s) out of a
const KICK_MIN := 0.08      # stretch on the gas of at least KICK_PRE (s): quick taps to hold a speed are not a kick
const KICK_PRE := 0.3
const CLUTCH_OUT := 0.03    # s the clutch takes to come out ...
const CLUTCH_IN := 0.08     # ... and to go back in

# ---------------------------------------------------------------- the driver's hands and foot (the assist, 0 .. 1)
const AIM_HOLD := 0.6       # rad (34 degrees): the slip angle the hands and foot hold with GAS held and the hand off ...
const AIM_INTO := 0.18      # ... this much more with the hand hard into the slide ...
const AIM_TRIM := 0.2       # ... and either side of AIM_HOLD by this much for the hand's first half of travel (analog)
const HAND_SWAP := 0.75     # the hand past this into the slide: more angle (AIM_INTO); hard over on a throw (X_TT)
const SWAP_HAND := 0.85     # the hand turned the other way past this (near the other lock) ...
const SWAP_HOLD := 0.2      # ... and held there this long (s): the same angle on the other side (a transition). A driver
                            # swings a car over by turning the wheel right through to the other lock, not by a correction
                            # or a flick of the finger: less, or shorter, only opens the counter-steer and narrows the slide
const PLAN_T := 1.0         # s: once asked for, the driver goes on with the swing for up to this long after the hand lets
                            # go, until the car is over (its momentum carries it through)
const SLIDE_LO := 0.05      # rad: the hands take the wheel from the player as the slip angle grows from this ...
const SLIDE_HI := 0.14      # ... to this
const WANT_LO := 0.14       # rad: a slide the hand is not steering into is held only once past this ...
const WANT_HI := 0.26       # ... fully past this (a smaller one, they catch: back to the grip)
const ASK_SLIDE := 0.1      # rad: a drift the player asked for stays asked while the car slides at least this much ...
const ASK_HOLD := 0.5       # ... and this long (s) after (a swing crosses the middle in 0.1 to 0.3 s); a slide that
                            # comes of nothing the player did to ask for one (a lane change on the gas, a knock) is caught
const BIG_LO := 0.5         # rad: a slide nobody asked for that has got past this (a knock) the driver gathers up as a
const BIG_HI := 0.8         # drift (past BIG_HI wholly: hands and foot as in a drift), easing it back to the grip as it
                            # comes down
const CRAWL_LO := 7.0       # m/s: the driver lets a drift go as the car slows from CRAWL_HI to this (straightens it and
const CRAWL_HI := 11.0      # drives off, rather than crawl along sideways)
const HB_WANT := 0.4        # s: after the handbrake the slide it starts is wanted this long, from the start ...
const THROW_WANT := 0.7     # ... and after a clutch kick or a throw (the gas pressed again after a lift, at most
const THROW_LIFT := 1.0     # THROW_LIFT, with the hand hard over) this long: the car takes longer to come round
const LEAD := 0.22          # s: the hands read the slip angle this far ahead on the way it is going (which side it is on) ...
const FOOT_LEAD := 0.4      # ... and the foot this far (it is on the gas only while the angle ahead is short of the aim)
const HAND_D := 0.35        # rad of front-wheel angle (on top of the counter-steer) per rad/s the slip angle turns off the
                            # rate the hands want: which brings it to the aim at HAND_K per s near it, and from further
const HAND_K := 4.0         # off at no more than the rate the tyres can stop in time (HAND_ACC rad/s², and no more than
const HAND_ACC := 5.0       # HAND_RATE)
const HAND_RATE := 3.5
const SWING_K := 8.0        # while the car comes round into a slide the player asked for (swung over from the other side,
const SWING_ACC := 9.0      # or thrown in, once the handbrake is let go) the hands let it come at these instead, until it
                            # is there (SWING_AT of the aim, or SWING_T s): quick, so the car carries its momentum through
const SWING_AT := 0.9       # a swing and into the slide instead of being eased the last few degrees (a catch, a knock,
const SWING_T := 1.2        # a slide nobody asked for: the slower HAND_K, HAND_ACC)
const FRONT_SLIP := 0.2     # rad: the hands keep the front tyres within this of where the front of the car is going (a
                            # little past their peak): more lock only turns their force backwards ...
const FRONT_SLIP_CATCH := 0.12   # ... and within this catching a slide that grows (the rear tyres do the rest: what the
                                 # front takes off the swing pushes the car back the way it came)
const FRONT_SLIP_SWING := 0.05   # ... and this while the car still slides the old way on a swing over: the lift and the
                                 # rear tyres' grip start the swing, the front only follows it
const FOOT_K := 2.5         # the throttle per rad the slip angle (ahead) is short of the aim ...
const FOOT_I := 1.5         # ... and its integral (per rad s): the foot finds the throttle that holds the car
const FOOT_LO := 0.15       # the least throttle the foot holds in a slide on the gas (less only to swing it across)
const GAS_UP := 0.08        # s: the drift asked for follows GAS on this quickly ...
const GAS_DOWN := 0.45      # ... and goes off it this slowly (a short lift in a transition keeps the drift asked for)
const TC_SLIP := 0.85       # on the grip the foot keeps the rear tyres' slip (along and across) under this share of their peak
const LIGHT_HANDS := 0.55   # light assist: its hands hold the wheel (all of it let go, this share with the player's hand on it) ...
const LIGHT_D := 0.0        # ... off the gas they catch the car alone, slower to stop the swing ...
const LIGHT_RACK := 0.6     # ... turning the wheel at most this share as fast ...
const LIGHT_EASE := 0.3     # ... and its foot easing the throttle only past the aim by this (rad), to no less than LIGHT_FLOOR
const LIGHT_FLOOR := 0.45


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
enum {X_PHI, X_DPHI, X_TH, X_DTH, X_AX, X_AY, X_C, X_LOCK, X_SHIFT, X_THS, X_BRK, X_GOFF, X_KICK, X_HBT, X_VL, X_LIM,
	X_SINCE, X_GASP, X_SLT, X_KT, X_GON, X_GONP, X_EVC, X_FI, X_TT, X_PLAN, X_PLT, X_SW, X_SWT, X_ASK, X_SWH, X_COUNT}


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
		x[X_GOFF] = 0.0
		x[X_VL] = -1.0
		x[X_SINCE] = 9.0
		x[X_KT] = 9.0
		x[X_TT] = 9.0
		x[X_SLT] = 9.0
		x[X_FI] = 0.5
		x[X_PLT] = 9.0
		x[X_SWT] = 9.0
		x[X_ASK] = 9.0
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


## True while the slide the car is in is one the driver asked for (thrown in, or going on from one: X_ASK).
static func asked(s: Dictionary) -> bool:
	var x: PackedFloat64Array = s.get("_x", PackedFloat64Array())
	return x.size() > X_ASK and x[X_ASK] < ASK_HOLD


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
## from anything but the tyres and the air: always 0 here (the assist steers and works the throttle, nothing more).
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
		x[X_FI] = 0.5
		x[X_PLAN] = 0.0
		x[X_SW] = 0.0
		x[X_SWH] = 0.0
	# the pedals
	x[X_BRK] = move_toward(x[X_BRK], 1.0 if brk else 0.0, dt / 0.08)
	var handbrake := hb and v > 3.0
	x[X_HBT] = 0.0 if handbrake else x[X_HBT] + dt
	# (the drift asked for follows GAS: on quickly, off slowly, so the lift of a transition keeps it)
	x[X_THS] += ((1.0 if gas else 0.0) - x[X_THS]) * (1.0 - exp(-dt / (GAS_UP if gas else GAS_DOWN)))
	# the clutch kick: a short, deliberate lift (KICK_MIN .. KICK_WINDOW) out of a stretch on the gas (KICK_PRE), at speed,
	# with the wheel turned or the car sliding a little: the clutch stays out while the engine flares, then drops
	x[X_KT] += dt
	var absb0 := absf(beta)
	if gas and x[X_GASP] < 0.5 and x[X_GOFF] >= KICK_MIN and x[X_GOFF] < KICK_WINDOW and x[X_GONP] >= KICK_PRE and v > 8.0 \
			and (absf(cmd) > KICK_HAND or absb0 > 0.1) and absb0 < KICK_BETA and x[X_KT] > KICK_GAP:
		x[X_KICK] = KICK_T
		x[X_KT] = 0.0
	# a throw: the gas pressed again after a lift (a kick, a feint, a turn on the brakes) with the hand hard over
	x[X_TT] += dt
	if x[X_KICK] >= KICK_T or (gas and x[X_GASP] < 0.5 and x[X_GOFF] >= KICK_MIN and x[X_GOFF] < THROW_LIFT and absf(cmd) > HAND_SWAP and v > 8.0):
		x[X_TT] = 0.0
	if gas:
		x[X_GON] += dt
	elif x[X_GASP] > 0.5:
		x[X_GONP] = x[X_GON]   # (how long the gas was held before this lift)
		x[X_GON] = 0.0
	x[X_GOFF] = 0.0 if gas else x[X_GOFF] + dt
	x[X_GASP] = 1.0 if gas else 0.0
	x[X_KICK] = maxf(x[X_KICK] - dt, 0.0)
	# the gearbox: an automatic that holds its gear while the car slides (and 1 s after), and drops to the drift gear
	# when the driver throws the car
	var sliding := absb0 > 0.12 or x[X_HBT] < 0.5
	var power := gas and absf(cmd) > 0.7 and (x[X_GON] < 0.3 or v < POWER_V)
	var thrown := x[X_SLT] > 0.3 and v > 8.0 and (handbrake or x[X_KICK] > 0.0 or (brk and absf(cmd) > 0.5) or power)
	x[X_SLT] = 0.0 if sliding else x[X_SLT] + dt
	x[X_SINCE] += dt
	if x[X_SHIFT] <= 0.0 and (x[X_SINCE] > 0.4 or thrown):
		var to := gear
		var xr0 := rpm / red
		var vg0 := k[K_V1 + gear - 1]   # (it changes up on the road's speed, not on wheelspin: spinning, it bounces off the limiter)
		if thrown:
			to = _gear_for(k, v, ng, POWER_X if power and not handbrake and not brk else ENTRY_X)
		if to == gear and x[X_SINCE] > 0.4:
			if gear < ng and minf(wr, u * 1.1) / vg0 >= UP_X and gas and x[X_SLT] > 1.0:
				to = gear + 1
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
	if x[X_SLT] <= 0.0 and x[X_EVC] <= 0.0:
		x[X_EVC] = v
	elif x[X_SLT] > 1.0:
		x[X_EVC] = 0.0
	var red_c := minf(red, x[X_EVC] * EV_HOLD * kr) if ng == 1 and x[X_EVC] > 0.0 else red
	# the steering's span for the player's hand: in grip up to GRIP_SPAN the turn the tyres can give; counter-steering a
	# slide, at a crawl or with the handbrake pulled the full lock
	var span := clampf(atan(mu * G * L / maxf(v * v, 1.0)) * GRIP_SPAN, SPAN_MIN, LOCK)
	if A > 0.0:
		span = minf(span, atan(L / R_HAND))
	# the driver (assist): how hard its hands work, how fast they turn the wheel
	var rack := RACK_RATE * (1.0 if A >= 0.75 or A <= 0.0 else LIGHT_RACK)
	var full := A >= 0.75
	var phi := x[X_PHI]
	var dphi := x[X_DPHI]
	var th := x[X_TH]
	var dth := x[X_DTH]
	var ax := x[X_AX]
	var ay := x[X_AY]
	var c := x[X_C]
	var locked := x[X_LOCK] > 0.5
	var fi := x[X_FI]
	var fb_tot := k[K_BRAKE] * m * x[X_BRK]
	var gas_s := x[X_THS]
	var thrown_now := x[X_HBT] < HB_WANT or x[X_TT] < THROW_WANT
	var n := clampi(ceili(dt * SUB_HZ - 0.0001), 1, MAX_SUB)
	var h := dt / float(n)
	var mx_phi := k[K_ROLL]
	var mx_th := k[K_PITCH]
	var lat_out := 0.0
	var spin_out := 0.0
	var thr_a := 1.0 - exp(-h / THR_TAU)
	for _i in n:
		var vv := sqrt(u * u + vy * vy)
		beta = atan2(vy, u)
		var absb := absf(beta)
		var uu := maxf(absf(u), 0.5)
		var front_dir := atan2(vy + a * r, uu)   # (where the front axle is going, against the nose)
		var bs := atan2(vy - r * b, uu)   # (the rear axle's slip angle: the slide the driver feels; in a tight turn at a crawl the
		                                  # CG's own angle is only the turn's geometry)
		# how fast the slip angle is turning (from the last accelerations)
		var dbeta := (u * (ay - u * r) - vy * (ax + vy * r)) / maxf(vv * vv, 1.0)
		# --- the player's hand on the wheel
		var open := maxf(smoothstep(0.06, 0.30, absf(bs)) if cmd * bs > 0.0 else 0.0, 0.6 if x[X_HBT] < 0.3 else 0.0)
		var want := cmd * lerpf(span, HAND_LOCK, open)   # (the hand's counter-steer opens up as the car slides; steering into a slide it stays the grip's)
		# --- the driver's hands (the assist): once the car slides they take the wheel (full), or help it (light)
		var aim := 0.0
		var dmode := 0.0   # (how much the drift is wanted: 0 straighten it, 1 hold it)
		var side := 0.0    # (which way the car is meant to turn: + right, the slip angle then -)
		if A > 0.0:
			var bp := bs + dbeta * LEAD
			var s_car := -signf(bp) if absf(bp) > 0.02 else 0.0
			side = s_car
			var mag := AIM_HOLD
			# a drift the player asked for: thrown in just now (the handbrake, a kick, a throw), or one that has gone on
			# sliding since (through a swing's crossing too: ASK_HOLD); a slide nobody asked for (a lane change on the gas,
			# a knock) the driver catches, back to the grip
			if thrown_now or (x[X_ASK] < ASK_HOLD and absf(bs) > ASK_SLIDE):
				x[X_ASK] = 0.0
			else:
				x[X_ASK] += h
			var asked := x[X_ASK] < ASK_HOLD
			# the driver's plan: the hand hard over into this slide asks for more angle (or, the car running straight, a
			# slide that way); turned through to the other lock and held there (SWAP_HAND for SWAP_HOLD) it asks to swing
			# the car over. The driver carries a plan through for PLAN_T once the hand lets go, or till the car is there.
			# The hand the other way short of that only opens the counter-steer: the slide narrows (AIM_TRIM, below)
			x[X_SWH] = x[X_SWH] + h if full and asked and s_car != 0.0 and cmd * s_car < -SWAP_HAND else 0.0
			if full and asked and ((absf(cmd) > HAND_SWAP and cmd * s_car >= 0.0) or x[X_SWH] >= SWAP_HOLD):
				x[X_PLAN] = signf(cmd)
				x[X_PLT] = 0.0
			else:
				x[X_PLT] += h
			if x[X_PLAN] != 0.0 and (not asked or x[X_PLT] > PLAN_T or (x[X_PLAN] == s_car and absf(bp) > WANT_HI and absf(bs) > WANT_LO and bs * x[X_PLAN] < 0.0)):
				x[X_PLAN] = 0.0   # (over: the car slides the new way, not only heading that way)
			if not asked:
				x[X_SW] = 0.0
			# (the car coming round into a slide asked for, full: swung over from the other side, or just thrown in)
			x[X_SWT] += h
			if full and x[X_PLAN] != 0.0 and x[X_PLAN] == -s_car:
				x[X_SW] = x[X_PLAN]
				x[X_SWT] = 0.0
			elif full and thrown_now and not handbrake and s_car != 0.0 and x[X_SW] == 0.0 and x[X_SWT] > 1.0:
				x[X_SW] = s_car
				x[X_SWT] = 0.0
			if full and x[X_PLAN] != 0.0 and x[X_SW] == x[X_PLAN] and cmd * x[X_PLAN] < 1.0:
				# (the hand let go mid-swing: the driver carries the turn through, the wheel held over the new way, until the
				# car is over; through the crossing, where the car runs straight, that turn is what swings it on)
				var o2 := smoothstep(0.06, 0.30, absf(bs)) if x[X_PLAN] * bs > 0.0 else 0.0
				want = x[X_PLAN] * lerpf(span, HAND_LOCK, o2)
			if x[X_PLAN] != 0.0:
				side = x[X_PLAN]
				mag += AIM_INTO * clampf((absf(cmd) - HAND_SWAP) / (1.0 - HAND_SWAP), 0.0, 1.0) if side == s_car and cmd * side > 0.0 and x[X_SW] == 0.0 else 0.0   # (more angle once the swing has landed)
			elif full and s_car != 0.0:
				mag += AIM_TRIM * clampf(cmd * s_car / HAND_SWAP, -1.0, 1.0)   # (the counter-steer opened all the way short of a swing:
				                                                                # the slide narrows to AIM_HOLD - AIM_TRIM, never out of it)
			elif s_car == 0.0 and absf(cmd) > 0.3:
				side = signf(cmd)
			# wanted: a slide asked for, past WANT_LO .. WANT_HI (either side: the other side swung to out of it), one just
			# thrown with the handbrake, a kick or a feint at once; all only with GAS held (off it the hands straighten the
			# car). A smaller one, or one nobody asked for, they catch: on the grip the driver keeps the car on the grip
			var wanted := 0.0
			if side != 0.0 and s_car != 0.0:
				wanted = smoothstep(WANT_LO, WANT_HI, absf(bp)) if asked else smoothstep(BIG_LO, BIG_HI, absf(bp))
			if thrown_now and side != 0.0:
				wanted = 1.0
			# (at a crawl the driver lets the drift go: below CRAWL_HI the hands straighten the car and drive it off)
			dmode = wanted * gas_s * smoothstep(CRAWL_LO, CRAWL_HI, vv)
			aim = -side * mag * dmode
			var sl := smoothstep(SLIDE_LO, SLIDE_HI, absf(bs))
			if sl > 0.0:
				# the hands: the front wheels where the front of the car is going, and either side of that as the slip
				# angle turns slower or faster than the rate that brings it to the aim (the light hands, off the gas, only
				# the first: the counter-steer a loose grip on the wheel lets it find)
				var e := bs - aim
				if x[X_SW] != 0.0 and (x[X_SWT] > SWING_T or gas_s < 0.5 or (-signf(bs) == x[X_SW] and absf(bs) > absf(aim) * SWING_AT)):
					x[X_SW] = 0.0
				var hk := SWING_K if x[X_SW] != 0.0 else HAND_K
				var ha := SWING_ACC if x[X_SW] != 0.0 else HAND_ACC
				var rate := -signf(e) * minf(minf(hk * absf(e), sqrt(2.0 * ha * absf(e))), HAND_RATE)
				var corr := HAND_D * (dbeta - rate) * (1.0 if full else lerpf(LIGHT_D, 1.0, dmode))
				var fs := FRONT_SLIP
				if corr * bs > 0.0:
					fs = FRONT_SLIP_SWING if side * bs > 0.0 else (FRONT_SLIP_CATCH if dbeta * bs > 0.0 else FRONT_SLIP)
				var d_hands := front_dir + clampf(corr, -fs, fs)
				# (light: the player's hand keeps its share counter-steering, or with the drift wanted; steering into a slide
				# lifted off from, the hands take the wheel)
				var share := smoothstep(0.1, 0.5, absf(cmd)) * (1.0 - (smoothstep(0.1, 0.3, absf(bs)) if cmd * bs < 0.0 else 0.0) * (1.0 - dmode))
				want = lerpf(want, d_hands, sl * (1.0 if full else lerpf(1.0, LIGHT_HANDS, share)))
		steer = move_toward(steer, clampf(want, -LOCK, LOCK), rack * h)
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
		var slide := smoothstep(0.06, 0.30, absb)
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
		# --- the foot on the throttle: GAS as it is (off), or the driver's foot (the assist)
		var foot := 1.0 if gas else 0.0
		if gas and A > 0.0:
			var vn := maxf(absf(u), V_FLOOR)
			var sxr := (wr - u) / (vn * KAPPA)
			var syr := vyr / (vn * TAN_R)
			var srr := sqrt(sxr * sxr + syr * syr)   # (the rear tyres' combined slip, 1 at their peak)
			# on the grip: traction control (not just after the handbrake or a kick, nor once a slide is wanted)
			var tc := clampf(1.0 - (srr - TC_SLIP) / 0.4, 0.0, 1.0)
			var tc_w := (1.0 - dmode) * (0.0 if thrown_now else 1.0) * (1.0 if full else 0.5)
			foot = lerpf(1.0, tc, tc_w)
			if dmode > 0.0 and side != 0.0:
				var ba := -(bs + dbeta * FOOT_LEAD) * side   # (the slip angle ahead, on the side wanted: + there)
				var err := absf(aim) - ba
				if full:
					# the expert foot: on the gas to hold the angle, finding the throttle that does (its integral); off it
					# while the car swings across from the other side
					fi = clampf(fi + FOOT_I * err * h, FOOT_LO, 1.0)
					var fd := clampf(fi + FOOT_K * err, FOOT_LO, 1.0)
					if -bs * side < -0.05 and ba < 0.1:
						fd = 0.0
					foot = lerpf(foot, fd, dmode)
				else:
					foot = minf(foot, lerpf(1.0, clampf(1.0 - (ba - absf(aim) - LIGHT_EASE) / 0.2, LIGHT_FLOOR, 1.0), dmode))
		thr += (foot - thr) * thr_a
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
		# --- the body: the tyres' forces and moments and the air's drag, nothing else
		var dg := CarStats.drag(vv) * m / maxf(vv, 0.5)
		var fx := fxl + fxr + rl.x + rr.x - dg * u
		var fy := fyl + fyr + rl.y + rr.y - dg * vy
		var mz := a * (fyl + fyr) - b * (rl.y + rr.y) + tw2 * (fxl - fxr + rl.x - rr.x)
		var ky := tl.w + tr.w + rl.w + rr.w
		var kr2 := (tl.w + tr.w) * a * a + (rl.w + rr.w) * b * b
		ax = fx / m
		ay = fy / m
		u += (ax + vy * r) * h
		vy += (ay - u * r) * h / (1.0 + h * ky / m)
		r += mz / iz * h / (1.0 + h * kr2 / iz)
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
	x[X_FI] = fi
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
	s.assist_mz = 0.0


## The gear a driver would pick for a tread speed: the lowest that keeps the revs under `share` of the redline.
static func _gear_for(k: PackedFloat64Array, w: float, ng: int, share: float) -> int:
	for g in ng:
		if w <= k[K_V1 + g] * share:
			return g + 1
	return ng
