@tool
## IMPORTA LA GRAFICA COTTA DA VPX (Pinball Editor 2D v0.34, 27/11/2026).
## Dopo «Importa → Tavolo di Visual Pinball X» (forme e fisica), questa funzione porta nel tavolo le IMMAGINI cotte
## dall'esportazione 2D di VPX (cartella «<tavolo>_2d»: play2d.json, fondo.png, sopra.png, atlas.png, palla.png):
##  - fondo: il piano con tutti i pezzi fissi, ritagliato esattamente sul rettangolo del tavolo (mm);
##  - sopra: ciò che sta sopra la pallina sul piano (rampe, fili, plastiche) → decorazione «sopra» bloccata;
##  - pezzi mobili: palette, spinner, cancelletti, bersagli, bumper, luci e molla ricevono le loro immagini a fotogrammi
##    (grafica/cotto.gd), riconosciuti dal nome che avevano in VPX;
##  - pallina: l'immagine della pallina di VPX.
## I pezzi fissi (muri, gomme, rampe, buche…) diventano «solo fisica»: si vedono nel fondo, la pallina li sente uguale,
## nell'editor restano un contorno che si può spostare e cambiare. Funziona per OGNI tavolo cotto con la vista piatta
## dall'alto (quella dell'editor); con altre viste si ferma e lo dice.
## Nessun codice di VPX: si leggono solo i file dell'esportazione (formato nostro) e le matrici della telecamera.
class_name ImportaCottura

const MM := ImportaVPX.MM
const LATO_FONDO := 2048                  # limite del Raspberry: 2048 px per lato
## tipo nell'esportazione → elenco dei pezzi nell'editor
const TIPI := {"flipper": "palette", "spinner": "spinner", "cancello": "cancelli", "bersaglio": "bersagli",
	"bumper": "bumper", "luce": "inserti"}
## pezzi fissi che si vedono nel fondo
const FISSI := ["muri", "elastici", "buche", "kickback", "piani", "fionde", "rampe"]
const Pacchetto := preload("pacchetto_cottura.gd")   # 0.37: controllo del pacchetto versionato

