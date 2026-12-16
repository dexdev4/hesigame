class_name RoadCurve
extends RefCounted
## The bends of a highway. The game is played on the road's own terms (a car's z is how far along the road it is, its x
## how far across), so traffic, bosses, scoring and crashes never see the bends; what does is the picture and the
## player's car. Each highway has its own fixed run of bends (the same every time it is driven, from its number): long
## straights, then a sweep left or right of 550 m to 1.5 km radius, eased in and out along a transition curve (a clothoid,
## where the curvature grows steadily, as real highways are laid out) so the wheel goes on and comes off gradually.
##
## The curvature along the road is piecewise linear: knots of (distance, curvature), straight between them.
## `table()` works out, for the player's place on the road, where the road goes from 400 m behind to 1.6 km ahead:
## for every SAMPLE metres along it, the centre line's place and heading in the view, where the player's spot is the
## origin and the road there points down -z. The world is bent to it on screen (shaders/bend.gdshaderinc for the
## scenery, `xform` for cars and signs), and the far mountains turn by `heading` (the road's total turn so far).

const SAMPLE := 16.0       # m between the bend table's samples
const BEHIND := 400.0      # m of road behind the player it covers...
const COUNT := 126         # ...and this many samples (to 1.6 km ahead)
const R_MIN := 550.0       # m: the tightest bend (a mountain interstate's)
const R_MAX := 1500.0      # m: the gentlest
const START_STRAIGHT := 1500.0   # m: the start of a highway is straight

var _s: PackedFloat32Array = PackedFloat32Array()   # knots: distance along the road...
var _k: PackedFloat32Array = PackedFloat32Array()   # ...curvature there (1/m, + bends to the right)
var _h: PackedFloat32Array = PackedFloat32Array()   # ...and the heading the road has turned through by then
var on := true


## The bends of highway `route`, laid out over `length` metres (and a little beyond, so the view past the end has road).
static func build(route: int, length: float) -> RoadCurve:
	var rc := RoadCurve.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (route + 1) + 17
	var s := 0.0
	rc._knot(0.0, 0.0)
	s = START_STRAIGHT
	rc._knot(s, 0.0)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var end := length + 4000.0
	while s < end:
		var r := rng.randf_range(R_MIN, R_MAX)
		var k := side / r
		var ease := rng.randf_range(160.0, 320.0)        # the transition in and out
		var arc := rng.randf_range(200.0, 850.0)         # the part at full curvature
		s += ease
		rc._knot(s, k)
		s += arc
		rc._knot(s, k)
		s += ease
		rc._knot(s, 0.0)
		s += rng.randf_range(350.0, 1500.0)              # the straight after it
		rc._knot(s, 0.0)
		side = -side if rng.randf() < 0.7 else side        # (mostly the other way next time: the road weaves)
	return rc


## A road with no bends (menus, the tutorial, tests).
static func straight() -> RoadCurve:
	var rc := RoadCurve.new()
	rc._knot(0.0, 0.0)
	rc._knot(1.0e7, 0.0)
	rc.on = false
	return rc


func _knot(s: float, k: float) -> void:
	var h := 0.0
	var n := _s.size()
	if n > 0:
		h = _h[n - 1] + (s - _s[n - 1]) * (k + _k[n - 1]) * 0.5
	_s.append(s)
	_k.append(k)
	_h.append(h)


func _seg(s: float) -> int:
	# the knot at or before s (binary search)
	var lo := 0
	var hi := _s.size() - 1
	if s <= _s[0]:
		return 0
	if s >= _s[hi]:
		return hi
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if _s[mid] <= s:
			lo = mid
		else:
			hi = mid
	return lo


## The road's curvature at distance s (1/m; + bends to the right).
func curvature(s: float) -> float:
	var i := _seg(s)
	if i >= _s.size() - 1 or s <= _s[0]:
		return _k[i]
	return lerpf(_k[i], _k[i + 1], (s - _s[i]) / maxf(_s[i + 1] - _s[i], 0.001))


## How far the road has turned by distance s (rad, + to the right).
func heading(s: float) -> float:
	var i := _seg(s)
	if s <= _s[0]:
		return 0.0
	var ds := s - _s[i]
	if i >= _s.size() - 1:
		return _h[i] + ds * _k[i]
	var k1 := lerpf(_k[i], _k[i + 1], ds / maxf(_s[i + 1] - _s[i], 0.001))
	return _h[i] + ds * (_k[i] + k1) * 0.5


## The bend table for the player at road distance s0: COUNT samples, from BEHIND metres behind, each (x, z, heading)
## of the centre line in the view (origin at s0, the road there along -z). Packed as RGBA floats (a, the fourth, unused).
## One pass along the knots (the headings every half sample, then the midpoint rule outwards from the player); on a
## straight stretch it is just the straight table.
var _hh := PackedFloat32Array()


