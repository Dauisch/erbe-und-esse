extends RefCounted
## Stadtgenerator (reine Logik, ohne Grafik). Regeln: docs/stadtgenerator.md.
## Ergebnis ist ein Dictionary mit Straßen, Häusern, Sonderbauten, Feldern und Bäumen.
## Deterministisch: gleiche Eingaben ergeben die gleiche Stadt.
## Koordinaten in Metern, x nach Osten, z nach Süden. Der Fluss liegt bei z = -31.

const W := 180                # halbe Kantenlänge des Gebiets
const N := 360                # Rasterzellen je Seite (1 m)
const RIVER_Z := -31.0
const RIVER_HALF := 6.5
const RW := {"haupt": 5.0, "radial": 3.6, "gasse": 2.4, "ring": 8.0, "wall": 3.0, "outer": 3.4, "ufer": 3.0, "plaza": 12.0, "zufahrt": 2.2, "neu": 3.4}
const CAP := {"timber": 25, "burgher": 35, "brick": 45, "grunder": 90, "shop": 60, "villa": 14, "tenement": 110, "colony": 12}

var grid := PackedByteArray()  # 0 frei, 1 belegt, 2 Straße
var conflicts := 0
var rng := RandomNumberGenerator.new()
var late := false
var M := Vector2(-4, -3)       # Marktplatz
var Rw := 44.0                 # Radius der Altstadt (Mauer bzw. Ring)
var segs: Array = []
var river := "big"            # big (Rhein), small (Wupper, Ruhr, Bach)

# Ergebnis
var roads: Array = []          # {x0,z0,x1,z1,k}
var houses: Array = []         # {kind,x,z,ry,L,D,H,gable,inner,roof,main,corner,yd}
var specials: Array = []       # {type,x,z,ry,...}
var fields: Array = []         # {x,z,c}
var trees: Array = []          # {x,z,s}
const SMOKE_R := 26.0          # so weit reicht der Rauch einer Fabrik
const PLOT_W := 7.0           # Grundstück eines eigenen Betriebs (Breite, Tiefe)
const PLOT_D := 6.0
var cleared_lots: Array = []   # geräumte, noch leere Grundstücke (Vector2)
var walls: Array = []          # {x,z,ry}


func rnd() -> float:
	return rng.randf()


# ---------------------------------------------------------------- Raster

func _cell_range(x0: float, z0: float, x1: float, z1: float) -> Array:
	return [floori(x0 + W + 0.3), floori(z0 + W + 0.3), ceili(x1 + W - 0.3) - 1, ceili(z1 + W - 0.3) - 1]


func free_rect(x0: float, z0: float, x1: float, z1: float) -> bool:
	if x0 < -W or z0 < -W or x1 > W or z1 > W:
		return false
	var r := _cell_range(x0, z0, x1, z1)
	for j in range(r[1], r[3] + 1):
		for i in range(r[0], r[2] + 1):
			if grid[j * N + i] != 0:
				return false
	return true


func take_rect(x0: float, z0: float, x1: float, z1: float) -> void:
	var r := _cell_range(maxf(-W, x0), maxf(-W, z0), minf(W, x1), minf(W, z1))
	for j in range(r[1], r[3] + 1):
		for i in range(r[0], r[2] + 1):
			if grid[j * N + i] == 1:
				conflicts += 1
			grid[j * N + i] = 1


## Zellen eines gedrehten Rechtecks (Mitte, Drehung, lokale Grenzen). null, wenn außerhalb.
func or_cells(cx: float, cz: float, ph: float, x0: float, x1: float, z0: float, z1: float) -> Variant:
	var c := cos(ph)
	var s := sin(ph)
	var mnx := 1e9
	var mxx := -1e9
	var mnz := 1e9
	var mxz := -1e9
	for p in [[x0, z0], [x1, z0], [x0, z1], [x1, z1]]:
		var wx: float = cx + p[0] * c + p[1] * s
		var wz: float = cz - p[0] * s + p[1] * c
		mnx = minf(mnx, wx)
		mxx = maxf(mxx, wx)
		mnz = minf(mnz, wz)
		mxz = maxf(mxz, wz)
	if mnx < -W or mnz < -W or mxx > W or mxz > W:
		return null
	var out := PackedInt32Array()
	for j in range(floori(mnz + W), ceili(mxz + W) + 1):
		for i in range(floori(mnx + W), ceili(mxx + W) + 1):
			if i < 0 or j < 0 or i >= N or j >= N:
				continue
			var wx := i - W + 0.5 - cx
			var wz := j - W + 0.5 - cz
			var lx := wx * c - wz * s
			var lz := wx * s + wz * c
			if lx > x0 and lx < x1 and lz > z0 and lz < z1:
				out.append(j * N + i)
	return out