static func importa(desc: Dictionary, cartella: String) -> Dictionary:
	var rapporto := Pacchetto.verifica(cartella)
	if rapporto["livello"] == Pacchetto.ERRORE:
		return {"ok": false, "messaggio": "Importazione non riuscita.\n" + str(rapporto["testo"]), "rapporto": rapporto}
	var fj := cartella.path_join("play2d.json")
	if not FileAccess.file_exists(fj):
		return {"ok": false, "messaggio": "In questa cartella non c'è una cottura di VPX (manca play2d.json)"}
	var js = JSON.parse_string(FileAccess.get_file_as_string(fj))
	if not js is Dictionary or not js.get("inv_vp") is Array or (js["inv_vp"] as Array).size() != 16 or not js.get("parti") is Array:
		return {"ok": false, "messaggio": "play2d.json non è leggibile (esportazione troppo vecchia?): rifai la cottura"}
	var W := float(js.get("larghezza", 0))
	var H := float(js.get("altezza", 0))
	var vp := _inverti(js["inv_vp"])
	if vp.is_empty() or W <= 0.0 or H <= 0.0:
		return {"ok": false, "messaggio": "La telecamera della cottura non è valida: rifai la cottura"}
	var dim: Vector2 = desc.get("dimensioni", Vector2(514, 1142))
	var t_vpx: Vector2 = desc.get("vpx_tavolo", dim / MM)
	# angoli del tavolo nell'immagine
	var p00 := _px(vp, W, H, Vector2.ZERO)
	var p10 := _px(vp, W, H, Vector2(t_vpx.x, 0))
	var p01 := _px(vp, W, H, Vector2(0, t_vpx.y))
	var p11 := _px(vp, W, H, t_vpx)
	var largo_su := p10.x - p00.x
	var largo_giu := p11.x - p01.x
	if absf(largo_su - largo_giu) > 0.01 * absf(largo_su) or absf(p10.y - p00.y) > 2.0 or absf(p01.x - p00.x) > 2.0:
		return {"ok": false, "messaggio": "La cottura non è vista piatta dall'alto (il tavolo è in prospettiva): rifalla con il profilo «editor_dallalto»"}
	# pixel -> mm (vista dall'alto: trasformazione semplice, uguale in ogni punto)
	var asse_x := (p10 - p00) / dim.x            # pixel per ogni mm lungo x
	var asse_y := (p01 - p00) / dim.y
	var a_mm := Transform2D(asse_x, asse_y, p00).affine_inverse()
	var px_mm := asse_x.length()
	if not desc.get("immagini") is Dictionary:
		desc["immagini"] = {}
	var lib: Dictionary = desc["immagini"]
	var fatto := {"fondo": false, "sopra": false, "pallina": false, "molla": false}
	var ritaglio := Rect2i(Vector2i(p00.round()), Vector2i((p11 - p00).round()))
	# 1) fondo
	# (si salva dopo il punto 4: prima ci si sommano le luci sempre accese, es. l'illuminazione generale GI)
	var img := Image.load_from_file(cartella.path_join("fondo.png"))
	var fondo_img: Image = img.get_region(ritaglio) if img else null
	if fondo_img:
		fondo_img.convert(Image.FORMAT_RGBA8)
	# luci: cosa fa lo script del tavolo (sempre accese, lampeggianti, legate a un pezzo o a una situazione)
	var sl := LuciScriptVPX.analizza(str(desc.get("vpx_pack", "")))
	var luci_fondo := 0
	# 2) strato sopra la pallina
	desc["decorazioni"] = (desc.get("decorazioni", []) as Array).filter(func(de): return str(de.get("id", "")) != "cotto_sopra")
	img = Image.load_from_file(cartella.path_join("sopra.png")) if FileAccess.file_exists(cartella.path_join("sopra.png")) else null
	if img:
		var sopra := img.get_region(ritaglio)
		if sopra.get_used_rect().size != Vector2i.ZERO:
			lib["cotto_sopra"] = _png(_adatta(sopra, LATO_FONDO))
			desc["decorazioni"].append({"id": "cotto_sopra", "pos": dim * 0.5, "dim": dim, "angolo": 0.0, "sopra": true,
				"bloccata": true, "immagine": {"nome": "cotto_sopra", "modo": "sostituisce", "dim": dim}})
			fatto["sopra"] = true
	# 2b) immagini piatte di VPX (flasher: scritte e figurine sopra le luci, dischi, decorazioni). Il gioco 2D di VPX le
	# disegna dal vivo, quindi NON sono nel fondo cotto: si prendono dal tavolo in formato aperto (cartella pack).
	var flasher := _flasher(desc, dim)
	var mec := MeccanicheScriptVPX.applica(desc)   # porte e decorazioni che girano, dallo script del tavolo
	# 3) pallina: prima l'immagine che il tavolo usa davvero (VPX: «ball image» o quella che lo script mette), poi la
	# pallina vera cotta nell'atlante, ultima la pallina d'acciaio generica dell'esportazione (palla.png)
	# v0.35 (D-030): l'atlante può avere più pagine (atlas.png, atlas_1.png…, ognuna al massimo 2048 × 2048)
	var pagine: Array = []
	for k in 64:
		var fp := cartella.path_join("atlas.png" if k == 0 else "atlas_%d.png" % k)
		if not FileAccess.file_exists(fp):
			break
		pagine.append(Image.load_from_file(fp))
	var atlante: Image = pagine[0] if not pagine.is_empty() else null
	var pal := _pallina(desc, js, cartella, pagine)
	if pal["img"] != null:
		lib["pallina"] = _png(pal["img"])
		desc["pallina_img"] = "pallina"
		fatto["pallina"] = true
		fatto["pallina_da"] = pal["da"]
	# 4) pezzi mobili dall'atlante
	var presi := {}
	var mancanti: Array = []
	var luci_ambiente := 0
	var immagini := 0
	if atlante:
		for p in js["parti"]:
			var tipo := str(p.get("tipo", ""))
			var nome := str(p.get("nome", ""))
			var fot: Array = p.get("fotogrammi", [])
			if fot.is_empty():
				continue
			var e := {}
			var chiave := ""
			var zona := Rect2()               # dove può stare l'immagine del pezzo (mm): taglia gli oggetti vicini
			if tipo == "lanciatore":
				e = desc.get("lancio", {})
				chiave = "lancio"
				var lp: Vector2 = e.get("pos", Vector2.ZERO)
				zona = Rect2(Vector2(lp.x - 20.0, lp.y - 40.0), Vector2(40.0, dim.y - lp.y + 60.0))
			elif TIPI.has(tipo):
				chiave = TIPI[tipo]
				e = _trova(desc, chiave, nome)
				if e.is_empty():
					if chiave == "inserti":
						# luci grandi d'ambiente (GI) e lampi: il convertitore non le prende. Se lo script le tiene SEMPRE
						# accese (es. «GiOn» all'inizio della partita) si sommano una volta per tutte al fondo.
						if fondo_img and sl["accese"].has(nome.to_lower()):
							for q in fot.slice(0, 1):
								_somma(fondo_img, _pagina(pagine, q), q, Vector2i(int(q.get("x", 0)), int(q.get("y", 0))) - ritaglio.position)
							luci_fondo += 1
						else:
							luci_ambiente += 1
					else:
						mancanti.append(nome)
					continue
				zona = _zona(chiave, e)
			else:
				continue                      # palla: già presa da palla.png
			var valori: Array = fot.map(func(q): return float(q.get("valore", 0.0)))
			var fs := _normalizza(tipo, valori)
			if tipo == "flipper" and e.get("vpx_angoli") is Vector2:
				# 0 = riposo, 1 = alzata, dagli angoli veri di VPX: l'esportazione mette le immagini in ordine di angolo,
				# che per la paletta sinistra è dall'alzata al riposo (era al contrario)
				var va: Vector2 = e["vpx_angoli"]
				if absf(va.y - va.x) > 0.1:
					fs = valori.map(func(x): return clampf((wrapf(rad_to_deg(float(x)) - va.x, -180.0, 180.0)) / (va.y - va.x), 0.0, 1.0))
			var c := {"f": [], "img": [], "rect": [], "ciclico": tipo == "spinner"}
			for i in fot.size():
				var q: Dictionary = fot[i]
				var w := int(q.get("w", 0))
				var h := int(q.get("h", 0))
				if w <= 0 or h <= 0:
					continue
				var at: Image = _pagina(pagine, q)
				if at == null:
					continue
				var reg := Rect2i(int(roundf(float(q["u0"]) * at.get_width())), int(roundf(float(q["v0"]) * at.get_height())), w, h)
				var pezzo := at.get_region(reg)
				# solo la parte che sta nella zona del pezzo (l'esportazione a volte prende anche un oggetto vicino)
				var o := Vector2(float(q.get("x", 0)), float(q.get("y", 0)))
				var z0 := (a_mm.affine_inverse() * zona.position) - o
				var z1 := (a_mm.affine_inverse() * zona.end) - o
				var taglio := Rect2i(Vector2i(z0.min(z1).floor()), Vector2i((z0.max(z1) - z0.min(z1)).ceil())).intersection(Rect2i(0, 0, w, h))
				if taglio.size.x <= 0 or taglio.size.y <= 0:
					continue
				pezzo = pezzo.get_region(taglio)
				var usato := pezzo.get_used_rect()
				if usato.size.x <= 0 or usato.size.y <= 0:
					continue
				pezzo = pezzo.get_region(usato)
				var alto_sx := o + Vector2(taglio.position + usato.position)
				var n_img := "c_%s_%s_%d" % [chiave, str(e.get("id", nome)), i]
				lib[n_img] = _png(pezzo)
				c["f"].append(fs[i])
				c["img"].append(n_img)
				c["rect"].append(Rect2(a_mm * alto_sx, Vector2(usato.size) / px_mm))
				immagini += 1
				if q.get("perno") is Array and str(q.get("modo", "")) != "":
					# v0.35 (D-030): una sola immagine, mossa dal gioco attorno al perno vero della cottura
					c["modo"] = str(q["modo"])
					c["perno"] = a_mm * Vector2(float(q["perno"][0]), float(q["perno"][1]))
					c["valore"] = float(q.get("valore", 0.0))
					c["scala_min"] = float(q.get("scala_min", 0.02))
					if q.get("asse") is Array:
						c["asse"] = (a_mm.basis_xform(Vector2(float(q["asse"][0]), float(q["asse"][1])))).normalized()
			if (c["img"] as Array).is_empty():
				continue
			e["cotto"] = c
			if chiave == "inserti":
				e["luce_cotta"] = true        # immagine della luce accesa: si somma al fondo (come la luce vera)
				LuciScriptVPX.applica(e, nome, sl, desc)
			presi[chiave] = int(presi.get(chiave, 0)) + 1
	if fondo_img:
		lib["fondo_tavolo"] = _png(_adatta(fondo_img, LATO_FONDO))
		desc["fondo"] = "fondo_tavolo"
		fatto["fondo"] = true
	# 4a) informazioni per l'editor scritte dalla cottura (editor2d.json, file a parte: il gioco 2D di VPX non lo legge)
	var info := _info_editor(desc, cartella)
	if FileAccess.file_exists(cartella.path_join("editor2d.json")):
		desc["vpx_cottura"] = cartella         # 0.36: il motore VPX (TavoloVPX) si costruisce da qui
	ImportaVPX.aggiorna_mezze(desc)           # tavoli importati prima del 28/11: rampe larghe come in VPX
	# 4b) tabellone: lo schienale del tavolo VPX (.directb2s) se c'è, altrimenti resta quello dell'editor
	var tab_msg := ""
	var b2s := ImportaTabellone.cerca([str(desc.get("vpx_pack", "")), cartella])
	if b2s != "":
		var rt := ImportaTabellone.metti(desc, ImportaTabellone.leggi(b2s), b2s.get_file())
		tab_msg = " Tabellone: %s." % ("schienale «%s»" % b2s.get_file() if rt["ok"] else "schienale illeggibile, resta quello dell'editor")
	else:
		tab_msg = " Tabellone: nessuno schienale (.directb2s) del tavolo, resta quello dell'editor."
	# 5) pezzi fissi: si vedono nel fondo, qui resta la fisica
	var fissi := 0
	if fatto["fondo"]:
		for k in FISSI:
			for e in desc.get(k, []):
				if e is Dictionary and str(e.get("id", "")) != "sponda":
					e["solo_fisica"] = true
					fissi += 1
		desc["grafica_cotta"] = true
		desc["aspetto"] = "piatto"        # vista dall'alto vera: niente spostamenti del finto 3D sopra le immagini
	var parti: Array = []
	for k in presi:
		parti.append("%d %s" % [presi[k], SchedeEditor.scheda(k).get("breve", SchedeEditor.scheda(k).get("nome", k)).to_lower() if k != "lancio" else "molla"])
	var msg := "Grafica cotta importata: %s%s%s; %s (%d immagini). %d pezzi fissi ora «solo fisica» (si vedono nel fondo)." % [
		"fondo" if fatto["fondo"] else "SENZA fondo", ", strato sopra la pallina" if fatto["sopra"] else "",
		", pallina" if fatto["pallina"] else "", ", ".join(parti) if not parti.is_empty() else "nessun pezzo mobile", immagini, fissi]
	if flasher > 0:
		msg += " %d immagini piatte (flasher) come decorazioni." % flasher
	if fatto["pallina"]:
		msg += " Pallina: %s." % fatto["pallina_da"]
	var cl := LuciScriptVPX.conta(desc)
	msg += " Luci: %d con la loro regola dallo script (%s), %d da rifare nei mattoncini." % [cl["con_regola"], cl["riassunto"], cl["senza"]]
	if luci_fondo > 0:
		msg += " %d luci sempre accese (illuminazione generale) messe nel fondo." % luci_fondo
	if luci_ambiente > 0:
		msg += " %d luci d'ambiente o lampi non usate (non sono luci del piano)." % luci_ambiente
	if int(mec["porte"]) + int(mec["girano"]) + int(mec.get("magneti", 0)) > 0:
		msg += " Dallo script: %d porte che si aprono da sole, %d decorazioni che girano, %d magneti." % [mec["porte"], mec["girano"], mec.get("magneti", 0)]
	if not (mec.get("magneti_da_fare", []) as Array).is_empty():
		msg += " DA FARE: " + "; ".join(mec["magneti_da_fare"]) + "."
	msg += tab_msg
	msg += " " + Pacchetto.breve(rapporto)
	if str(info.get("messaggio", "")) != "":
		msg += " " + str(info["messaggio"])
	if not mancanti.is_empty():
		msg += " Non trovati nel tavolo (%d): %s." % [mancanti.size(), ", ".join(mancanti.slice(0, 8)) + ("…" if mancanti.size() > 8 else "")]
	return {"ok": fatto["fondo"], "messaggio": msg if fatto["fondo"] else "Manca fondo.png: " + msg, "presi": presi,
		"mancanti": mancanti, "immagini": immagini, "fissi": fissi, "luci": cl, "luci_fondo": luci_fondo,
		"tabellone": b2s, "pallina_da": str(fatto.get("pallina_da", "")), "rapporto": rapporto}

