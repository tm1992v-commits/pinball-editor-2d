# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## AVVISO DI COPYRIGHT (GPL-3.0-or-later). Formato dei campi e regola «valori del pezzo o del materiale fisico» riscritti dal
## codice di Visual Pinball X, Copyright (C) 2000-2026 Visual Pinball development team and contributors, GPL-3.0-or-later
## (https://github.com/vpinball/vpinball, versione 10.9.0):
## src/parts/surface.cpp, rubber.cpp, ramp.cpp, hittarget.cpp (SetupHitObject), src/parts/Material.h,
## docs/VPZ File Format.md. Dettagli: docs/licensing/SOURCE_PROVENANCE.md. Non togliere questo avviso.
## CONVERTITORE VPX → PINBALL EDITOR 2D (26/11/2026).
## Legge un tavolo di Visual Pinball X salvato come «pack» (cartella o file .vpz con manifest.json, table.json e
## parts/*.json) e lo trasforma nei pezzi dell'editor. Il formato del pack e il significato dei campi vengono da Visual
## Pinball X (GPLv3+, https://github.com/vpinball/vpinball: docs/VPZ File Format.md, src/parts/*.cpp,
## src/physics/physconst.h); qui non c'è codice copiato, solo la traduzione dei campi.
## Si convertono SOLO forme e posizioni: muri, gomme, paletti, palette, bumper, buche, bersagli, cancelli, spinner,
## sensori, luci piccole, rampe, lancio. NON si prendono oggetti 3D, immagini, suoni e script del tavolo (hanno i loro
## autori e licenze). Le missioni si rifanno a mattoncini.
class_name ImportaVPX

const MM := 0.53975                       # 1 unità di VPX in mm (physconst.h; pallina di 25 unità di raggio = 27 mm di diametro... come la nostra)

## v0.34: la pallina di VPX è alta 50 unità (diametro): un pezzo che comincia più in alto le passa sopra
const SOPRA_PALLINA := 50.0
## v0.34: in VPX le guide sono linee senza spessore e i tavoli sono disegnati così (corsie larghe appena più della
## pallina). Il nostro motore dà alle guide sottili una lamina di sicurezza di 1,5 mm per lato: nelle orbite strette di
## VPX la pallina si incastrava. Per le guide prese da VPX la lamina è sottile (la pallina ha comunque la collisione
## continua, quindi non le attraversa).
const LAMINA_VPX := 0.3

