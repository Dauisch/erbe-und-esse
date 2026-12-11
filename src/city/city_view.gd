extends Node3D
## Baut aus einem CityLayout die 3D-Stadt. Alle Teile laufen über wenige MultiMeshes
## (Kästen, Dächer, Zylinder, Kegel, Baumkronen) mit Farbe je Teil: schnell auf dem iPad.

const CityLayout := preload("res://src/city/city_layout.gd")

const C := {
	"slate": Color("3d4550"), "stucco": Color("f2ece0"), "glass": Color("2f3d50"), "iron": Color("2b2f2d"),
	"green": Color("2f5a3a"), "copper": Color("5f9e8a"), "brick": Color("a5482f"), "dbrick": Color("7a3426"),
	"soot": Color("5e3a2e"), "sand": Color("c9bfa6"), "stone": Color("b8b2a6"), "wood": Color("6b4a2e"),
	"tile": Color("8b3a2a"), "brown": Color("6b4a36"), "beam": Color("4a3524"), "dark": Color("3a2a1c"),
}
const ROAD_C := {"haupt": Color("8f8370"), "radial": Color("9b8f7a"), "gasse": Color("a39886"), "ring": Color("8a8070"),
	"wall": Color("9b8f7a"), "outer": Color("a8987c"), "ufer": Color("8f8a7c"), "plaza": Color("8f846f"), "zufahrt": Color("a8997e"), "neu": Color("9d9078")}
const FIELD_C := [Color("c9b25a"), Color("8fae5a"), Color("a88a4a"), Color("b8c068"), Color("d2c070")]

## Texte zum Antippen: Name, Untertitel, Erklärung
const INFO := {
	"timber": ["Fachwerkhaus", "Wohnhaus, Stufe 1", "Holzgerüst mit Lehm. Billig und schnell gebaut, brennt aber leicht."],
	"burgher": ["Bürgerhaus", "Wohnhaus, klassizistisch (1820–1850)", "Drei Stockwerke mit heller Putzfassade und grünen Fensterläden. Hier wohnen Kaufleute und Handwerksmeister."],
	"brick": ["Backsteinhaus", "Wohnhaus, Stufe 2", "Drei Stockwerke. Mehr Platz für Arbeiterfamilien."],
	"grunder": ["Gründerzeithaus", "Wohnhaus, Stufe 4 (1870–1900)", "Vier bis fünf Stockwerke mit Stuck, eisernen Balkonen und Mansarddach. Teure Wohnungen für das Bürgertum."],
	"shop": ["Geschäftshaus", "Wohnen und Handel (1860–1900)", "Unten große Schaufenster mit Markise, oben Wohnungen. Steht dort, wo viele Kunden vorbeikommen."],
	"villa": ["Villa", "Villenviertel (ab 1860)", "Freistehendes Haus mit Erker und Garten für Fabrikanten und Bankiers, weit weg vom Rauch."],
	"tenement": ["Mietskaserne", "Wohnhaus, Stufe 3", "Fünf Stockwerke aus rußigem Backstein um einen engen Hinterhof."],
	"dom": ["Dom", "Wahrzeichen", "Die große Kathedrale am Rhein. 1836 ist sie eine Baustelle mit dem alten Kran auf dem Südturm, fertig wird sie 1880."],
	"harbour": ["Hafen", "Handel und Transport", "Schiffe bringen Kohle, Holz und Getreide. Kräne laden die Waren um."],
	"sawmill": ["Sägewerk", "Holzbetrieb", "1836 mit Wasserrad, 1880 mit Dampfmaschine."],
	"bridge": ["Rheinbrücke", "Verkehr", "1836 eine Schiffbrücke auf Booten, ab 1859 eine feste Gitterbrücke für Straße und Bahn."],
	"gate": ["Stadttor", "Befestigung", "Durch die Tore führen die Landstraßen in die Stadt. 1880 bleiben einige als Denkmal am Ring stehen."],
	"rail": ["Eisenbahn", "Transport", "Bringt Kohle aus dem Ruhrgebiet und nimmt Waren mit."],
	"station": ["Bahnhof", "Transport", "Hier kommen Reisende und Waren an. Um den Bahnhof entsteht ein Geschäftsviertel."],
	"bauplatz": ["Freier Bauplatz", "geräumt", "Hier stand ein Wohnhaus. Im Baumodus kannst du hier bauen."],
	"own_works": ["Dein Betrieb", "Familienbesitz", "Hier steht ein Betrieb deiner Familie. Die grüne Fahne zeigt es an."],
	"factory": ["Fabrik", "Industrie", "Dampfmaschinen treiben die Maschinen an. Braucht Kohle und viele Arbeiter."],
	"mine": ["Zeche", "Bergbau", "Der Förderturm hebt die Kohle aus großer Tiefe."],
	"colony": ["Zechensiedlung", "Werkssiedlung", "Kleine Backsteinhäuser mit Nutzgärten für die Bergleute."],
	"gasworks": ["Gaswerk", "Infrastruktur, ab 1850", "Aus Kohle wird Leuchtgas für Laternen und Fabriken."],
	"watertower": ["Wasserturm", "Wasser, Stufe 2", "Fließendes Wasser mit Druck. Weniger Krankheiten als mit Brunnen."],
	"slaughterhouse": ["Schlachthof", "Lebensmittel, ab 1870", "Vieh wird hier gehandelt und geschlachtet. Steht am Stadtrand."],
	"fountain": ["Marktbrunnen", "Wasser, Stufe 1", "Hier holen die Leute Wasser und treffen sich."],
	"townhall": ["Rathaus", "Verwaltung", "Sitz von Bürgermeister und Stadtrat am Markt."],
	"markethall": ["Markthalle", "Handel, ab 1860", "Gusseisen und Glas: Markt auch bei Regen."],
	"store": ["Warenhaus", "Handel, ab 1880", "Vier Stockwerke voller Waren hinter großen Fenstern."],
	"church": ["Alt St. Heribert", "Kirche", "Kirche der alten Abtei Deutz am Rheinufer."],
	"fort": ["Festung Deutz", "Preußische Festung (ab 1816)", "Schützt den Brückenkopf. Darin liegt eine Kaserne."],
	"familiensitz": ["Familiensitz", "Villa der Familie", "Der Sitz eurer Familie mit Park. Hier empfangt ihr Gäste und Geschäftspartner."],
	"krankenhaus": ["Stiftungskrankenhaus", "Stiftung der Familie", "Ein Krankenhaus für alle, bezahlt von eurer Familie."],
	"volksschule": ["Volksschule", "Stiftung der Familie", "Kinder lernen lesen, schreiben und rechnen."],
	"engine_works": ["Gasmotorenfabrik Deutz", "Maschinenbau (ab 1872)", "Hier bauen Otto und Langen Gasmotoren. 1876 läuft der erste Viertaktmotor."],
}