## TOLLERANZA DI VPX negli urti: il suo motore lascia passare la pallina in un varco più stretto di qualche centesimo
## di millimetro (risolve le piccole sovrapposizioni); il nostro è rigido. Con la stessa misura la pallina restava
## incastrata dove i progettisti di VPX hanno lasciato un varco «giusto giusto» (tavolo pilota: 49,9 unità per una
## pallina da 50). Si toglie 0,1 mm al raggio solo per gli urti: una differenza che non si vede.
const TOLLERANZA_VPX := 0.1

## Legge editor2d.json (scritto dalla cottura): misura vera della pallina (anche se la decide lo script) e forme esatte
## degli urti di VPX (salvate nel tavolo per i controlli e le ricostruzioni). Senza il file non cambia niente.
static func _info_editor(desc: Dictionary, cartella: String) -> Dictionary:
	var f := cartella.path_join("editor2d.json")
	if not FileAccess.file_exists(f):
		return {"messaggio": "(cottura senza informazioni per l'editor: rifalla con il VPX aggiornato per la fisica esatta)"}
	var j = JSON.parse_string(FileAccess.get_file_as_string(f))
	if not j is Dictionary:
		return {"messaggio": "(editor2d.json illeggibile)"}
	var r := float((j.get("pallina", {}) as Dictionary).get("raggio", 25.0)) * MM
	desc["raggio_pallina"] = maxf(5.0, r - TOLLERANZA_VPX)
	desc["raggio_pallina_vpx"] = r
	var urti: Array = j.get("urti", []) if j.get("urti") is Array else []
	var stretti := varchi_stretti(urti, r)
	desc["vpx_varchi_stretti"] = stretti
	# v0.35: parametri fisici veri del tavolo (cottura formato 2) e misure dei tiri giocati in VPX (misura2d.json)
	var fv := MisuraFisicaVPX.applica(desc, cartella, j)
	var msg := "Fisica da VPX: pallina %.2f mm di raggio (come in VPX), %d forme di urto lette, %d varchi «giusti giusti» resi passabili come in VPX." % [r, urti.size(), stretti.size()]
	if int(fv["palette"]) > 0:
		msg += " %d palette con i loro angoli veri." % fv["palette"]
	if bool(fv["misura"]):
		msg += " Misura dei tiri in VPX usata: gravità %d mm/s², movimento vero delle palette, %d bumper e %d fionde con la loro spinta." % [int(fv["gravita"]), fv["bumper"], fv["fionde"]]
	if int(fv.get("passa", 0)) > 0:
		msg += " %d muri che in VPX la pallina non tocca (troppo bassi o sospesi): senza collisione." % fv["passa"]
	if int(fv.get("kicker", 0)) > 0:
		msg += " %d kicker con l'uscita misurata." % fv["kicker"]
	elif j.get("fisica") is Dictionary:
		msg += " (Per la fisica uguale a VPX: fai anche la misura dei tiri, vpx_linux/misura_2d.py.)"
	return {"urti": urti.size(), "raggio": r, "stretti": stretti, "fisica": fv, "messaggio": msg}