## Legge il pack. Restituisce {"ok", "messaggio", "tavola": {table.json}, "pezzi": [ {"nome", ...json} ], "nome"}.
static func leggi(percorso: String) -> Dictionary:
	var file := {}                        # nome relativo -> testo
	if DirAccess.dir_exists_absolute(percorso):
		if not FileAccess.file_exists(percorso.path_join("table.json")):
			return {"ok": false, "messaggio": "In questa cartella non c'è un tavolo VPX (manca table.json)"}
		file["table.json"] = FileAccess.get_file_as_string(percorso.path_join("table.json"))
		file["manifest.json"] = FileAccess.get_file_as_string(percorso.path_join("manifest.json"))
		var dp := percorso.path_join("parts")
		if DirAccess.dir_exists_absolute(dp):
			for f in DirAccess.get_files_at(dp):
				if f.get_extension() == "json":
					file["parts/" + f] = FileAccess.get_file_as_string(dp.path_join(f))
		var dm := percorso.path_join("materials")         # v0.35: materiali (fisica dei pezzi senza valori propri)
		if DirAccess.dir_exists_absolute(dm):
			for f in DirAccess.get_files_at(dm):
				if f.get_extension() == "json":
					file["materials/" + f] = FileAccess.get_file_as_string(dm.path_join(f))
	elif percorso.get_extension().to_lower() == "vpz" and FileAccess.file_exists(percorso):
		var z := ZIPReader.new()
		if z.open(percorso) != OK:
			return {"ok": false, "messaggio": "Non riesco ad aprire il file .vpz"}
		for f in z.get_files():
			# nel zip il pack può stare dentro una cartella: si tiene il nome dopo l'ultima «parts/» o il nome del file
			var corto := f
			var i := f.rfind("parts/")
			var im := f.rfind("materials/")
			if i >= 0:
				corto = f.substr(i)
			elif im >= 0:
				corto = f.substr(im)
			else:
				corto = f.get_file()
			if corto in ["table.json", "manifest.json"] or ((corto.begins_with("parts/") or corto.begins_with("materials/")) and corto.ends_with(".json")):
				file[corto] = z.read_file(f).get_string_from_utf8()
		z.close()
	elif percorso.get_extension().to_lower() == "vpx":
		return {"ok": false, "messaggio": "Il file .vpx è nel formato chiuso di Windows: per ora si legge il formato aperto .vpz (in VPX: File → Salva come .vpz)"}
	else:
		return {"ok": false, "messaggio": "Serve una cartella o un file .vpz di Visual Pinball X"}
	if not file.has("table.json"):
		return {"ok": false, "messaggio": "Manca table.json: non è un tavolo VPX"}
	var tavola = JSON.parse_string(file["table.json"])
	if not tavola is Dictionary:
		return {"ok": false, "messaggio": "table.json non si legge"}
	var man = JSON.parse_string(file.get("manifest.json", "{}"))
	var pezzi: Array = []
	var nomi := file.keys()
	nomi.sort()
	for k in nomi:
		if not str(k).begins_with("parts/"):
			continue
		var p = JSON.parse_string(file[k])
		if p is Dictionary:
			p["nome"] = str(k).get_file().get_basename()
			pezzi.append(p)
	var materiali := {}
	for k in nomi:
		if str(k).begins_with("materials/"):
			var m = JSON.parse_string(file[k])
			if m is Dictionary:
				materiali[str(k).get_file().get_basename()] = m
	var nome := str(man.get("name", "")) if man is Dictionary else ""
	return {"ok": true, "tavola": tavola, "pezzi": pezzi, "materiali": materiali, "pack": percorso,
		"nome": nome if nome != "" else percorso.get_file().get_basename()}

## v0.35 (28/11): FISICA PROPRIA DI UN PEZZO (muro, gomma, rampa, bersaglio), uguale per tutti i tavoli. Regola di VPX
## (GPLv3+, src/parts/surface.cpp, rubber.cpp, ramp.cpp, hittarget.cpp: SetupHitObject; riscritta qui): con
## «overwrite_physics» vero valgono i valori del pezzo, altrimenti quelli del suo materiale fisico; un materiale senza
## nome o mancante vale 0 per tutto (materiale vuoto di VPX, parts/Material.h). Valori di VPX, senza conversioni:
## elasticità e calo (numeri puri), attrito (numero puro), dispersione in gradi, soglia dell'evento di colpo.
static func fisica_pezzo(p: Dictionary, materiali: Dictionary) -> Dictionary:
	var proprio := bool(p.get("overwrite_physics", true))
	var mat: Dictionary = materiali.get(str(p.get("physics_material", "")), {})
	var f := {"da": "pezzo" if proprio else ("materiale " + str(p.get("physics_material", ""))).strip_edges(),
		"soglia": float(p.get("threshold", 2.0))}
	if proprio:
		f["elasticita"] = float(p.get("elasticity", 0.3))
		f["calo"] = float(p.get("elasticity_falloff", 0.0))
		f["attrito"] = float(p.get("friction", 0.3))
		f["dispersione_gradi"] = float(p.get("scatter", 0.0))
	else:
		f["elasticita"] = float(mat.get("elasticity", 0.0))
		f["calo"] = float(mat.get("elasticity_falloff", 0.0))
		f["attrito"] = maxf(float(mat.get("friction", 0.0)), 0.0)   # VPX: l'attrito non può essere negativo
		f["dispersione_gradi"] = float(mat.get("scatter_angle", 0.0))
	return f

static func _v(c) -> Vector2:
	return Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0))) * MM if c is Dictionary else Vector2.ZERO