func or_free(r: Array) -> bool:
	var cells: Variant = or_cells(r[0], r[1], r[2], r[3], r[4], r[5], r[6])
	if cells == null:
		return false
	for i in cells:
		if grid[i] != 0:
			return false
	return true


func or_take(r: Array) -> void:
	var cells: Variant = or_cells(r[0], r[1], r[2], r[3], r[4], r[5], r[6])
	if cells == null:
		return
	for i in cells:
		if grid[i] != 0:
			conflicts += 1
		grid[i] = 1


func place_free(w: float, d: float, cx: float, cz: float, max_r: int) -> Variant:
	for r in range(0, max_r + 1):
		for k in range(-r, r + 1):
			for dd in [[k, -r], [k, r], [-r, k], [r, k]]:
				var x: float = cx + dd[0]
				var z: float = cz + dd[1]
				if free_rect(x - w / 2, z - d / 2, x + w / 2, z + d / 2):
					take_rect(x - w / 2, z - d / 2, x + w / 2, z + d / 2)
					return Vector2(x, z)
	return null


# ---------------------------------------------------------------- Straßen

## Zufahrt, die der Bürgermeister zum Grundstück baut: geschwungener Weg zur nächsten Straße
func _access_road(c: Vector2) -> void:
	var best := Vector2.INF
	var bd := INF
	var R := 45
	var cx := int(c.x + W)
	var cz := int(c.y + W)
	for j in range(maxi(0, cz - R), mini(N, cz + R)):
		for i in range(maxi(0, cx - R), mini(N, cx + R)):
			if grid[j * N + i] == 2:
				var p := Vector2(i - W + 0.5, j - W + 0.5)
				var d := p.distance_squared_to(c)
				if d < bd:
					bd = d
					best = p
	if best == Vector2.INF:
		return
	# Start am Rand des Grundstücks, Richtung Straße
	var dir := (best - c).normalized()
	var half := Vector2(PLOT_W / 2.0, PLOT_D / 2.0)
	var t := minf(half.x / maxf(0.001, absf(dir.x)), half.y / maxf(0.001, absf(dir.y)))
	var a := c + dir * (t + 0.4)
	if a.distance_to(best) < 1.5:
		return
	# Bogen: Kontrollpunkt seitlich versetzt, damit der Weg nicht schnurgerade ist
	var mid := (a + best) / 2.0
	var side := Vector2(-dir.y, dir.x) * a.distance_to(best) * 0.25 * (1.0 if rnd() < 0.5 else -1.0)
	var ctrl := mid + side
	var prev := a
	var steps := maxi(2, ceili(a.distance_to(best) / 3.0))
	for k in range(1, steps + 1):
		var u := float(k) / steps
		var q := a.lerp(ctrl, u).lerp(ctrl.lerp(best, u), u)
		var seg := {"x0": prev.x, "z0": prev.y, "x1": q.x, "z1": q.y, "k": "zufahrt"}
		_lay_road(seg)
		prev = q

func _player_road(p: Array) -> void:
	var a := Vector2(float(p[0]), float(p[1]))
	var c := Vector2(float(p[2]), float(p[3]))
	var b := Vector2(float(p[4]), float(p[5]))
	var length := a.distance_to(c) + c.distance_to(b)
	var steps := maxi(2, ceili(length / 3.5))
	var prev := a
	for k in range(1, steps + 1):
		var u := float(k) / steps
		var q := a.lerp(c, u).lerp(c.lerp(b, u), u)
		var seg := {"x0": prev.x, "z0": prev.y, "x1": q.x, "z1": q.y, "k": "neu"}
		prev = q
		if absf(q.x) > W - 3 or absf(q.y) > W - 3:
			break
		if _ok_road(seg):
			_lay_road(seg)


func seg_rect(s: Dictionary) -> Array:
	var a := atan2(s.z1 - s.z0, s.x1 - s.x0)
	var length := Vector2(s.x1 - s.x0, s.z1 - s.z0).length()
	var e: float = 0.0 if s.k == "plaza" else RW[s.k] / 2.0
	return [(s.x0 + s.x1) / 2.0, (s.z0 + s.z1) / 2.0, -a, -length / 2 - e, length / 2 + e, -RW[s.k] / 2.0, RW[s.k] / 2.0]