func table(s0: float, out: PackedFloat32Array) -> bool:   # (true if the stretch is straight)
	if out.size() != COUNT * 4:
		out.resize(COUNT * 4)
	var i0 := int(BEHIND / SAMPLE)   # the sample at the player
	var start := s0 - BEHIND
	var end := start + (COUNT - 1) * SAMPLE
	var straight := not on
	if not straight:
		straight = true
		var ka := _seg(start)
		var kb := mini(_seg(end) + 1, _s.size() - 1)
		for k in range(ka, kb + 1):
			if _k[k] != 0.0:
				straight = false
				break
	if straight:
		for i in COUNT:
			out[i * 4] = 0.0
			out[i * 4 + 1] = -(i - i0) * SAMPLE
			out[i * 4 + 2] = 0.0
			out[i * 4 + 3] = 0.0
		return true
	# the road's heading every half sample, relative to the player's spot
	var n2 := (COUNT - 1) * 2 + 1
	if _hh.size() != n2:
		_hh.resize(n2)
	var idx := _seg(start)
	var last := _s.size() - 1
	var half := SAMPLE * 0.5
	for j in n2:
		var sj := start + j * half
		while idx < last and _s[idx + 1] <= sj:
			idx += 1
		var ds := sj - _s[idx]
		if idx >= last or sj < _s[0]:
			_hh[j] = _h[idx] + maxf(ds, 0.0) * _k[idx]
		else:
			var k1 := lerpf(_k[idx], _k[idx + 1], ds / maxf(_s[idx + 1] - _s[idx], 0.001))
			_hh[j] = _h[idx] + ds * (_k[idx] + k1) * 0.5
	var h0 := _hh[i0 * 2]
	out[i0 * 4] = 0.0
	out[i0 * 4 + 1] = 0.0
	out[i0 * 4 + 2] = 0.0
	out[i0 * 4 + 3] = 0.0
	var x := 0.0
	var z := 0.0
	for i in range(i0 + 1, COUNT):   # ahead
		var hm := _hh[i * 2 - 1] - h0
		x += SAMPLE * sin(hm)
		z -= SAMPLE * cos(hm)
		out[i * 4] = x
		out[i * 4 + 1] = z
		out[i * 4 + 2] = _hh[i * 2] - h0
		out[i * 4 + 3] = 0.0
	x = 0.0
	z = 0.0
	for i in range(i0 - 1, -1, -1):   # behind
		var hm := _hh[i * 2 + 1] - h0
		x -= SAMPLE * sin(hm)
		z += SAMPLE * cos(hm)
		out[i * 4] = x
		out[i * 4 + 1] = z
		out[i * 4 + 2] = _hh[i * 2] - h0
		out[i * 4 + 3] = 0.0
	return false


## Where a point at view position p (x across, z = minus the distance ahead) lands on the bent road, and the heading
## there, from a table made by `table`: [Vector3 position, heading]. The same sums as shaders/bend.gdshaderinc.
static func bend_point(tab: PackedFloat32Array, p: Vector3) -> Array:
	var f := (-p.z + BEHIND) / SAMPLE
	var fi := clampf(floorf(f), 0.0, COUNT - 2)
	var t := f - fi
	var i := int(fi)
	var x := 0.0
	var z := 0.0
	var h := 0.0
	if f < 0.0 or f > COUNT - 1:
		# past the table: carry on straight along its last heading
		var e := 0 if f < 0.0 else COUNT - 1
		var de := (f - e) * SAMPLE
		h = tab[e * 4 + 2]
		x = tab[e * 4] + de * sin(h)
		z = tab[e * 4 + 1] - de * cos(h)
	else:
		x = lerpf(tab[i * 4], tab[i * 4 + 4], t)
		z = lerpf(tab[i * 4 + 1], tab[i * 4 + 5], t)
		h = lerpf(tab[i * 4 + 2], tab[i * 4 + 6], t)
	var c := cos(h)
	var s := sin(h)
	return [Vector3(x + p.x * c, p.y, z + p.x * s), h]


## A transform at view position (car, sign) moved onto the bent road: placed where its origin lands and turned with
## the road there. (The sums of bend_point, without making an array: it is done for every car, every frame.)
static func xform(tab: PackedFloat32Array, t: Transform3D) -> Transform3D:
	var p := t.origin
	var f := (-p.z + BEHIND) / SAMPLE
	var x := 0.0
	var z := 0.0
	var h := 0.0
	if f < 0.0 or f > COUNT - 1:
		var e := 0 if f < 0.0 else COUNT - 1
		var de := (f - e) * SAMPLE
		h = tab[e * 4 + 2]
		x = tab[e * 4] + de * sin(h)
		z = tab[e * 4 + 1] - de * cos(h)
	else:
		var i := mini(int(f), COUNT - 2)
		var w := f - i
		var j := i * 4
		x = tab[j] + (tab[j + 4] - tab[j]) * w
		z = tab[j + 1] + (tab[j + 5] - tab[j + 1]) * w
		h = tab[j + 2] + (tab[j + 6] - tab[j + 2]) * w
	var c := cos(h)
	var s := sin(h)
	return Transform3D(Basis(Vector3.UP, -h) * t.basis, Vector3(x + p.x * c, p.y, z + p.x * s))