var _parts := {}   # Netz-Name -> [Transform3D, Color]-Liste
var _meshes := {}
var pick: Array = []   # {pos: Vector3, r: float, key: String}
var rng := RandomNumberGenerator.new()
var layout
## Landschaftsstil: "" = rheinisch (Fachwerk, Putz), "bergisch" (Schiefer, weiße Fenster, grüne Läden),
## "westfaelisch" (roter Backstein mit Giebeln, Fachwerk mit dunklen Balken)
var style := ""
var last_key := ""   # zuletzt angetippter Gebäudetyp (für das Geräusch)


func _init() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_meshes["box"] = box
	_meshes["prism"] = _prism()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 10
	cyl.rings = 1
	_meshes["cyl"] = cyl
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 8
	cone.rings = 1
	_meshes["cone"] = cone
	var crown := SphereMesh.new()
	crown.radius = 0.5
	crown.height = 1.0
	crown.radial_segments = 7
	crown.rings = 3
	_meshes["crown"] = crown
	for k in _meshes:
		_parts[k] = []


## Dreiecksprisma: Grundfläche 1 x 1, Höhe 1, First entlang z, Unterkante bei y = 0
func _prism() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-0.5, 0, -0.5)
	var b := Vector3(0.5, 0, -0.5)
	var t := Vector3(0, 1, -0.5)
	var a2 := Vector3(-0.5, 0, 0.5)
	var b2 := Vector3(0.5, 0, 0.5)
	var t2 := Vector3(0, 1, 0.5)
	for tri in [[a, t, b], [a2, b2, t2], [a, a2, t2], [a, t2, t], [b, t, t2], [b, t2, b2]]:
		var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
		for v in tri:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()


# ---------------------------------------------------------------- Teile

## Kasten mit Unterkante bei y; tr = Transform der Gruppe (Haus)
func bx(tr: Transform3D, w: float, h: float, d: float, c: Color, x: float, y: float, z: float, ry := 0.0) -> void:
	_part("box", tr, Vector3(w, h, d), c, Vector3(x, y + h / 2, z), ry)


func roof(tr: Transform3D, w: float, h: float, l: float, c: Color, x: float, y: float, z: float, ry := 0.0) -> void:
	_part("prism", tr, Vector3(w, h, l), c, Vector3(x, y, z), ry)


func cyl(tr: Transform3D, w: float, h: float, d: float, c: Color, x: float, y: float, z: float, kind := "cyl") -> void:
	_part(kind, tr, Vector3(w, h, d), c, Vector3(x, y + h / 2, z), 0.0)


func _part(mesh: String, tr: Transform3D, s: Vector3, c: Color, p: Vector3, ry: float) -> void:
	var local := Transform3D(Basis(Vector3.UP, ry).scaled_local(s), p)
	_parts[mesh].append([tr * local, c])