func _ok_road(s: Dictionary) -> bool:
	var r := seg_rect(s)
	var cells: Variant = or_cells(r[0], r[1], r[2], r[3], r[4], r[5], r[6])
	if cells == null:
		return false
	for i in cells:
		if grid[i] == 1:
			return false
	return true


## Gerade Straße in 4-m-Stücken; endet am ersten Hindernis (Sackgasse statt Lücke)
func line(x0: float, z0: float, ang: float, from: float, to: float, k: String, stop_at_block := true) -> void:
	var c := cos(ang)
	var s := sin(ang)
	var u := from
	while u < to:
		var e := minf(to, u + 4.0)
		var sg := {"x0": x0 + c * u, "z0": z0 + s * u, "x1": x0 + c * e, "z1": z0 + s * e, "k": k}
		u += 4.0
		if absf(sg.x1) > W - 3 or absf(sg.z1) > W - 3:
			break
		if _ok_road(sg):
			segs.append(sg)
		elif stop_at_block:
			break


## Bogen um den Markt (Gasse, Mauer, Ring); blockierte Stücke fallen weg
func arc(r: float, k: String, jit: float) -> void:
	var te := asin(maxf(-1.0, (-18.5 - M.y) / r))
	var n := ceili((PI - 2 * te) * r / 7.0)
	var prev: Variant = null
	for i in range(n + 1):
		var t := te + (PI - 2 * te) * i / n
		var rr: float = r + ((rnd() - 0.5) * jit if jit > 0.0 and i > 0 and i < n else 0.0)
		var p := Vector2(M.x + cos(t) * rr, M.y + sin(t) * rr)
		if prev != null:
			var sg := {"x0": prev.x, "z0": prev.y, "x1": p.x, "z1": p.y, "k": k}
			if _ok_road(sg):
				segs.append(sg)
		prev = p


static func seg_dist(a: Dictionary, b: Dictionary) -> float:
	var pa0 := Vector2(a.x0, a.z0)
	var pa1 := Vector2(a.x1, a.z1)
	var pb0 := Vector2(b.x0, b.z0)
	var pb1 := Vector2(b.x1, b.z1)
	if Geometry2D.segment_intersects_segment(pa0, pa1, pb0, pb1) != null:
		return 0.0
	return minf(minf(pa0.distance_to(Geometry2D.get_closest_point_to_segment(pa0, pb0, pb1)), pa1.distance_to(Geometry2D.get_closest_point_to_segment(pa1, pb0, pb1))),
		minf(pb0.distance_to(Geometry2D.get_closest_point_to_segment(pb0, pa0, pa1)), pb1.distance_to(Geometry2D.get_closest_point_to_segment(pb1, pa0, pa1))))


## Nur Straßen behalten, die vom ersten Stück (Markt) aus erreichbar sind
func _connected(list: Array) -> Array:
	var buckets := {}
	for i in list.size():
		for key in _bucket_keys(list[i]):
			if not buckets.has(key):
				buckets[key] = []
			buckets[key].append(i)
	var seen := PackedByteArray()
	seen.resize(list.size())
	seen[0] = 1
	var q := [0]
	while not q.is_empty():
		var i: int = q.pop_back()
		var sg: Dictionary = list[i]
		for key in _bucket_keys(sg):
			for j in buckets.get(key, []):
				if seen[j] == 0 and seg_dist(sg, list[j]) <= (RW[sg.k] + RW[list[j].k]) / 2.0 + 0.6:
					seen[j] = 1
					q.append(j)
	var out := []
	for i in list.size():
		if seen[i] == 1:
			out.append(list[i])
	return out


func _bucket_keys(sg: Dictionary) -> Array:
	var keys := []
	for bi in range(floori((minf(sg.x0, sg.x1) - 6) / 20.0), floori((maxf(sg.x0, sg.x1) + 6) / 20.0) + 1):
		for bj in range(floori((minf(sg.z0, sg.z1) - 6) / 20.0), floori((maxf(sg.z0, sg.z1) + 6) / 20.0) + 1):
			keys.append((bi + 50) * 1000 + bj + 50)
	return keys


func _lay_road(s: Dictionary) -> void:
	var r := seg_rect(s)
	var cells: Variant = or_cells(r[0], r[1], r[2], r[3], r[4], r[5], r[6])
	if cells != null:
		for i in cells:
			if grid[i] == 1:
				conflicts += 1
			grid[i] = 2
	roads.append(s)