## Varchi tra due pezzi diversi, all'altezza della pallina sul piano, più stretti della pallina ma entro la tolleranza
## di VPX: [centro (mm), larghezza (mm), pezzo A, pezzo B]. Solo linee e cerchi (le pareti verticali del piano).
static func varchi_stretti(urti: Array, r_mm: float) -> Array:
	var seg: Array = []               # [a, b, nome] in mm; i cerchi come punto con raggio
	var cer: Array = []
	var alto := 2.0 * r_mm / MM       # unità VPX: la pallina sul piano va da 0 a 2r
	for u in urti:
		if not u is Dictionary:
			continue
		var z: Array = u.get("z", [0, 0])
		if z.size() < 2 or float(z[0]) > alto * 0.9 or float(z[1]) < 1.0:
			continue
		var p: Array = u.get("p", [])
		match str(u.get("tipo", "")):
			"linea", "fionda":
				if p.size() >= 4:
					seg.append([Vector2(float(p[0]), float(p[1])) * MM, Vector2(float(p[2]), float(p[3])) * MM, str(u.get("parte", ""))])
			"cerchio":
				if p.size() >= 3:
					cer.append([Vector2(float(p[0]), float(p[1])) * MM, float(p[2]) * MM, str(u.get("parte", ""))])
	var out: Array = []
	var visti := {}
	var d_min := 2.0 * r_mm - 2.0 * TOLLERANZA_VPX - 0.05
	var d_max := 2.0 * r_mm
	for i in seg.size():
		for k in range(i + 1, seg.size()):
			if seg[i][2] == seg[k][2]:
				continue
			var dd := _dist_seg(seg[i][0], seg[i][1], seg[k][0], seg[k][1])
			if dd[0] >= d_min and dd[0] < d_max:
				var chiave := "%s|%s" % [seg[i][2], seg[k][2]]
				if not visti.has(chiave):
					visti[chiave] = true
					out.append([dd[1], dd[0], seg[i][2], seg[k][2]])
	return out