func tree(x: float, z: float, s: float) -> void:
	var tr := Transform3D(Basis(), Vector3(x, 0, z))
	bx(tr, 0.4, 1.4 * s, 0.4, Color("5a4030"), 0, 0, 0)
	_part("crown", tr, Vector3.ONE * 2.6 * s, Color("4f7a3a") if rng.randf() < 0.5 else Color("3f6a34"), Vector3(0, 2.2 * s, 0), 0.0)


func pk(list: Array) -> Color:
	return list[rng.randi_range(0, list.size() - 1)]


# ---------------------------------------------------------------- Stadt bauen

func build(p_layout) -> void:
	layout = p_layout
	rng.seed = 4711
	var flat := Transform3D()
	var w: float = CityLayout.W
	bx(flat, 2 * w + 40, 0.05, 2 * w + 40, Color("7d9a55"), 0, -0.11, 0)
	if layout.river == "big":
		bx(flat, 2 * w + 40, 0.05, CityLayout.RIVER_HALF * 2, Color("3f6f8f"), 0, -0.07, CityLayout.RIVER_Z)
		bx(flat, 2 * w + 40, 0.05, 2, Color("cdbb8a"), 0, -0.09, -23.8)
		bx(flat, 2 * w + 40, 0.05, 2, Color("cdbb8a"), 0, -0.09, -38.2)
	else:
		bx(flat, 2 * w + 40, 0.05, 4, Color("4a7a96"), 0, -0.07, -26)
		bx(flat, 2 * w + 40, 0.05, 1, Color("8fa86a"), 0, -0.09, -23.6)
	# geräumte Bauplätze: Zaun aus Latten
	for c in layout.cleared_lots:
		for k in 4:
			var a := k * PI / 2.0
			var t2 := Transform3D(Basis(Vector3.UP, a), Vector3(c.x, 0, c.y))
			bx(t2, 5.8, 0.9, 0.1, C.wood, 0, 0, 2.9)
		bx(flat, 5.6, 0.04, 5.6, Color("9c8a66"), c.x, -0.03, c.y)
		pick.append({"pos": Vector3(c.x, 1, c.y), "r": 3.5, "key": "bauplatz", "bld": ""})
	for s in layout.roads:
		var r: Array = layout.seg_rect(s)
		var length := Vector2(s.x1 - s.x0, s.z1 - s.z0).length()
		var ext: float = 0.0 if s.k == "plaza" else CityLayout.RW[s.k] * 0.5
		bx(flat, length + ext, 0.05, CityLayout.RW[s.k], ROAD_C[s.k], r[0], 0.0 if s.k in ["haupt", "ring"] else -0.02, r[1], r[2])
		if s.k == "haupt":
			var a := atan2(s.z1 - s.z0, s.x1 - s.x0)
			var off: float = CityLayout.RW.haupt / 2 + 0.25
			var lx: float = (s.x0 + s.x1) / 2 - sin(a) * off
			var lz: float = (s.z0 + s.z1) / 2 + cos(a) * off
			bx(flat, 0.14, 3, 0.14, Color("2b2b2b"), lx, 0, lz)
			bx(flat, 0.4, 0.5, 0.4, Color("f3d27a"), lx, 3, lz)
	for f in layout.fields:
		var c: Color = FIELD_C[f.c]
		for s in 4:
			bx(flat, 11.4, 0.04, 1.8, c if s % 2 else c.darkened(0.1), f.x, -0.03, f.z - 3 + s * 2)
	for t in layout.trees:
		tree(t.x, t.z, t.s)
	for wpart in layout.walls:
		bx(flat, 2.1, 4.2, 1.2, Color("8f877a"), wpart.x, 0, wpart.z, wpart.ry)
	for h in layout.houses:
		house(h)
		pick.append({"pos": Vector3(h.x, 3, h.z), "r": maxf(h.L, h.D) * 0.6, "key": h.kind})
	for sp in layout.specials:
		special(sp)
		pick.append({"pos": Vector3(sp.x, 4, sp.z), "r": 6.0 if sp.type == "own_works" else 8.0 if sp.type in ["dom", "fort", "factory", "harbour", "engine_works", "station", "familiensitz", "krankenhaus"] else 4.0, "key": sp.type, "bld": sp.get("bld", "")})
	_commit()


func _commit() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	for k in _parts:
		var list: Array = _parts[k]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _meshes[k]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		add_child(mi)


func part_count() -> int:
	var n := 0
	for k in _parts:
		n += _parts[k].size()
	return n


# ---------------------------------------------------------------- Häuser