# ---------------------------------------------------------------- Stadt

## opts: bridge_town (Ort auf der anderen Flussseite), cathedral (Dom am Ufer)
static func build(year: int, pop: int, opts := {}) -> RefCounted:
	var rr := (50.0 if year >= 1880 else 40.0) + sqrt(pop) * 0.4
	var res: RefCounted
	for i in 7:
		res = load("res://src/city/city_layout.gd").new()
		res.generate(year, pop, rr, opts)
		if res.housed >= pop * 0.98:
			break
		rr *= 1.15
	return res


var housed := 0
var count := 0
var Rr := 0.0


func generate(year: int, pop: int, p_rr: float, opts: Dictionary) -> void:
	late = year >= 1880
	Rr = p_rr
	rng.seed = year * 31 + pop + int(opts.get("seed", 0))
	cleared_lots = []
	grid.resize(N * N)
	grid.fill(0)
	Rw = maxf(44.0, minf(88.0, 20.0 + sqrt(pop / 3.0 if late else float(pop)) * 0.75))
	var D2 := PI / 180.0
	# 1. Fluss, Dom, Hafen, Sägewerk
	take_rect(-W, -W, W, -23)
	if opts.get("cathedral", true):
		specials.append({"type": "dom", "x": 16.0, "z": -12.0, "ry": 0.0, "late": late})
		take_rect(4, -20, 30, -6)
	river = opts.get("river", "big")
	if river == "big":
		specials.append({"type": "harbour", "x": -47.0, "z": -16.0, "ry": 0.0, "late": late})
		take_rect(-80, -19.6, -14, -12)
	specials.append({"type": "sawmill", "x": 48.0, "z": -15.0, "ry": 0.0, "late": late})
	if late:
		take_rect(37, -19.6, 59, -11)
	else:
		take_rect(42, -19.6, 55, -11)
	# 2. Straßennetz
	segs = [{"x0": M.x - 5, "z0": M.y, "x1": M.x + 5, "z1": M.y, "k": "plaza"}]
	line(M.x, M.y - 6, -PI / 2, 0, M.y + 15, "haupt")
	line(-W + 4, -21, 0, 0, 2 * W - 8, "ufer", false)
	var main := [0.0, 38.0 * D2, 90.0 * D2, 142.0 * D2, 180.0 * D2]
	var sec := [19.0 * D2, 64.0 * D2, 116.0 * D2, 161.0 * D2]
	for a in main:
		line(M.x, M.y, a, 6, W if late else maxf(Rr + 40, W * 0.8), "haupt" if is_equal_approx(a, 90.0 * D2) else "radial")
	for a in sec:
		line(M.x, M.y, a + (rnd() - 0.5) * 0.08, 24, Rr if late else Rw, "radial" if late else "gasse")
	var r := 13.0
	while r < Rw - 5:
		arc(r, "gasse", 2.5)
		r += 13.0
	if Rw > 50:
		for k in 8:
			var a := (9.5 + k * 21) * D2 + (rnd() - 0.5) * 0.1
			line(M.x + cos(a) * 40, M.y + sin(a) * 40, a, 0, Rw - 40, "gasse")
	# Befestigung 1836: "wall" (Mauer mit Toren), "promenade" (geschleift, Baumring), "none" (offene Stadt)
	var fort: String = "ring" if late else String(opts.get("wall", "wall"))
	if fort == "none":
		arc(Rw, "outer", 0.0)
	else:
		arc(Rw, "ring" if fort != "wall" else "wall", 0.0)
	r = Rw + 26
	while r < Rr:
		arc(r, "outer", 0.0 if late else 3.0)
		r += 26
	if late:
		for k in sec.size() + 1:
			line(M.x, M.y, (k * 25 + 8) * D2, Rw + 4, Rr, "outer")
	for s in _connected(segs):
		_lay_road(s)
	# Straßen, die der Spieler gezogen hat: [ax, az, kx, kz, bx, bz] (quadratische Kurve)
	for pr in opts.get("roads", []):
		_player_road(pr)
	specials.append({"type": "bridge", "x": M.x, "z": RIVER_Z if river == "big" else -26.0, "ry": 0.0, "late": late, "small": river != "big"})
	# Grundstücke des Spielers: dort wo er getippt hat, sonst der nächste freie Platz
	for pl in opts.get("plots", []):
		var at: Variant = place_free(PLOT_W, PLOT_D, float(pl["x"]), float(pl["z"]), 40)
		if at != null:
			specials.append({"type": "own_works", "x": at.x, "z": at.y, "ry": 0.0, "late": late, "bld": pl["type"], "cat": pl.get("cat", "industry")})
			_access_road(at)
	# geräumte Grundstücke bleiben frei, bis dort gebaut wird
	for cl in opts.get("cleared", []):
		var x0: float = float(cl[0])
		var z0: float = float(cl[1])
		var lot: Variant = place_free(6.0, 6.0, x0, z0, 4)
		if lot != null:
			cleared_lots.append(lot)
	# Mauer mit Toren (1836) bzw. Ring mit Torburgen und Bäumen (1880)
	var wall_r := Rw + (6.5 if late else 4.0)
	var te := asin(maxf(-1.0, (-18.5 - M.y) / wall_r))
	var t := te
	while t < PI - te:
		var x := M.x + cos(t) * wall_r
		var z := M.y + sin(t) * wall_r
		var ph := -t - PI / 2
		if fort == "wall" and or_free([x, z, ph, -1.1, 1.1, -0.7, 0.7]):
			or_take([x, z, ph, -1.1, 1.1, -0.7, 0.7])
			walls.append({"x": x, "z": z, "ry": ph})
		t += 2.0 / wall_r
	for a in (main.slice(1, 4) if fort == "wall" or late else []):
		if late and is_equal_approx(a, 90.0 * D2):
			continue
		for sd in [-1, 1]:
			var x: float = M.x + cos(a) * wall_r - sin(a) * sd * (RW.radial / 2 + 2.2)
			var z: float = M.y + sin(a) * wall_r + cos(a) * sd * (RW.radial / 2 + 2.2)
			if or_free([x, z, -a, -1.8, 1.8, -1.8, 1.8]):
				or_take([x, z, -a, -1.8, 1.8, -1.8, 1.8])
				specials.append({"type": "gate", "x": x, "z": z, "ry": -a, "late": late})
	if fort != "wall" and fort != "none":
		for s in roads:
			if s.k == "ring":
				var a := atan2(s.z1 - s.z0, s.x1 - s.x0)
				for off in [-2.8, 2.8]:
					trees.append({"x": (s.x0 + s.x1) / 2 - sin(a) * off, "z": (s.z0 + s.z1) / 2 + cos(a) * off, "s": 1.0})
	# 3. Bahn und Industrie: was die Region wirklich hat (opts), sonst Standard nach Jahr
	var colony_cap := 0
	var colony_n := 0
	var has_rail: bool = opts.get("rail", late)
	var has_mine: bool = opts.get("mine", late)
	var n_fact: int = int(opts.get("factories", 1))
	var rz := M.y + Rr + 12
	if has_rail:
		take_rect(-W, rz - 2, W, rz + 2)
		specials.append({"type": "rail", "x": 0.0, "z": rz, "ry": 0.0, "late": late})
		var big := pop >= 10000
		var q: Variant = place_free(32 if big else 16, 8 if big else 10, M.x + 14, rz - 6 if big else rz - 7, 40)
		if q != null:
			specials.append({"type": "station", "x": q.x, "z": q.y + 2.2, "ry": 0.0, "big": big})
	for i in n_fact:
		var fq: Variant = place_free(26, 20, Rr + 10 + i * 30, rz - 18, 60) if late else place_free(22, 12, Rw + 18 + i * 26, M.y + 8 + i * 14, 60)
		if fq != null:
			specials.append({"type": "factory", "x": fq.x, "z": fq.y, "ry": 0.0, "late": late})
	if has_mine:
		var q: Variant = place_free(16, 12, Rr + 12, M.y + 10, 50)
		var zq := Vector2(Rr + 12, M.y + 10)
		if q != null:
			specials.append({"type": "mine", "x": q.x, "z": q.y, "ry": 0.0})
			zq = q
		if late:
			colony_n = mini(10, maxi(4, roundi(pop / 1500.0)))
			var cq: Variant = place_free(colony_n * 5, 16, zq.x, zq.y + 18, 60)
			if cq != null:
				specials.append({"type": "colony", "x": cq.x, "z": cq.y, "ry": 0.0, "n": colony_n})
				colony_cap = colony_n * CAP.colony
			else:
				colony_n = 0
	if late:
		for e in [["gasworks", 18, 14, Rr + 8, M.y + Rr * 0.6, 50, 4000], ["watertower", 8, 8, M.x - Rw * 0.6, M.y + Rw * 0.7, 30, 0], ["slaughterhouse", 26, 20, -Rr - 14, M.y + Rr * 0.5, 60, 7000]]:
			if pop < e[6]:
				continue
			var q: Variant = place_free(e[1], e[2], e[3], e[4], e[5])
			if q != null:
				specials.append({"type": e[0], "x": q.x, "z": q.y, "ry": 0.0})
	# Stiftungen und Familiensitz der Spielerfamilie
	for lm in opts.get("landmarks", []):
		var spec: Array = {"familiensitz": [18, 18, M.x - Rw - 20, M.y + Rw * 0.5], "krankenhaus": [24, 14, M.x - Rw * 0.4, M.y + Rw + 16], "volksschule": [14, 12, M.x + Rw * 0.5, M.y + Rw * 0.8]}.get(lm, [])
		if spec.is_empty():
			continue
		var lq: Variant = place_free(spec[0], spec[1], spec[2], spec[3], 60)
		if lq != null:
			specials.append({"type": lm, "x": lq.x, "z": lq.y, "ry": 0.0})
	# 4. Markt
	specials.append({"type": "fountain", "x": M.x, "z": M.y, "ry": 0.0})
	var qh: Variant = place_free(18, 18, M.x + 14, M.y + 14, 40) if late else place_free(16, 14, M.x + 13, M.y + 12, 40)
	if qh != null:
		specials.append({"type": "townhall", "x": qh.x, "z": qh.y + (1.0 if late else 0.0), "ry": 0.0, "late": late})
	if late:
		qh = place_free(18, 12, M.x - 16, M.y + 16, 50)
		if qh != null:
			specials.append({"type": "markethall", "x": qh.x, "z": qh.y, "ry": 0.0})
		qh = place_free(14, 12, M.x + 8, M.y + 30, 50)
		if qh != null:
			specials.append({"type": "store", "x": qh.x, "z": qh.y, "ry": 0.0})
	# 5. Häuser entlang der Straßen, innen dicht, außen mit Gärten
	var lots := make_lots(roads.duplicate(), M, Rw)
	lots.sort_custom(func(a, b): return a.d < b.d)
	housed = colony_cap
	count = colony_n
	var max_d := 12.0
	for o in lots:
		if housed >= pop:
			break
		var dr: float = o.d / maxf(Rr, 1.0)
		o.kind = _kind_for(o, dr)
		if _place_house(o):
			housed += CAP[o.kind]
			count += 1
			max_d = maxf(max_d, o.d)
	if opts.get("bridge_town", false):
		_bridge_town(pop)
	elif river == "small":
		# Land jenseits des Bachs: Felder und Wald
		for j in range(0, floori(-29 + W)):
			for i in range(N):
				if grid[j * N + i] == 1:
					grid[j * N + i] = 0
		_fields(M, max_d + 8, float(-W + 2), -36.0, 0.9)
	_fields(M, max_d + 8, -22.0, float(W - 8), 0.9)