static func _punti(p: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for d in p.get("dragpoints", []):
		out.append(_v(d.get("center")))
	return out

static func _box(pv: PackedVector2Array) -> Rect2:
	if pv.is_empty():
		return Rect2()
	var r := Rect2(pv[0], Vector2.ZERO)
	for q in pv:
		r = r.expand(q)
	return r

static func _colore(c) -> Color:
	var n := int(c)                       # COLORREF di Windows: 0x00BBGGRR
	return Color8(n & 255, (n >> 8) & 255, (n >> 16) & 255)

## v0.34 (28/11): mezza larghezza della rampa come in VPX, dall'imbocco (width_bottom) alla fine (width_top): prima era
## fissa (quella dell'imbocco) e dove la rampa vera si stringe le pareti finte creavano tasche dove la pallina si fermava.
static func mezze_rampa(p: Dictionary) -> Array:
	var a := clampf(float(p.get("width_bottom", 75.0)) * MM * 0.5, 15.0, 80.0)
	var b := clampf(float(p.get("width_top", p.get("width_bottom", 60.0))) * MM * 0.5, 15.0, 80.0)
	return [[0.0, a], [1.0, b]]

## Per i tavoli già importati: rilegge dal tavolo VPX (cartella pack) la larghezza vera di ogni rampa.
static func aggiorna_mezze(desc: Dictionary) -> int:
	var dp := str(desc.get("vpx_pack", "")).path_join("parts")
	if not DirAccess.dir_exists_absolute(dp):
		return 0
	var n := 0
	for r in desc.get("rampe", []):
		var nome := str(r.get("vpx", ""))
		var f := dp.path_join(nome + ".json")
		if nome == "" or not FileAccess.file_exists(f):
			continue
		var p = JSON.parse_string(FileAccess.get_file_as_string(f))
		if p is Dictionary:
			r["mezze"] = mezze_rampa(p)
			n += 1
	return n

static func _id(nome: String, usati: Dictionary) -> String:
	var base := nome.to_lower().validate_filename().replace(" ", "_").replace("-", "_")
	if base == "":
		base = "pezzo"
	var id := base
	var k := 2
	while usati.has(id):
		id = "%s_%d" % [base, k]
		k += 1
	usati[id] = true
	return id

## Trasforma il pack letto in un tavolo dell'editor partendo da `d` (un tavolo «base» nuovo).
## Restituisce il rapporto {"presi": {tipo: n}, "saltati": {motivo: n}}.
static func converti(letto: Dictionary, d: Dictionary) -> Dictionary:
	var t: Dictionary = letto["tavola"]
	var w := (float(t.get("right", 952.0)) - float(t.get("left", 0.0))) * MM
	var h := (float(t.get("bottom", 2162.0)) - float(t.get("top", 0.0))) * MM
	var presi := {}
	var saltati := {}
	var usati := {}
	var salta := func(motivo: String) -> void:
		saltati[motivo] = int(saltati.get(motivo, 0)) + 1
	var nomi := {}                         # v0.35: pezzi VPX diventati pezzi dell'editor (rapporto di copertura)
	var corrente := {"nome": ""}           # v0.34: nome del pezzo in VPX (per la grafica cotta, importa_cottura.gd)
	var prendi := func(tipo: String, e: Dictionary) -> void:
		if str(corrente["nome"]) != "":
			e["vpx"] = corrente["nome"]
			nomi[str(corrente["nome"])] = true
		if not d.get(tipo) is Array:
			d[tipo] = []
		d[tipo].append(e)
		presi[tipo] = int(presi.get(tipo, 0)) + 1
	for k in ["muri", "fionde", "palette", "porte", "bumper", "bersagli", "buche", "passaggi", "rampe", "deviatori",
			"spinner", "captive", "elastici", "kickback", "campi", "inserti", "cancelli", "sensori", "nastri", "piani",
			"lame", "decorazioni"]:
		d[k] = []
	d.erase("forma")                      # la forma non è più quella generata: si tiene quella del tavolo VPX
	d["dimensioni"] = Vector2(roundf(w), roundf(h))
	d["vpx_tavolo"] = Vector2(w, h) / MM     # v0.34: misura esatta in unità VPX (allinea la grafica cotta)
	# v0.34: in VPX le rampe non hanno spessore: la pallina (50 unità = 27 mm) passa sotto dove la rampa è più alta di lei
	d["libero_sotto_rampa"] = 28.0
	# la sponda: in VPX i bordi del tavolo fermano la pallina; qui resta aperto solo il fondo (scarico)
	d["muri"].append({"id": "sponda", "tipo": "legno", "altezza": 55.0, "chiuso": false, "senso_unico": false,
		"forza_fionda": 680.0, "controllo": PackedVector2Array([Vector2(0, h + 60), Vector2(0, 0), Vector2(w, 0), Vector2(w, h + 60)]),
		"curvi": [false, false, false, false], "fionda": [false, false, false, false]})
	usati["sponda"] = true
	corrente["nome"] = ""
	var plunger := {}
	var mat_t: Dictionary = letto.get("materiali", {})
	var sospese: Array = []                # v0.34: [nome, rampa] tutte sopra la pallina, da collegare o saltare
	var gate_lancio := {}
	# G6 (a-5, 03/12): i pezzi che all'avvio sono SPENTI o INVISIBILI ma che lo script accende (collisione) vanno
	# importati lo stesso: senza pezzo non c'è niente da accendere in partita. `solido_iniziale` = stato di VPX all'avvio,
	# così all'avvio non collida niente di nuovo. I nomi toccati vengono dallo stesso riconoscitore dell'importazione.
	var toccati := {}
	if str(letto.get("pack", "")) != "":
		for e in ScriptVPX.analizza(str(letto["pack"])).get("stati_pezzi", []):
			if str(e.get("cosa", "")) in ["solido", "abbassato"]:
				toccati[str(e.get("vpx_id", ""))] = true
	var acceso_da_script := func(n: String) -> bool: return toccati.has(n.to_lower())
	for p in letto["pezzi"]:
		var tipo := str(p.get("$type", ""))
		var nome := str(p.get("nome", tipo))
		corrente["nome"] = nome
		var sopra := str(p.get("surface", ""))
		if sopra != "" and tipo != "plunger":
			salta.call("sopra un altro muro (piano rialzato: da rifare a mano)")
			continue
		match tipo:
			"surface":
				if not bool(p.get("collidable", true)) and not acceso_da_script.call(nome):
					salta.call("muri decorativi senza urti")
					continue
				if float(p.get("height_bottom", 0.0)) >= SOPRA_PALLINA:
					# v0.34: muro sospeso (es. grembiule, coperture): in VPX la pallina sul piano ci passa sotto
					salta.call("muri sospesi sopra la pallina")
					continue
				var pv := _punti(p)
				if pv.size() < 3:
					salta.call("forme con meno di 3 punti")
					continue
				var dp: Array = p["dragpoints"]
				# «pieno»: in VPX un muro è un blocco con la forma esatta; con le lamine da 1,5 mm del nostro motore le corsie
				# strette di VPX (29 mm per una pallina da 27) diventavano troppo strette e la pallina si incastrava
				prendi.call("muri", {"id": _id(nome, usati), "tipo": "metallo", "chiuso": true, "pieno": true, "senso_unico": false,
					"altezza": clampf(float(p.get("height_top", 50.0)) * MM, 5.0, 60.0), "controllo": pv,
					"solido_iniziale": bool(p.get("collidable", true)),
					"curvi": dp.map(func(x): return bool(x.get("smooth", false))),
					"fionda": dp.map(func(x): return bool(x.get("slingshot", false))),
					"forza_fionda": clampf(float(p.get("slingshot_force", 80.0)) * MM * 15.0, 200.0, 1500.0),
					"fisica_vpx": fisica_pezzo(p, mat_t)})
			"rubber":
				if not bool(p.get("collidable", true)):
					salta.call("gomme senza urti (pose della fionda)")
					continue
				var pv := _punti(p)
				var b := _box(pv)
				if pv.size() >= 3 and maxf(b.size.x, b.size.y) < 20.0:
					prendi.call("elastici", {"id": _id(nome, usati), "pos": b.get_center(),
						"raggio": maxf(4.0, maxf(b.size.x, b.size.y) * 0.5 + float(p.get("thickness", 8)) * MM * 0.5),
						"fisica_vpx": fisica_pezzo(p, mat_t)})
					continue
				if pv.size() < 2:
					salta.call("forme con meno di 3 punti")
					continue
				var dp: Array = p["dragpoints"]
				prendi.call("muri", {"id": _id(nome, usati), "tipo": "gomma", "chiuso": pv.size() >= 3, "senso_unico": false,
					"altezza": clampf(float(p.get("height", 25.0)) * MM, 5.0, 60.0), "controllo": pv,
					"curvi": dp.map(func(x): return bool(x.get("smooth", false))),
					"fionda": dp.map(func(_x): return false), "forza_fionda": 680.0, "lamina": LAMINA_VPX,
					"fisica_vpx": fisica_pezzo(p, mat_t)})
			"flipper":
				if not bool(p.get("visible", true)) and not bool(p.get("enabled", true)):
					# v0.34: palette invisibili e spente = meccanismi che lo script usa come motorino (es. una rampa che
					# sale: l'angolo della paletta dà l'altezza). Non sono palette da gioco: prima finivano «sx».
					salta.call("palette nascoste e spente (meccanismi dello script)")
					continue
				var c := _v(p.get("center"))
				var sx := c.x < w * 0.5
				prendi.call("palette", {"id": _id(nome, usati), "perno": c, "verso": 1.0 if sx else -1.0,
					"lunghezza": clampf(float(p.get("flipper_radius_max", 130.0)) * MM, 30.0, 110.0),
					"spessore": clampf(float(p.get("base_radius", 21.5)) * MM, 6.0, 16.0),
					"comando": "paletta_sx" if sx else "paletta_dx",
					# v0.34: angoli di VPX (gradi): riposo e alzata, per mettere in ordine le immagini cotte
					"vpx_angoli": Vector2(float(p.get("start_angle", 121.0)), float(p.get("end_angle", 70.0)))})
			"bumper":
				prendi.call("bumper", {"id": _id(nome, usati), "pos": _v(p.get("center")),
					"raggio": clampf(float(p.get("radius", 45.0)) * MM, 12.0, 45.0), "zona": "bumper"})
			"kicker":
				var n := nome.to_lower()
				if "drain" in n:
					# lo scarico di VPX: qui una buca «scarico» (la pallina è persa)
					prendi.call("buche", {"id": _id(nome, usati), "pos": _v(p.get("center")), "raggio": 18.0, "tipo": "scarico",
						"tempo": 1.0, "uscita_dir": Vector2(0, 1), "uscita_vel": 650.0, "uscita": _v(p.get("center"))})
					continue
				if "release" in n or "trough" in n:
					salta.call("buche di servizio (rilascio della pallina)")
					continue
				var a := deg_to_rad(float(p.get("orientation", 0.0)))
				prendi.call("buche", {"id": _id(nome, usati), "pos": _v(p.get("center")),
					"raggio": clampf(float(p.get("radius", 25.0)) * MM, 8.0, 30.0), "tipo": "tiene", "tempo": 1.0,
					"uscita_dir": Vector2(sin(a), -cos(a)), "uscita_vel": 650.0, "uscita": _v(p.get("center"))})
			"hittarget":
				if not bool(p.get("collidable", true)) or not bool(p.get("visible", true)):
					salta.call("bersagli invisibili")
					continue
				var pos := _v(p.get("position"))
				var sz := _v(p.get("size"))
				var tt := int(p.get("target_type", 1))
				prendi.call("bersagli", {"id": _id(nome, usati), "pos": pos, "angolo": deg_to_rad(float(p.get("rot_z", 0.0))),
					"dim": Vector2(clampf(sz.x, 12.0, 40.0), 8.0), "abbattibile": tt in [1, 2, 3, 7, 8],
					"molla": false, "molla_verso": Vector2(w * 0.5, h * 0.25), "gruppo": str(p.get("part_group", "")).to_lower(),
					"fisica_vpx": fisica_pezzo(p, mat_t)})
			"gate":
				if not bool(p.get("collidable", true)):
					salta.call("cancelli senza urti")
					continue
				var c := _v(p.get("center"))
				var e := {"id": _id(nome, usati), "pos": c, "angolo": deg_to_rad(float(p.get("rotation", 0.0))),
					"larghezza": clampf(float(p.get("length", 100.0)) * MM, 20.0, 80.0)}
				if c.x > w - 70.0 and c.y < h * 0.3:
					gate_lancio = e              # il cancelletto in cima alla corsia di lancio
				prendi.call("cancelli", e)
			"spinner":
				prendi.call("spinner", {"id": _id(nome, usati), "pos": _v(p.get("center")),
					"angolo": deg_to_rad(float(p.get("rotation", 0.0))), "larghezza": clampf(float(p.get("length", 80.0)) * MM, 20.0, 70.0)})
			"trigger":
				if not bool(p.get("visible", true)) and not bool(p.get("enabled", true)):
					salta.call("sensori spenti")
					continue
				var b := _box(_punti(p))
				if b.size == Vector2.ZERO:
					b = Rect2(_v(p.get("center")) - Vector2(12, 4), Vector2(24, 8))
				# G6-E (03/12): un trigger di VPX non ha un verso: il suo evento «colpito» arriva quando la pallina
				# entra, da qualunque parte (nel .vbs la pallina che sale nella corsia di lancio fa aprire il passaggio
				# «Rampopen» passando su «openexit»). Prima qui si scriveva dir = (0,1) — «conta solo in giù» — e i
				# sensori IMPORTATI contavano metà passaggi: la pallina non usciva più dalla corsia di lancio.
				# Senza «dir» il sensore conta da tutte e due le parti (come VPX); il verso resta una scelta dei tavoli
				# disegnati nell'editor (schede.gd: «Verso che conta»).
				prendi.call("sensori", {"id": _id(nome, usati), "pos": b.get_center(),
					"dim": Vector2(clampf(b.size.x, 8.0, 120.0), clampf(b.size.y, 4.0, 120.0)), "gruppo": ""})
			"light":
				var b := _box(_punti(p))
				var r := float(p.get("radius", 25.0)) * MM
				if b.size == Vector2.ZERO:
					b = Rect2(_v(p.get("center")) - Vector2(r, r), Vector2(r, r) * 2.0)
				if maxf(b.size.x, b.size.y) > 70.0 or not bool(p.get("visible", true)):
					salta.call("luci grandi d'ambiente (GI)")
					continue
				prendi.call("inserti", {"id": _id(nome, usati), "pos": b.get_center(), "forma": "tondo",
					"dim": Vector2(clampf(b.size.x, 8.0, 60.0), clampf(b.size.y, 8.0, 60.0)), "angolo_luce": 0.0,
					"dir": Vector2(0, -1), "colore": _colore(p.get("color", 255))})
			"ramp":
				if (not bool(p.get("collidable", true)) or not bool(p.get("visible", true))) and not acceso_da_script.call(nome):
					salta.call("rampe decorative senza urti")
					continue
				var pv := _punti(p)
				if pv.size() < 2:
					salta.call("forme con meno di 3 punti")
					continue
				# v0.34: rampa più STRETTA della pallina = in VPX è un trucco per fare una guida sottile (le sue sponde) o
				# una decorazione (strisce di LED). Prima diventava una rampa larga 34 mm che invadeva le corsie.
				if maxf(float(p.get("width_bottom", 75.0)), float(p.get("width_top", 60.0))) < SOPRA_PALLINA:
					var hw := maxf(float(p.get("left_wall_height", 0.0)), float(p.get("right_wall_height", 0.0)))
					if minf(float(p.get("height_bottom", 0.0)), float(p.get("height_top", 0.0))) < SOPRA_PALLINA and hw > 0.0:
						var dpr: Array = p["dragpoints"]
						prendi.call("muri", {"id": _id(nome, usati), "tipo": "metallo", "chiuso": false, "senso_unico": false,
							"altezza": clampf(hw * MM, 5.0, 60.0), "controllo": pv,
							"solido_iniziale": bool(p.get("collidable", true)),
							"curvi": dpr.map(func(x): return bool(x.get("smooth", false))),
							"fionda": dpr.map(func(_x): return false), "forza_fionda": 680.0, "lamina": LAMINA_VPX,
							"fisica_vpx": fisica_pezzo(p, mat_t)})
					else:
						salta.call("rampe più strette della pallina (decorazioni)")
					continue
				var sospesa := minf(float(p.get("height_bottom", 0.0)), float(p.get("height_top", 0.0))) >= SOPRA_PALLINA
				var hb := float(p.get("height_bottom", 0.0)) * MM
				var ht := float(p.get("height_top", 50.0)) * MM
				var tot := 0.0
				for i in range(1, pv.size()):
					tot += pv[i].distance_to(pv[i - 1])
				var acc := 0.0
				var pts: Array = []
				for i in pv.size():
					if i > 0:
						acc += pv[i].distance_to(pv[i - 1])
					pts.append(Vector3(pv[i].x, pv[i].y, snappedf(lerpf(hb, ht, acc / maxf(tot, 1.0)), 1.0)))
				var filo := int(p.get("type", 0)) != 0
				var er := {"id": "", "nome": nome, "punti": pts, "stile": "filo" if filo else "",
					"frecce": false, "larghezza": clampf(float(p.get("width_bottom", 75.0)) * MM, 34.0, 160.0), "mezze": mezze_rampa(p),
					"solida": true, "solido_iniziale": bool(p.get("collidable", true)),
					"z_inizio_prop": snappedf(hb, 1.0),
					"fisica_vpx": fisica_pezzo(p, mat_t)}
				if sospesa:
					# v0.34: rampa tutta sopra la pallina: dal piano non ci si sale. Si tiene solo se continua un'altra
					# rampa (comincia dove quella finisce): l'editor poi le collega da solo. Si decide alla fine.
					# G6 (a-5): se lo script ne accende/spegne la collisione si tiene comunque: è un pezzo che in partita
					# cambia (spenta all'avvio), non una decorazione.
					sospese.append([nome, er])
					continue
				er["id"] = _id(nome, usati)
				prendi.call("rampe", er)
			"plunger":
				plunger = p
			"primitive", "decal", "flasher", "textbox", "timer", "partgroup", "lightseq", "dispreel", "ball":
				salta.call("oggetti 3D, immagini, scritte e timer (non si convertono)")
			_:
				salta.call("altri pezzi (%s)" % tipo)
	# v0.34: rampe sospese che continuano un'altra rampa (inizio a meno di 30 mm dalla sua fine, altezza simile)
	var cambiato := true
	while cambiato and not sospese.is_empty():
		cambiato = false
		for x in sospese.duplicate():
			var p0: Vector3 = x[1]["punti"][0]
			var pn: Vector3 = x[1]["punti"][x[1]["punti"].size() - 1]
			for r in d["rampe"]:
				var fine: Vector3 = r["punti"][r["punti"].size() - 1]
				var inizio: Vector3 = r["punti"][0]
				var unita := false
				if Vector2(fine.x, fine.y).distance_to(Vector2(p0.x, p0.y)) < 30.0 and absf(fine.z - p0.z) < 15.0:
					unita = true
				elif Vector2(fine.x, fine.y).distance_to(Vector2(pn.x, pn.y)) < 30.0 and absf(fine.z - pn.z) < 15.0:
					x[1]["punti"].reverse()       # disegnata al contrario in VPX: si gira
					unita = true
				elif Vector2(inizio.x, inizio.y).distance_to(Vector2(pn.x, pn.y)) < 30.0 and absf(inizio.z - pn.z) < 15.0:
					unita = true                  # questa porta nell'altra
				if unita:
					corrente["nome"] = x[0]
					x[1]["id"] = _id(str(x[0]), usati)
					prendi.call("rampe", x[1])
					sospese.erase(x)
					cambiato = true
					break
	for _x in sospese.duplicate():
		# G6 (a-5): una rampa sospesa che lo script accende/spegne si tiene lo stesso (spenta all'avvio: non collide),
		# altrimenti in partita non ci sarebbe niente da accendere
		if acceso_da_script.call(str(_x[0])):
			corrente["nome"] = _x[0]
			_x[1]["id"] = _id(str(_x[0]), usati)
			prendi.call("rampe", _x[1])
			sospese.erase(_x)
	for _x in sospese:
		salta.call("rampe sospese, senza imbocco dal piano né da un'altra rampa")
	# G6-G: `z_inizio_prop` è la quota MISURATA del PUNTO D'INIZIO (height_bottom del pezzo in VPX): deve sempre
	# combaciare con `punti[0]`. Se una rampa è stata girata qui sopra (`punti.reverse()`, disegnata al contrario in VPX)
	# il suo inizio è l'altro capo, alla quota di height_top: senza questa riga la misura resterebbe quella del vecchio
	# primo punto e a ogni rigenerazione l'editor riporterebbe la rampa 17-22 mm più in basso, staccandola dalla rampa
	for r in d["rampe"]:
		if r is Dictionary and r.has("z_inizio_prop") and r.get("punti", []).size() >= 2:
			r["z_inizio_prop"] = snappedf(float(r["punti"][0].z), 1.0)
	corrente["nome"] = ""
	# palette: il motore vuole «sx» e «dx» come le due principali (le più basse a sinistra e a destra)
	var pal: Array = d["palette"]
	pal.sort_custom(func(a, b): return a["perno"].y > b["perno"].y)
	for lato in [["sx", 1.0], ["dx", -1.0]]:
		for e in pal:
			if e["verso"] == lato[1]:
				usati.erase(e["id"])
				e["id"] = lato[0]
				break
	# lancio: dove sta la molla di VPX; la corsia di lancio è tutto ciò che sta a destra della sua sponda
	if not plunger.is_empty():
		var pc := _v(plunger.get("center"))
		var lw := float(plunger.get("width", 25.0)) * MM
		# in VPX «center» è il fondo della molla: la punta a riposo sta più su di corsa × (1 − park_position)
		var punta := pc.y - float(plunger.get("stroke", 80.0)) * MM * (1.0 - float(plunger.get("park_position", 0.0)))
		d["lancio"] = {"pos": Vector2(pc.x, punta - 14.5), "corsia_x": pc.x - lw - 6.0}
		nomi[str(plunger.get("nome", ""))] = true
	else:
		d["lancio"] = {"pos": Vector2(w - 15.0, h - 40.0), "corsia_x": w - 30.0}
		saltati["manca la molla di lancio: messa in basso a destra"] = 1
	d["campo"] = float(d["lancio"]["corsia_x"])
	var cx := w * 0.5
	if pal.size() >= 2:
		cx = 0.0
		for e in pal.slice(0, 2):
			cx += e["perno"].x * 0.5
	d["centro_x"] = cx
	if not gate_lancio.is_empty():
		var g: Vector2 = gate_lancio["pos"]
		var a := float(gate_lancio["angolo"])
		var mezzo := Vector2(cos(a), sin(a)) * float(gate_lancio["larghezza"]) * 0.5
		d["cancello"] = [g - mezzo, g + mezzo]
		d["cancelli"].erase(gate_lancio)
		presi["cancelli"] = int(presi.get("cancelli", 1)) - 1
	else:
		d["cancello"] = [Vector2(-60, -60), Vector2(-59, -60)]   # nessun cancelletto di lancio: fuori dal tavolo
	return {"presi": presi, "saltati": saltati, "nomi": nomi}