## Distanza minima tra due segmenti e punto di mezzo del varco.
static func _dist_seg(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Array:
	var best := INF
	var mid := Vector2.ZERO
	for q in [[a, c, d], [b, c, d], [c, a, b], [d, a, b]]:
		var p: Vector2 = Geometry2D.get_closest_point_to_segment(q[0], q[1], q[2])
		var l: float = p.distance_to(q[0])
		if l < best:
			best = l
			mid = (p + Vector2(q[0])) * 0.5
	return [best, mid]

## Pallina: {"img": Image o null, "da": da dove}. Ordine: immagine del tavolo VPX (cartella pack) → pallina vera cotta
## (atlante, tipo «palla») → palla.png (pallina d'acciaio generica dell'esportazione).
## Pagina dell'atlante di un fotogramma (cotture vecchie: una pagina sola).
static func _pagina(pagine: Array, q: Dictionary) -> Image:
	var k := int(q.get("pagina", 0))
	return pagine[k] if k >= 0 and k < pagine.size() else null

static func _pallina(desc: Dictionary, js: Dictionary, cartella: String, pagine: Array) -> Dictionary:
	var pack := str(desc.get("vpx_pack", ""))
	var nome := LuciScriptVPX.immagine_pallina(pack)
	if nome != "":
		for est in ["png", "webp", "jpg", "jpeg", "bmp"]:
			var f := pack.path_join("images").path_join(nome + "." + est)
			if FileAccess.file_exists(f):
				var im := Image.load_from_file(f)
				if im:
					return {"img": _disco(im, 128), "da": "immagine «%s» del tavolo" % nome}
	for p in js.get("parti", []):
		if str(p.get("tipo", "")) == "palla" and not (p.get("fotogrammi", []) as Array).is_empty():
			var q: Dictionary = p["fotogrammi"][0]
			var at: Image = _pagina(pagine, q)
			if at:
				var w := int(q.get("w", 0))
				var h := int(q.get("h", 0))
				if w > 4 and h > 4:
					var reg := Rect2i(int(roundf(float(q["u0"]) * at.get_width())), int(roundf(float(q["v0"]) * at.get_height())), w, h)
					return {"img": _disco(at.get_region(reg), 128), "da": "pallina vera cotta da VPX"}
	if FileAccess.file_exists(cartella.path_join("palla.png")):
		var im2 := Image.load_from_file(cartella.path_join("palla.png"))
		if im2:
			return {"img": im2, "da": "pallina d'acciaio generica (il tavolo non ne ha una sua)"}
	return {"img": null, "da": ""}

## Immagine quadrata → pallina rotonda di lato n px con il bordo morbido (fuori dal cerchio trasparente).
static func _disco(src: Image, n: int) -> Image:
	var im := src.duplicate() as Image
	im.convert(Image.FORMAT_RGBA8)
	var lato := mini(im.get_width(), im.get_height())
	im = im.get_region(Rect2i((im.get_width() - lato) / 2, (im.get_height() - lato) / 2, lato, lato))
	im.resize(n, n, Image.INTERPOLATE_LANCZOS)
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length() / (n * 0.5)
			var col := im.get_pixel(x, y)
			col.a *= clampf((1.0 - d) * n * 0.5, 0.0, 1.0)
			im.set_pixel(x, y, col)
	return im

## Somma (come una luce: colore × trasparenza) un fotogramma dell'atlante al fondo, nel punto `dove` (pixel del fondo).
static func _somma(fondo: Image, atlante: Image, q: Dictionary, dove: Vector2i) -> void:
	var w := int(q.get("w", 0))
	var h := int(q.get("h", 0))
	if w <= 0 or h <= 0:
		return
	var reg := Rect2i(int(roundf(float(q["u0"]) * atlante.get_width())), int(roundf(float(q["v0"]) * atlante.get_height())), w, h)
	var dst := Rect2i(dove, Vector2i(w, h)).intersection(Rect2i(Vector2i.ZERO, fondo.get_size()))
	if dst.size.x <= 0 or dst.size.y <= 0:
		return
	var pezzo := atlante.get_region(Rect2i(reg.position + dst.position - dove, dst.size))
	pezzo.convert(Image.FORMAT_RGBA8)
	var base := fondo.get_region(dst)
	var a := pezzo.get_data()
	var b := base.get_data()
	var i := 0
	while i < a.size():
		var al := a[i + 3]
		if al > 0:
			b[i] = mini(255, b[i] + (a[i] * al) / 255)
			b[i + 1] = mini(255, b[i + 1] + (a[i + 1] * al) / 255)
			b[i + 2] = mini(255, b[i + 2] + (a[i + 2] * al) / 255)
		i += 4
	fondo.blit_rect(Image.create_from_data(dst.size.x, dst.size.y, false, Image.FORMAT_RGBA8, b), Rect2i(Vector2i.ZERO, dst.size), dst.position)

## Flasher visibili del tavolo VPX (cartella pack ricordata dal convertitore) → decorazioni con la loro immagine:
## sotto la pallina se stanno sul piano, «sopra» se sono più alte della pallina. Saltati: ombre della pallina, flasher
## luminosi (si sommano alla luce: li accende lo script), fuori dal tavolo, senza immagine. Restituisce quanti.
static func _flasher(desc: Dictionary, dim: Vector2) -> int:
	desc["decorazioni"] = (desc.get("decorazioni", []) as Array).filter(func(de): return not bool(de.get("da_flasher", false)))
	var pack := str(desc.get("vpx_pack", ""))
	var dp := pack.path_join("parts")
	if pack == "" or not DirAccess.dir_exists_absolute(dp):
		return 0
	var lib: Dictionary = desc["immagini"]
	var n := 0
	for f in DirAccess.get_files_at(dp):
		if f.get_extension() != "json":
			continue
		var p = JSON.parse_string(FileAccess.get_file_as_string(dp.path_join(f)))
		if not p is Dictionary or str(p.get("$type", "")) != "flasher" or not bool(p.get("visible", true)):
			continue
		var nome := f.get_basename()
		var im := str(p.get("image", ""))
		if im == "" or bool(p.get("add_blend", false)) or "shadow" in nome.to_lower():
			continue
		var pv := ImportaVPX._punti(p)
		var r := ImportaVPX._box(pv)
		if r.size.x < 2.0 or r.size.y < 2.0 or not Rect2(Vector2.ZERO, dim).has_point(r.get_center()):
			continue
		var file := ""
		for est in ["png", "webp", "jpg", "jpeg", "bmp"]:
			if FileAccess.file_exists(pack.path_join("images").path_join(im + "." + est)):
				file = pack.path_join("images").path_join(im + "." + est)
				break
		if file == "":
			continue
		var dati := PittorePezzi.importa(file, 2048 if maxf(r.size.x, r.size.y) > 300.0 else 1024)
		if dati == "":
			continue
		var n_img := "flasher_" + nome.to_lower().validate_filename()
		lib[n_img] = dati
		desc["decorazioni"].append({"id": "vpx_" + nome.to_lower().validate_filename(), "vpx": nome, "da_flasher": true,
			"pos": r.get_center(), "dim": r.size, "angolo": deg_to_rad(float(p.get("rotation_z", 0.0))),
			"opacita": clampf(float(p.get("alpha", 100.0)) / 100.0, 0.0, 1.0), "sopra": float(p.get("height", 0.0)) >= ImportaVPX.SOPRA_PALLINA,
			"immagine": {"nome": n_img, "modo": "sostituisce", "dim": r.size}})
		n += 1
	return n

## Pezzo dell'editor con quel nome di VPX (campo «vpx» messo dal convertitore; per i tavoli vecchi: l'id).
static func _trova(desc: Dictionary, chiave: String, nome: String) -> Dictionary:
	var id := nome.to_lower().validate_filename().replace(" ", "_").replace("-", "_")
	var per_id := {}
	for e in desc.get(chiave, []):
		if e is Dictionary:
			if str(e.get("vpx", "")) == nome:
				return e
			per_id[str(e.get("id", ""))] = e
	return per_id.get(id, {})

## Zona (mm) in cui sta l'immagine del pezzo.
static func _zona(chiave: String, e: Dictionary) -> Rect2:
	var r := 0.0
	var c: Vector2 = e.get("pos", Vector2.ZERO)
	match chiave:
		"palette":
			c = e["perno"]
			r = float(e.get("lunghezza", 70.0)) + float(e.get("spessore", 11.6)) + 8.0
		"spinner", "cancelli":
			r = float(e.get("larghezza", 40.0)) * 0.5 + 12.0
		"bumper":
			r = float(e.get("raggio", 25.0)) + 12.0
		"bersagli":
			var d: Vector2 = e.get("dim", Vector2(24, 8))
			r = maxf(d.x, d.y) * 0.5 + 12.0
		"inserti":
			var d: Vector2 = e.get("dim", Vector2(20, 20))
			r = maxf(d.x, d.y) * 0.75 + 10.0
	return Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)