## Rauch: Fabriken, Zechen und eigene Betriebe in der Nähe. Dort wohnen nur Arme (billig, aber ungern).
func _smoky(o: Dictionary) -> bool:
	var p := Vector2(o.x, o.z)
	for sp in specials:
		if sp.type in ["factory", "mine", "gasworks", "engine_works"] or (sp.type == "own_works" and sp.get("cat", "") != "agriculture"):
			if p.distance_to(Vector2(sp.x, sp.z)) < SMOKE_R:
				return true
	return false


func _kind_for(o: Dictionary, dr: float) -> String:
	var r := rnd()
	if _smoky(o):
		o.dist = "work"
		return ("tenement" if r < 0.6 else "timber") if late else "timber"
	if late and o.dist == "villa":
		return "villa"
	if late and o.dist == "work":
		return "tenement" if r < 0.6 else ("brick" if r < 0.9 else "timber")
	if late and o.dist == "business":
		return "grunder" if r < 0.45 else ("shop" if r < 0.8 else "brick")
	if late:
		if o.inner:
			if o.main:
				return "shop" if r < 0.5 else ("grunder" if r < 0.75 else "burgher")
			return "grunder" if r < 0.3 else ("burgher" if r < 0.55 else ("brick" if r < 0.75 else "timber"))
		if dr < 0.75:
			if o.main:
				return "grunder" if r < 0.45 else ("shop" if r < 0.7 else "brick")
			return "tenement" if r < 0.35 else ("grunder" if r < 0.55 else ("brick" if r < 0.85 else "timber"))
		return "brick" if r < 0.6 else ("tenement" if r < 0.75 else "timber")
	return "burgher" if o.inner and r < 0.45 else "timber"