func house(o: Dictionary) -> void:
	var tr := Transform3D(Basis(Vector3.UP, o.ry), Vector3(o.x, 0, o.z))
	var L: float = o.L
	var D: float = o.D
	var f := -D / 2 - 0.04
	var roof_c: Color = C[o.roof]
	if style == "bergisch":
		roof_c = C.slate
	elif style == "westfaelisch" and o.roof == "brown":
		roof_c = C.tile
	match o.kind:
		"timber", "brick":
			var brick: bool = o.kind == "brick" or (style == "westfaelisch" and rng.randf() < 0.45)
			var slate_house: bool = style == "bergisch" and not brick and rng.randf() < 0.75
			var H: float = o.H + (1.6 if brick else 0.0)
			var floors := 3 if brick else 2
			var wall := pk([C.brick, C.brick, Color("9a4a32"), Color("b5653f")]) if brick else pk([Color("e8dcc0"), Color("e8dcc0"), Color("e6d3a8"), Color("dcd6c6")])
			if slate_house:
				wall = pk([Color("454d58"), Color("3d4550"), Color("50555e")])
			bx(tr, L, H, D, wall, 0, 0, 0)
			_roof_for(tr, o, H, 1.6 + L * 0.3, 1.4 + D * 0.16, roof_c)
			if not brick and not slate_house:
				for x in [-L / 2 + 0.1, 0.0, L / 2 - 0.1]:
					bx(tr, 0.18, H, 0.06, C.beam, x, 0, f)
				bx(tr, L, 0.16, 0.06, C.beam, 0, H * 0.5, f)
				bx(tr, 0.16, H * 0.5, 0.06, C.beam, -L / 4, 0, f)
			bx(tr, 0.8, 1.3, 0.06, C.dark, L * 0.3, 0, f)
			for fl in floors:
				var wy: float = 0.55 + fl * H / floors + (0.0 if fl > 0 else 0.3)
				for x in ([-L / 4, L / 4] if brick else [-L * 0.3, 0.0]):
					if fl == 0 and x > 0:
						continue
					bx(tr, 0.62, 0.62, 0.05, Color("e6d8c0") if brick else Color("f7f4ec") if slate_house else Color("f2ead6"), x, wy, f - 0.02)
					bx(tr, 0.46, 0.46, 0.06, Color("3d4a5c"), x, wy + 0.08, f - 0.03)
					if not brick:
						bx(tr, 0.16, 0.62, 0.05, Color("4f6b45"), x - 0.42, wy, f - 0.02)
						bx(tr, 0.16, 0.62, 0.05, Color("4f6b45"), x + 0.42, wy, f - 0.02)
			bx(tr, 0.55, 1.7, 0.55, Color("8a3a25") if brick else Color("8a6a55"), L * 0.28, H + 0.4, D * 0.12)
		"burgher":
			var H := 8.1
			var c := pk([Color("e9dcb5"), Color("eedf9a"), Color("e8c8c0"), Color("dfe3d0")])
			var n := maxi(2, roundi(L / 1.5))
			bx(tr, L, H, D, c, 0, 0, 0)
			_roof_for(tr, o, H, 3.8, 3.2, roof_c)
			bx(tr, L + 0.1, 0.22, 0.3, C.stucco, 0, 2.7, f - 0.06)
			bx(tr, L + 0.1, 0.3, 0.35, C.stucco, 0, H - 0.3, f - 0.08)
			_windows(tr, L, f, [0.9, 3.5, 5.9], n, 0.46, 0.66, C.stucco, C.green, n - 1)
			_windows(_back(tr), L, f, [3.5, 5.9], n, 0.46, 0.66, C.stucco, Color(), -1)
			bx(tr, 0.9, 2.1, 0.08, C.beam, -L / 2 + (n - 0.5) * L / n, 0, f - 0.02)
		"grunder", "shop":
			var shop: bool = o.kind == "shop"
			var fl := 4 if shop else (4 if rng.randf() < 0.5 else 5)
			var gh := 4.2 if shop else 3.4
			var H: float = gh + (fl - 1) * 2.8
			var c := pk([C.sand, Color("d2a55a"), C.brick, Color("d8cdb4")])
			var md := D - 1.3
			var n := maxi(2, roundi(L / 1.4))
			bx(tr, L, H, D, c, 0, 0, 0)
			bx(tr, L + 0.06, gh, D + 0.06, Color("8c8272") if shop else Color("b5aa92"), 0, 0, 0)
			bx(tr, L - 0.3, 2.2, md, C.slate, 0, H, 0)
			roof(tr, md, 0.9, L - 0.3, C.slate, 0, H + 2.2, 0, PI / 2)
			bx(tr, L + 0.25, 0.4, 0.5, C.stucco, 0, H - 0.4, f - 0.15)
			var ys := []
			for i in range(1, fl):
				ys.append(gh + 0.7 + (i - 1) * 2.8)
			_windows(tr, L, f, ys, n, 0.6, 1.1, C.stucco, Color(), -1)
			_windows(_back(tr), L, f, ys, n, 0.5, 1.0, Color(), Color(), -1)
			var bxx := -L / 2 + (floori(n / 2.0) + 0.5) * L / n
			for y in ys.slice(0, 2):
				bx(tr, 1.5, 0.14, 0.8, C.stucco, bxx, y - 0.35, f - 0.4)
				bx(tr, 1.5, 0.55, 0.05, C.iron, bxx, y - 0.21, f - 0.78)
			if shop:
				for i in n:
					bx(tr, L / n * 0.78, 2.6, 0.06, Color("24303c"), -L / 2 + (i + 0.5) * L / n, 0.4, f - 0.04)
				var j := 0
				var x := -L / 2 + 0.2
				while x < L / 2:
					bx(tr, 0.4, 0.06, 1.4, Color("b03a2e") if j % 2 else C.stucco, x, 3.5, f - 0.7)
					j += 1
					x += 0.4
			else:
				bx(tr, 1.5, 2.5, 0.08, C.dark, -L / 2 + 1.1, 0, f - 0.03)
			if o.corner != 0:
				var tx: float = o.corner * (L / 2 - 1.1)
				cyl(tr, 2.3, H + 1.2, 2.3, c, tx, 0, f + 1.1)
				cyl(tr, 2.6, 1.6, 2.6, C.copper, tx, H + 1.2, f + 1.1, "cone")
		"tenement":
			var H := 14.5
			var c := pk([C.soot, C.dbrick, Color("6a4032")])
			var n := maxi(3, roundi(L / 1.3))
			bx(tr, L, H, D, c, 0, 0, 0)
			roof(tr, D + 0.3, 1.6, L + 0.1, C.slate, 0, H, 0, PI / 2)
			_windows(tr, L, f, [1.0, 3.8, 6.6, 9.4, 12.2], n, 0.5, 1.0, Color(), Color(), -1)
			_windows(_back(tr), L, f, [3.8, 6.6, 9.4, 12.2], n, 0.5, 1.0, Color(), Color(), -1)
			for i in 3:
				bx(tr, 0.5, 1.6, 0.5, Color("4a2a20"), -L / 2 + (i + 0.5) * L / 3, H + 0.4, D * 0.15)
		"villa":
			var H := 6.4
			var c := pk([Color("eee6d2"), Color("e7dcc2"), Color("d9d2c0"), Color("efe0c8")])
			bx(tr, L, H, D, c, 0, 0, 0)
			cyl(tr, maxf(L, D) * 1.05, 2.8, maxf(L, D) * 1.05, C.slate, 0, H, 0, "cone")
			_windows(tr, L, f, [1.0, 3.9], 3, 0.7, 1.2, C.stucco, Color(), 1)
			bx(tr, 1.4, 2.4, 0.1, C.beam, 0, 0, f - 0.02)
			var er: int = o.corner if o.corner != 0 else 1
			cyl(tr, 2.6, H + 2, 2.6, c, er * (L / 2 - 1.2), 0, f + 1.4)
			cyl(tr, 3.2, 2.4, 3.2, C.slate, er * (L / 2 - 1.2), H + 2, f + 1.4, "cone")
			for k in 3:
				tree(o.x + cos(o.ry) * (k - 1) * 3 + sin(o.ry) * (D / 2 + 4), o.z - sin(o.ry) * (k - 1) * 3 + cos(o.ry) * (D / 2 + 4), 0.9)
	# Hof oder Garten hinter dem Haus
	if o.yd >= 3.0 and o.kind != "villa":
		bx(tr, L, 0.04, o.yd - 0.6, Color("6f8f48"), 0, -0.04, D / 2 + o.yd / 2)


