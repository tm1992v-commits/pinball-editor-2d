# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## LUCI DALLO SCRIPT DI UN TAVOLO VPX (Pinball Editor 2D v0.34, 28/11/2026).
## In Visual Pinball X quasi tutte le luci del piano partono SPENTE e le accende lo script del tavolo (VBScript).
## Senza questa lettura, nel nostro gioco restavano buie (si vedevano solo durante gli spettacoli di luce).
## Qui si LEGGE il testo dello script (nessun codice di VPX, nessuna esecuzione) per capire, luce per luce:
##  - sempre accesa: una collezione accesa tutta insieme («For each x in aGiLights : x.State = 1», es. GiOn), oppure
##    una luce accesa nel tavolo che lo script non tocca mai;
##  - lampeggia sempre: lampeggiante nel tavolo e mai toccata dallo script;
##  - legata a una situazione, dal nome della routine che la accende: salva-pallina, pallina extra, multiball/jackpot,
##    battaglia/modalità/missione → le regole di luce dell'editor (RegiaDati.MODI_LUCE);
##  - altrimenti legata a un pezzo: accesa dentro «NomePezzo_Hit» → «pezzo già colpito in questa pallina».
## Ciò che resta (contatori, moltiplicatori, sequenze) si rifà con i mattoncini: il messaggio dice quante.
## Le regole scritte a mano dal progettista non si toccano: si cambiano solo quelle messe da qui («luce_da_script»).
class_name LuciScriptVPX

const PAROLE := [["ballsaver", "salva"], ["ballsave", "salva"], ["extraball", "extra"], ["multiball", "multiball"],
	["jackpot", "multiball"], ["battle", "missione_in_corso"], ["mission", "missione_in_corso"], ["mode", "missione_in_corso"]]
## Luci delle battaglie/modalità: accese solo durante una missione fatta con il modello «Battaglie» (prima: durante
## QUALSIASI missione, cioè quasi sempre)
const RIF_PAROLE := {"missione_in_corso": "@battaglie"}

## Legge lo script (cartella pack del tavolo). Nomi delle luci in minuscolo.
static func analizza(pack: String) -> Dictionary:
	var out := {"accese": {}, "lampeggia": {}, "ritmo": {}, "routine": {}, "toccate": {}, "lampi": {}, "script": false}
	if pack == "" or not DirAccess.dir_exists_absolute(pack):
		return out
	var coll := {}
	var dc := pack.path_join("collections")
	if DirAccess.dir_exists_absolute(dc):
		for f in DirAccess.get_files_at(dc):
			var c = JSON.parse_string(FileAccess.get_file_as_string(dc.path_join(f))) if f.get_extension() == "json" else null
			if c is Dictionary and c.get("parts") is Array:
				coll[f.get_basename().to_lower()] = (c["parts"] as Array).map(func(x): return str(x).to_lower())
	var fs := pack.path_join("script.vbs")
	if FileAccess.file_exists(fs):
		out["script"] = true
		var re_sub := RegEx.create_from_string("^\\s*(?:private\\s+|public\\s+)?(?:sub|function)\\s+(\\w+)")
		# 01/12: anche «X.Visible = 1/True» (cartelli luminosi mostrati dallo script, es. «start mission»)
		var re_stato := RegEx.create_from_string("(\\w+)\\.(?:state|visible)\\s*=\\s*(\\w+)")
		var re_for := RegEx.create_from_string("for\\s+each\\s+(\\w+)\\s+in\\s+(\\w+)")
		# 01/12: LAMPO «FlashForMs luce, durata_ms, passo_ms, stato_finale» (funzione scritta dall'autore del tavolo,
		# non copiata: si legge solo la chiamata; il lampo lo fa la nostra regia)
		var re_lampo := RegEx.create_from_string("flashforms\\s+(\\w+)\\s*,\\s*([0-9]+)\\s*,\\s*([0-9]+)\\s*,\\s*(\\w+)")
		var routine := ""
		var giro := {}                       # variabile del For each -> collezione
		for riga0 in FileAccess.get_file_as_string(fs).split("\n"):
			var riga := riga0.to_lower()
			var ap := riga.find("'")
			if ap >= 0:
				riga = riga.substr(0, ap)    # commento VBScript
			var m := re_sub.search(riga)
			if m:
				routine = m.get_string(1)
				giro.clear()
			var ml := re_lampo.search(riga)
			if ml and not riga.strip_edges().begins_with("sub ") and routine != "flashforms":
				var nl := ml.get_string(1)
				if not out["lampi"].has(nl):
					out["lampi"][nl] = []
				out["lampi"][nl].append([routine, int(ml.get_string(2)), int(ml.get_string(3)), ml.get_string(4)])
			for mf in re_for.search_all(riga):
				giro[mf.get_string(1)] = mf.get_string(2)
			for ms in re_stato.search_all(riga):
				var n := ms.get_string(1)
				var v := ms.get_string(2)
				if giro.has(n):
					if v == "1" and coll.has(giro[n]):
						for l in coll[giro[n]]:
							out["accese"][l] = true
					continue
				out["toccate"][n] = true
				if v != "0" and v != "false":
					if not out["routine"].has(n):
						out["routine"][n] = []
					if not routine in out["routine"][n]:
						out["routine"][n].append(routine)
	# stato delle luci nel tavolo: accese o lampeggianti e mai toccate dallo script
	var dp := pack.path_join("parts")
	if DirAccess.dir_exists_absolute(dp):
		for f in DirAccess.get_files_at(dp):
			if f.get_extension() != "json":
				continue
			var t := FileAccess.get_file_as_string(dp.path_join(f))
			if not "\"light\"" in t:
				continue
			var p = JSON.parse_string(t)
			if not p is Dictionary or str(p.get("$type", "")) != "light":
				continue
			var n := f.get_basename().to_lower()
			if out["toccate"].has(n) or out["accese"].has(n):
				continue
			match int(float(p.get("state", 0))):
				1:
					out["accese"][n] = true
				2:
					out["lampeggia"][n] = true
					out["ritmo"][n] = [str(p.get("blink_pattern", "")), float(p.get("blink_interval", 125)) / 1000.0]
	return out