func _place_house(o: Dictionary) -> bool:
	o.corner = _corner_at(o) if o.kind == "grunder" or o.kind == "shop" else 0
	if o.kind in ["grunder", "shop", "tenement"]:
		o.roof = "slate"
		o.gable = false
	var d0: float = o.D
	if o.kind != "villa" and not o.inner and (o.kind == "grunder" or o.kind == "shop"):
		o.D = 7.0
	elif o.kind != "villa" and not o.inner and o.kind == "tenement":
		o.D = 6.5
	_lot_place(o)
	if not or_free(o.r):
		if is_equal_approx(o.D, d0):
			return false
		o.D = d0
		o.kind = "brick" if late else "timber"
		o.corner = 0
		_lot_place(o)
		if not or_free(o.r):
			return false
	or_take(o.r)
	houses.append(o)
	return true


func district(x: float, z: float, inner: bool) -> String:
	if not late or inner:
		return "old"
	var a := rad_to_deg(atan2(z - M.y, x - M.x))
	return "work" if a < 55 else ("business" if a < 125 else "villa")


## Grundstücke auf beiden Seiten jeder Straße
func make_lots(list: Array, c: Vector2, rw: float) -> Array:
	var lots := []
	for s in list:
		if s.k == "ufer" or s.k == "zufahrt":
			continue
		var a := atan2(s.z1 - s.z0, s.x1 - s.x0)
		var length := Vector2(s.x1 - s.x0, s.z1 - s.z0).length()
		var tx := cos(a)
		var tz := sin(a)
		var hw: float = RW[s.k] / 2.0
		for side in [-1, 1]:
			var u := 0.0
			var nx: float = -tz * side
			var nz: float = tx * side
			var ph := atan2(nx, nz)
			while u < length:
				var mx: float = s.x0 + tx * (u + 3)
				var mz: float = s.z0 + tz * (u + 3)
				var dc := Vector2(mx - c.x, mz - c.y).length()
				var inner := dc < rw - 2
				var dist := district(mx, mz, inner)
				var vil := dist == "villa"
				var L: float = 8 + rnd() * 2 if vil else (3.4 + rnd() * 1.6 if inner else 3.8 + rnd() * 1.8)
				var D: float = 7 + rnd() if vil else (3.8 + rnd() * 0.6 if inner else 4.2 + rnd())
				var gap: float = 4 + rnd() * 3 if vil else (0.3 + rnd() * 0.5 if inner else 1.8 + rnd() * 2.4)
				var m := u + L / 2
				if m + L / 2 > length + 1.5:
					break
				var roof_r := rnd()
				var o := {"L": L, "D": D, "H": 2.6 + rnd() * 1.2, "inner": inner, "dist": dist,
					"yd": 8.0 if vil else (0.7 if inner else 4.0), "fm": 3.0 if vil else (0.6 if inner else 1.2),
					"gable": rnd() < (0.55 if inner else 0.3),
					"roof": "tile" if roof_r < 0.6 else ("slate" if rnd() < 0.6 else "brown"),
					"sx0": s.x0, "sz0": s.z0, "tx": tx, "tz": tz, "nx": nx, "nz": nz, "hw": hw, "m": m, "ph": ph,
					"main": s.k in ["haupt", "ring", "plaza"], "d": dc + rnd() * 3, "kind": "", "corner": 0}
				_lot_place(o)
				lots.append(o)
				u += L + gap
	return lots