func _back(tr: Transform3D) -> Transform3D:
	return tr * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)


func _roof_for(tr: Transform3D, o: Dictionary, H: float, gable_h: float, eave_h: float, c: Color) -> void:
	if o.gable:
		roof(tr, o.L + (0.0 if o.inner else 0.3), gable_h, o.D + 0.3, c, 0, H, 0)
	else:
		roof(tr, o.D + 0.5, eave_h, o.L + (0.0 if o.inner else 0.3), c, 0, H, 0, PI / 2)


func _windows(tr: Transform3D, L: float, f: float, ys: Array, n: int, w: float, h: float, frame: Color, shutter: Color, skip_ground: int) -> void:
	for fi in ys.size():
		for i in n:
			if fi == 0 and i == skip_ground:
				continue
			var wx := -L / 2 + (i + 0.5) * L / n
			if frame.a > 0.0:
				bx(tr, w + 0.2, h + 0.22, 0.05, frame, wx, ys[fi] - 0.11, f - 0.02)
			bx(tr, w, h, 0.06, C.glass, wx, ys[fi], f - 0.03)
			if shutter.a > 0.0:
				bx(tr, 0.16, h + 0.04, 0.05, shutter, wx - w / 2 - 0.12, ys[fi], f - 0.02)
				bx(tr, 0.16, h + 0.04, 0.05, shutter, wx + w / 2 + 0.12, ys[fi], f - 0.02)


# ---------------------------------------------------------------- Sonderbauten