## Valori dell'esportazione → 0..1 (vedi grafica/cotto.gd).
static func _normalizza(tipo: String, v: Array) -> Array:
	if v.size() <= 1:
		return [0.0]
	match tipo:
		"spinner":
			return v.map(func(x): return fposmod(float(x) / TAU, 1.0))
		"cancello", "bersaglio":
			var m := 0.0
			for x in v:
				m = maxf(m, absf(float(x)))
			return v.map(func(x): return absf(float(x)) / m if m > 0.0 else 0.0)
		"bumper":
			var lo: float = v.min()
			var hi: float = v.max()
			return v.map(func(x): return (float(x) - lo) / (hi - lo) if hi > lo else 1.0)
	# palette e molla: dal primo fotogramma (riposo) all'ultimo
	var a := float(v[0])
	var b := float(v[v.size() - 1])
	return v.map(func(x): return clampf((float(x) - a) / (b - a), 0.0, 1.0) if absf(b - a) > 1e-6 else 0.0)

## Pixel dell'immagine per un punto del tavolo (unità VPX, sul piano z = 0). Convenzione di VPX: vettore riga × matrice.
static func _px(vp: PackedFloat64Array, W: float, H: float, p: Vector2) -> Vector2:
	var q := [0.0, 0.0, 0.0, 0.0]
	for j in 4:
		q[j] = p.x * vp[j] + p.y * vp[4 + j] + vp[12 + j]
	var X: float = q[0] / q[3]
	var Y: float = q[1] / q[3]
	return Vector2((X + 1.0) * 0.5 * W - 0.5, (1.0 - Y) * 0.5 * H - 0.5)