func _lot_place(o: Dictionary) -> void:
	var off: float = o.hw + o.fm + o.D / 2
	o.x = o.sx0 + o.tx * o.m + o.nx * off
	o.z = o.sz0 + o.tz * o.m + o.nz * off
	o.ry = o.ph
	var pad := 0.05 if o.inner else 0.35
	o.r = [o.x, o.z, o.ph, -o.L / 2 - pad, o.L / 2 + pad, -o.D / 2 - o.fm + 0.2, o.D / 2 + o.yd]


## Eckhaus? Prüft, ob neben dem Haus eine Straßenzelle liegt (für Ecktürme)
func _corner_at(o: Dictionary) -> int:
	var lx := cos(o.ph)
	var lz := -sin(o.ph)
	var dot := signf(lx * o.tx + lz * o.tz)
	var off: float = o.hw + o.fm + 1
	for dir in [-1, 1]:
		var px: float = o.sx0 + o.tx * (o.m + dir * (o.L / 2 + 1.4)) + o.nx * off
		var pz: float = o.sz0 + o.tz * (o.m + dir * (o.L / 2 + 1.4)) + o.nz * off
		var i := floori(px + W)
		var j := floori(pz + W)
		if i >= 0 and j >= 0 and i < N and j < N and grid[j * N + i] == 2:
			return int(dir * dot)
	return 0