## Regola di luce per l'inserto `e` (nome VPX `nome`) secondo lo script letto.
static func applica(e: Dictionary, nome: String, sl: Dictionary, desc: Dictionary) -> void:
	if str(e.get("luce_modo", "")) != "" and not bool(e.get("luce_da_script", false)):
		return                               # regola scelta dal progettista: resta
	e.erase("luce_modo")
	e.erase("luce_rif")
	e.erase("luce_da_script")
	e.erase("luce_schema")
	e.erase("luce_passo")
	var n := nome.to_lower()
	var modo := ""
	var rif := ""
	if sl["accese"].has(n):
		modo = "accesa"
	elif sl["lampeggia"].has(n):
		modo = "lampeggia"
		var rt: Array = sl.get("ritmo", {}).get(n, ["", 0.125])
		if str(rt[0]).length() >= 2 and "0" in str(rt[0]):
			e["luce_schema"] = str(rt[0])
			e["luce_passo"] = float(rt[1])
	elif sl["routine"].has(n):
		var rr: Array = sl["routine"][n]
		# prima la situazione (una luce di jackpot si accende anche quando colpisci qualcosa, ma è del jackpot)
		for pr in PAROLE:
			for r in rr:
				if pr[0] in str(r):
					modo = pr[1]
					rif = str(RIF_PAROLE.get(modo, ""))
					break
			if modo != "":
				break
		if modo == "":
			for r in rr:
				if str(r).ends_with("_hit"):
					var pz := _pezzo(desc, str(r).trim_suffix("_hit"))
					if pz != "":
						modo = "colpito"
						rif = pz
						break
	# 01/12: lampi quando la pallina colpisce un pezzo («Pezzo_Hit» → FlashForMs): restano anche con un'altra regola
	var lampi: Array = []
	for lp in sl.get("lampi", {}).get(n, []):
		var r := str(lp[0])
		if r.ends_with("_hit"):
			var pz := _pezzo(desc, r.trim_suffix("_hit"))
			if pz != "":
				lampi.append({"pezzo": pz, "durata": float(lp[1]) / 1000.0, "passo": maxf(0.02, float(lp[2]) / 1000.0),
					"finale": 1 if str(lp[3]) in ["1", "true"] else 0})
	e.erase("luce_lampi")
	if not lampi.is_empty():
		e["luce_lampi"] = lampi
		e["luce_da_script"] = true
	if modo == "":
		return
	e["luce_modo"] = modo
	if rif != "":
		e["luce_rif"] = rif
	e["luce_da_script"] = true

## Quante luci cotte hanno una regola e quante no.
static func conta(desc: Dictionary) -> Dictionary:
	var per := {}
	var con := 0
	var senza := 0
	for e in desc.get("inserti", []):
		if not e is Dictionary or not bool(e.get("luce_cotta", false)):
			continue
		var m := str(e.get("luce_modo", ""))
		if m == "":
			senza += 1
		else:
			con += 1
			per[m] = int(per.get(m, 0)) + 1
	var parti: Array = []
	for m in per:
		parti.append("%d %s" % [per[m], m])
	return {"con_regola": con, "senza": senza, "per_modo": per, "riassunto": ", ".join(parti) if not parti.is_empty() else "nessuna"}

## Nome dell'immagine della pallina del tavolo: quella del tavolo, oppure quella che lo script mette (es. «BallImage =
## "ball"» o una tabella «CustomBallImage(0) = "ball"»), solo se l'immagine esiste nel tavolo. "" = nessuna.
static func immagine_pallina(pack: String) -> String:
	if pack == "" or not FileAccess.file_exists(pack.path_join("table.json")):
		return ""
	var esiste := func(n: String) -> bool:
		for est in ["png", "webp", "jpg", "jpeg", "bmp"]:
			if FileAccess.file_exists(pack.path_join("images").path_join(n + "." + est)):
				return true
		return false
	var t = JSON.parse_string(FileAccess.get_file_as_string(pack.path_join("table.json")))
	if t is Dictionary:
		var b := str(t.get("ball_image", ""))
		if b != "" and b != "<None>" and esiste.call(b):
			return b
	var fs := pack.path_join("script.vbs")
	if FileAccess.file_exists(fs):
		var re := RegEx.create_from_string("ballimage[^=\\n]*=\\s*\"([^\"]+)\"")
		for m in re.search_all(FileAccess.get_file_as_string(fs).to_lower()):
			if esiste.call(m.get_string(1)):
				return m.get_string(1)
	return ""

## id del pezzo dell'editor che in VPX si chiamava `nome` (qualsiasi tipo). "" se non c'è.
static func _pezzo(desc: Dictionary, nome: String) -> String:
	for k in desc:
		if not desc[k] is Array:
			continue
		for e in desc[k]:
			if e is Dictionary and str(e.get("vpx", "")).to_lower() == nome:
				return str(e.get("id", ""))
	return ""