## Inversa di una matrice 4×4 (16 numeri per righe). Vuota se non si può.
static func _inverti(m: Array) -> PackedFloat64Array:
	var a: Array = []
	for i in 4:
		var riga: Array = []
		for j in 4:
			riga.append(float(m[i * 4 + j]))
		for k in 4:
			riga.append(1.0 if k == i else 0.0)
		a.append(riga)
	for c in 4:
		var piv := c
		for r in range(c + 1, 4):
			if absf(a[r][c]) > absf(a[piv][c]):
				piv = r
		if absf(a[piv][c]) < 1e-18:
			return PackedFloat64Array()
		var tmp = a[c]
		a[c] = a[piv]
		a[piv] = tmp
		var pv: float = a[c][c]
		for k in 8:
			a[c][k] /= pv
		for r in 4:
			if r != c:
				var f: float = a[r][c]
				for k in 8:
					a[r][k] -= f * a[c][k]
	var out := PackedFloat64Array()
	for i in 4:
		for j in 4:
			out.append(a[i][4 + j])
	return out

static func _adatta(img: Image, lato: int) -> Image:
	var m := maxi(img.get_width(), img.get_height())
	if m > lato:
		var k := float(lato) / float(m)
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	return img

static func _png(img: Image) -> String:
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return Marshalls.raw_to_base64(img.save_png_to_buffer())