## Ort am anderen Brückenende (z. B. Deutz gegenüber von Köln)
func _bridge_town(pop: int) -> void:
	for j in range(0, floori(-38 + W)):
		for i in range(N):
			if grid[j * N + i] == 1:
				grid[j * N + i] = 0
	var dz := Vector2(M.x, -44)
	var dpop := maxf(400.0, pop * (0.14 if late else 0.07))
	var st := segs.size()
	line(dz.x, -40, -PI / 2, 0, 95.0 if late else 55.0, "haupt")
	line(dz.x - (110 if late else 55), -43, 0, 0, 220.0 if late else 110.0, "ufer", false)
	var cross := [[-58, 60], [-74, 70], [-92, 60], [-110, 45]] if late else [[-58, 34], [-76, 26]]
	for c in cross:
		line(dz.x, c[0], 0, RW.haupt / 2, c[1], "radial")
		line(dz.x, c[0], PI, RW.haupt / 2, c[1], "radial")
	if late:
		for xx in [-34, 34, -62, 62]:
			line(dz.x + xx, -58, -PI / 2, RW.radial / 2, 52, "gasse")
	var ds := segs.slice(st)
	segs.resize(st)
	for s in ds:
		_lay_road(s)
	var q: Variant = place_free(12, 18, dz.x - 16, -54, 20)
	if q != null:
		specials.append({"type": "church", "x": q.x, "z": q.y, "ry": 0.0})
	q = place_free(28, 26, dz.x + (40 if late else 34), -130 if late else -70, 60 if late else 30)
	if q != null:
		specials.append({"type": "fort", "x": q.x, "z": q.y, "ry": 0.0})
	if late:
		q = place_free(30, 18, dz.x + 70, -50, 30)
		if q != null:
			specials.append({"type": "engine_works", "x": q.x, "z": q.y, "ry": 0.0})
	var lots := make_lots(ds, dz, 40.0 if late else 30.0)
	lots.sort_custom(func(a, b): return a.d < b.d)
	var dh := 0.0
	var max_r := 30.0
	for o in lots:
		if dh >= dpop:
			break
		var r := rnd()
		if late:
			o.kind = ("grunder" if r < 0.4 else ("shop" if r < 0.7 else "brick")) if o.main else ("brick" if r < 0.35 else ("tenement" if r < 0.6 else ("timber" if r < 0.8 else "grunder")))
		else:
			o.kind = "burgher" if o.main and r < 0.4 else "timber"
		o.inner = false if o.kind in ["grunder", "shop", "tenement"] and late else o.inner
		if _place_house(o):
			dh += CAP[o.kind]
			count += 1
			max_r = maxf(max_r, Vector2(o.x - dz.x, o.z - dz.y).length())
	_fields(dz, max_r + 8, float(-W + 2), -52.0, 0.85)


## Felder (und weiter draußen Wald) nur auf freiem Land außerhalb der Stadt
func _fields(c: Vector2, town_r: float, z_from: float, z_to: float, p_field: float) -> void:
	var z := z_from
	while z < z_to:
		var x := float(-W)
		while x < W - 12:
			var cx := x + 6
			var cz := z + 4
			var d := Vector2(cx - c.x, cz - c.y).length()
			if d >= town_r and free_rect(x, z, x + 12, z + 8):
				take_rect(x, z, x + 12, z + 8)
				if d < town_r + 70 and rnd() < p_field:
					fields.append({"x": cx, "z": cz, "c": rng.randi_range(0, 4)})
				else:
					for i in 4:
						trees.append({"x": x + 1 + rnd() * 10, "z": z + 1 + rnd() * 6, "s": 0.8 + rnd() * 0.6})
			x += 12
		z += 8


func stats() -> String:
	return "%d Häuser, %d Sonderbauten, %d Straßen, %d Felder, Konflikte %d" % [count, specials.size(), roads.size(), fields.size(), conflicts]