func special(s: Dictionary) -> void:
	var tr := Transform3D(Basis(Vector3.UP, s.ry), Vector3(s.x, 0, s.z))
	var late: bool = s.get("late", false)
	match s.type:
		"dom":
			# Längsachse Ost-West, Doppelturmfassade im Westen, Chor im Osten
			var st := Color("6e6a62")
			bx(tr, 20, 14, 9, st, 2, 0, -1)
			roof(tr, 9.4, 6, 20.4, Color("3e4650"), 2, 14, -1, PI / 2)
			bx(tr, 6, 12, 13, st, 4, 0, -1)
			roof(tr, 6.4, 5, 13.4, Color("3e4650"), 4, 12, -1)
			cyl(tr, 8, 13, 8, st, 11, 0, -1)
			for i in 6:
				bx(tr, 1.1, 10, 1.1, st, -6 + i * 3.4, 0, -5.8)
				bx(tr, 1.1, 10, 1.1, st, -6 + i * 3.4, 0, 3.8)
			for tz in [-3.4, 1.4]:
				var th: float = 34.0 if late else (24.0 if tz > 0 else 14.0)
				bx(tr, 5, th, 4.6, st, -9.5, 0, tz)
				if late:
					cyl(tr, 4.6, 16, 4.6, st, -9.5, th, tz, "cone")
			if not late:
				bx(tr, 0.6, 7, 0.6, C.wood, -9.5, 24, 1.4)
				bx(tr, 0.6, 0.6, 6, C.wood, -9.5, 30.4, 3.4)
		"harbour":
			bx(tr, 64, 0.6, 6, Color("8f877a"), 0, 0, -2)
			bx(tr, 14, 6, 7, C.brick if late else C.wood, -18, 0, 2)
			roof(tr, 7.4, 3, 14.4, C.slate, -18, 6, 2, PI / 2)
			bx(tr, 0.8, 9, 0.8, C.iron if late else C.wood, 6, 0, -3)
			bx(tr, 7, 0.6, 0.6, C.iron if late else C.wood, 8.5, 8.4, -3)
			bx(tr, 6, 1.2, 2.6, Color("6b4a2e"), 14, -0.3, -7)
		"sawmill":
			if late:
				bx(tr, 10, 4.6, 5.4, C.brick, 0, 0, 0)
				roof(tr, 6, 2.4, 10.4, Color("4d5560"), 0, 4.6, 0, PI / 2)
				bx(tr, 1, 11, 1, Color("8a3a25"), 4, 0, 1.4)
			else:
				bx(tr, 7, 3, 4.4, C.wood, 0, 0, 0)
				roof(tr, 5, 2, 7.4, Color("5c4430"), 0, 3, 0, PI / 2)
				_part("cyl", tr, Vector3(3.4, 0.6, 3.4), C.wood, Vector3(0, 1.4, -3.2), 0.0)
		"bridge":
			if s.get("small", false):
				bx(tr, 5, 0.6, 7, Color("8f877a"), 0, 0.3, 0)
				bx(tr, 0.3, 0.8, 7, Color("8f877a"), -2.4, 0.9, 0)
				bx(tr, 0.3, 0.8, 7, Color("8f877a"), 2.4, 0.9, 0)
			elif late:
				bx(tr, 6, 0.5, 17, Color("3a3f46"), 0, 1.6, 0)
				for z in [-4.5, 4.5]:
					bx(tr, 2.2, 1.6, 3, Color("8f877a"), 0, 0, z)
				for sx in [-3.0, 3.0]:
					bx(tr, 0.3, 3.2, 17, Color("2f3d4a"), sx, 2.1, 0)
				bx(tr, 6.4, 0.3, 17, Color("2f3d4a"), 0, 5.2, 0)
				for z in [-8.5, 8.5]:
					bx(tr, 1.4, 7, 1.4, Color("8f877a"), -3.4, 0, z)
					bx(tr, 1.4, 7, 1.4, Color("8f877a"), 3.4, 0, z)
			else:
				bx(tr, 5, 0.25, 17, Color("8a6a44"), 0, 0.35, 0)
				for i in 7:
					_part("cyl", tr, Vector3(1.2, 5.4, 1.2), Color("5a4030"), Vector3(0, 0.3, -7.5 + i * 2.5), 0.0)
		"gate":
			bx(tr, 3.4, 8, 3.4, Color("8f877a"), 0, 0, 0)
			for cx in [-1.3, 1.3]:
				for cz in [-1.3, 1.3]:
					bx(tr, 0.6, 0.8, 0.6, Color("8f877a"), cx, 8, cz)
		"rail":
			var w: float = CityLayout.W
			bx(tr, 2 * w, 0.05, 3, Color("8a8478"), 0, 0, 0)
			for d in [-0.6, 0.6]:
				bx(tr, 2 * w, 0.15, 0.15, Color("3a3a3a"), 0, 0.05, d)
		"station":
			var big: bool = s.get("big", false)
			var w := 30.0 if big else 14.0
			bx(tr, w, 7, 6, Color("c9b79a"), 0, 0, 0)
			roof(tr, 6.4, 2.4, w + 0.4, C.slate, 0, 7, 0, PI / 2)
			bx(tr, 4, 11, 4, Color("c9b79a"), 0, 0, -1)
			cyl(tr, 3.4, 2, 3.4, C.copper, 0, 11, -1, "cone")
		"own_works":
			# eigener Betrieb des Spielers (Grundstück 7 × 6 m): Form nach Art, immer mit grüner Familienfahne
			match String(s.get("cat", "industry")):
				"agriculture":
					bx(tr, 6.2, 3.2, 4.8, Color("8a6a4a"), 0, 0, 0)
					roof(tr, 5.2, 2.2, 6.6, C.tile, 0, 3.2, 0, PI / 2)
					bx(tr, 2.0, 2.0, 0.1, C.dark, 0, 0, -2.45)
				"extraction":
					for dx in [-0.9, 0.9]:
						bx(tr, 0.3, 8, 0.3, Color("4f565e"), dx - 1.8, 0, 0)
					_part("cyl", tr, Vector3(2.0, 0.3, 2.0), Color("2d2f33"), Vector3(-1.8, 7.8, 0), 0.0)
					bx(tr, 3.4, 3.0, 4.4, C.brick, 1.6, 0, 0)
					roof(tr, 4.8, 1.4, 3.8, Color("4d5560"), 1.6, 3.0, 0, PI / 2)
				_:
					bx(tr, 6.2, 4.2 if late else 3.6, 4.8, C.brick, 0, 0, 0)
					roof(tr, 5.2, 1.8, 6.6, Color("4d5560"), 0, 4.2 if late else 3.6, 0, PI / 2)
					bx(tr, 0.8, 9, 0.8, Color("8a3a25"), 2.2, 0, 1.4)
					for wx in [-2.0, 0.0, 2.0]:
						bx(tr, 1.0, 1.2, 0.06, Color("3d4a5c"), wx, 1.4, -2.44)
			bx(tr, 0.12, 7, 0.12, Color("3a2a1c"), -3.2, 0, -2.6)
			bx(tr, 0.06, 1.0, 1.6, Color("3d8a45"), -3.2, 5.8, -1.75)
		"factory":
			bx(tr, 22 if late else 18, 7 if late else 5, 10, C.brick, 0, 0, 0)
			for i in 4:
				roof(tr, 5.4, 2, 10.4, Color("4d5560"), -8 + i * 5.3, 7 if late else 5, 0)
			for cx in ([8, -4] if late else [7]):
				bx(tr, 1.2, 16, 1.2, Color("8a3a25"), cx, 0, 6)
		"mine":
			for dx in [-1.6, 1.6]:
				bx(tr, 0.4, 13, 0.4, Color("4f565e"), dx - 4, 0, 0)
			_part("cyl", tr, Vector3(3, 0.4, 3), Color("2d2f33"), Vector3(-4, 12.6, 0), 0.0)
			bx(tr, 8, 4, 6, C.brick, 3, 0, 1)
			roof(tr, 6.4, 2, 8.4, Color("4d5560"), 3, 4, 1, PI / 2)
		"colony":
			var n: int = s.n
			for i in n:
				var t2 := tr * Transform3D(Basis(), Vector3(-n * 2.5 + 2.5 + i * 5, 0, -3))
				bx(t2, 4, 3.4, 5, Color("a5553a"), 0, 0, 0)
				roof(t2, 4.3, 1.8, 5.4, C.tile, 0, 3.4, 0)
				bx(t2, 3.6, 0.04, 5, Color("6f8f48"), 0, -0.04, 6)
		"gasworks":
			cyl(tr, 12, 7, 12, Color("5f6a64"), -2, 0, 0)
			bx(tr, 6, 4, 8, C.brick, 6, 0, 0)
			bx(tr, 1, 12, 1, Color("8a3a25"), 8, 0, 3)
		"watertower":
			cyl(tr, 3.6, 14, 3.6, C.brick, 0, 0, 0)
			cyl(tr, 6.2, 4, 6.2, Color("5f6a64"), 0, 14, 0)
			cyl(tr, 6.6, 2, 6.6, C.slate, 0, 18, 0, "cone")
		"slaughterhouse":
			bx(tr, 22, 5, 9, Color("b5653f"), 0, 0, -4)
			roof(tr, 9.4, 2.4, 22.4, C.slate, 0, 5, -4, PI / 2)
			bx(tr, 22, 1.2, 0.2, C.wood, 0, 0, 7)
		"fountain":
			cyl(tr, 4.4, 0.8, 4.4, Color("9a9182"), 0, 0, 0)
			cyl(tr, 3.6, 0.1, 3.6, Color("3f6f8f"), 0, 0.8, 0)
			bx(tr, 0.3, 1.8, 0.3, Color("9a9182"), 0, 0.8, 0)
		"townhall":
			if late:
				bx(tr, 16, 11, 12, Color("c9b79a"), 0, 0, 0)
				roof(tr, 12.4, 4, 16.4, C.slate, 0, 11, 0, PI / 2)
				bx(tr, 4, 24, 4, Color("c9b79a"), 0, 0, -5)
				cyl(tr, 4.6, 6, 4.6, C.copper, 0, 24, -5, "cone")
			else:
				bx(tr, 14, 9, 10, Color("d8cfbf"), 0, 0, 0)
				roof(tr, 10.4, 4, 14.4, C.tile, 0, 9, 0, PI / 2)
				bx(tr, 3, 17, 3, Color("d8cfbf"), 0, 0, -4)
				cyl(tr, 3.4, 4, 3.4, C.slate, 0, 17, -4, "cone")
		"markethall":
			bx(tr, 17, 6, 11, Color("2f4a3c"), 0, 0, 0)
			roof(tr, 11.4, 3, 17.4, Color("9fb8c0"), 0, 6, 0, PI / 2)
		"store":
			bx(tr, 13, 13, 11, Color("e6dccb"), 0, 0, 0)
			bx(tr, 12, 9, 0.1, C.glass, 0, 1, -5.56)
			bx(tr, 10, 2, 9, Color("9fb8c0"), 0, 13, 0)
		"church":
			bx(tr, 8, 7, 12, Color("d8cfbf"), 0, 0, 1.5)
			roof(tr, 8.4, 4, 12.4, Color("4d5560"), 0, 7, 1.5)
			bx(tr, 4.4, 15, 4.4, Color("d8cfbf"), 0, 0, -6.5)
			cyl(tr, 4.6, 5, 4.6, Color("4d5560"), 0, 15, -6.5, "cone")
		"fort":
			for e in [[0, -11.5, 24, 2], [0, 11.5, 24, 2], [-11.5, 0, 2, 24], [11.5, 0, 2, 24]]:
				bx(tr, e[2], 3.4, e[3], Color("8f877a"), e[0], 0, e[1])
			for e in [[-12, -12], [12, -12], [-12, 12], [12, 12]]:
				bx(tr, 5, 3.6, 5, Color("8f877a"), e[0], 0, e[1], PI / 4)
			bx(tr, 16, 6, 5, Color("b9a993"), 0, 0, -3)
			roof(tr, 5.4, 2.4, 16.4, Color("4d5560"), 0, 6, -3, PI / 2)
		"familiensitz":
			bx(tr, 18, 0.04, 18, Color("6f8f48"), 0, -0.02, 0)
			bx(tr, 11, 8, 8, Color("efe6d2"), 0, 0, -2)
			roof(tr, 8.4, 3, 11.4, C.slate, 0, 8, -2, PI / 2)
			cyl(tr, 3.4, 11, 3.4, Color("efe6d2"), 5, 0, -5)
			cyl(tr, 4, 3, 4, C.copper, 5, 11, -5, "cone")
			bx(tr, 3, 0.4, 2, C.stucco, 0, 0, -6.8)
			for k in 4:
				tree(s.x - 7 + k * 4.5, s.z + 6.5, 1.0)
		"krankenhaus":
			bx(tr, 22, 9, 10, Color("d8c6a6"), 0, 0, 0)
			roof(tr, 10.4, 3, 22.4, C.slate, 0, 9, 0, PI / 2)
			bx(tr, 6, 11, 11, Color("d8c6a6"), 0, 0, 0)
			bx(tr, 2.4, 0.6, 0.1, Color("b03a2e"), 0, 9.5, -5.6)
			bx(tr, 0.6, 2.4, 0.1, Color("b03a2e"), 0, 8.4, -5.6)
		"volksschule":
			bx(tr, 12, 7, 8, C.brick, 0, 0, 0)
			roof(tr, 8.4, 3, 12.4, C.slate, 0, 7, 0, PI / 2)
			bx(tr, 2, 4, 2, C.brick, 0, 9, 0)
			cyl(tr, 2.6, 2.4, 2.6, C.slate, 0, 13, 0, "cone")
		"engine_works":
			bx(tr, 26, 7, 12, C.brick, 0, 0, -1)
			for i in 5:
				roof(tr, 5.2, 2.6, 12, Color("4d5560"), -10.4 + i * 5.2, 7, -1)
			bx(tr, 10, 5, 4, Color("b9a993"), -7, 0, 7)
			bx(tr, 1.4, 18, 1.4, Color("8a3a25"), 10, 0, 6)


## Name, Untertitel und Text des nächsten Gebäudes am Punkt (für Antippen)
func info_at(p: Vector3) -> Array:
	var best: Variant = null
	var bd := 1e9
	for e in pick:
		var d: float = Vector2(e.pos.x - p.x, e.pos.z - p.z).length()
		if d < e.r + 1.5 and d < bd:
			bd = d
			best = e
	if best == null:
		return []
	last_key = best.key
	if best.key == "own_works":
		last_key = String(best.bld)
		return [tr("BLD_" + String(best.bld).to_upper()), INFO.own_works[1], INFO.own_works[2]]
	return INFO.get(best.key, [best.key, "", ""])
