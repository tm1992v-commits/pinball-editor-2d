@tool
## REGOLE FISICHE SCRITTE NELLO SCRIPT DEI TAVOLI VPX (Pinball Editor 2D 0.36-dev, 28/11/2026, D-031).
## Alcuni tavoli cambiano la fisica dallo script (non da VPX): qui si RICONOSCONO dal testo dello script, per tutti i
## tavoli, e il motore le rifà con codice NOSTRO (gli script dei tavoli non sono GPL: si osserva cosa fanno, non si copia).
## Oggi: limitatore di velocità della pallina (es. «ball speed control»: se |vx| o |vy| supera un massimo, la velocità
## si riduce in proporzione), chiamato da un timer del tavolo. 29/11: pezzi resi solidi o no dallo script quando la
## pallina tocca un sensore o un pezzo (Sub NOME_Hit / NOME_UnHit con «PEZZO.Collidable = 0/1» o «CANCELLO.Open = …»
## scritti senza condizioni), es. una porta del corridoio di lancio che si toglie al passaggio della pallina.
class_name ScriptVPX

## pack = cartella del tavolo in formato aperto (VPX -Convert: script.vbs + parts/). Restituisce {"limiti_velocita": [...]}
static func analizza(pack: String) -> Dictionary:
	var out := {"limiti_velocita": [], "regole_pezzi": [], "calci": {}}
	var f := pack.path_join("script.vbs")
	if pack == "" or not FileAccess.file_exists(f):
		return out
	var testo := FileAccess.get_file_as_string(f)
	out["calci"] = calci(testo)
	var righe := testo.split("\n")
	var costanti := {}
	var re_c := RegEx.create_from_string("(?i)^\\s*(?:Const|Dim)?\\s*(\\w+)\\s*=\\s*([0-9.]+)")
	for r in righe:
		var m := re_c.search(r)
		if m:
			costanti[m.get_string(1).to_lower()] = float(m.get_string(2))
	# fattore = ABS(MASSIMO / pallina.VelX): il limitatore
	var re_l := RegEx.create_from_string("(?i)ABS\\(\\s*(\\w+)\\s*/\\s*[\\w()]+\\.VelX\\s*\\)")
	var re_sub := RegEx.create_from_string("(?i)^\\s*(?:Private\\s+|Public\\s+)?Sub\\s+(\\w+)")
	var sub_corrente := ""
	var subs_limite := {}
	for r in righe:
		var ms := re_sub.search(r)
		if ms:
			sub_corrente = ms.get_string(1)
		var ml := re_l.search(r)
		if ml and costanti.has(ml.get_string(1).to_lower()) and sub_corrente != "":
			subs_limite[sub_corrente.to_lower()] = costanti[ml.get_string(1).to_lower()]
	out["regole_pezzi"] = _regole_pezzi(righe)
	if subs_limite.is_empty():
		return out
	# chi chiama quella Sub: un timer (Sub NOME_Timer) → intervallo dal pezzo NOME
	sub_corrente = ""
	for r in righe:
		var ms := re_sub.search(r)
		if ms:
			sub_corrente = ms.get_string(1)
			continue
		if not sub_corrente.to_lower().ends_with("_timer"):
			continue
		var parola := r.strip_edges().split(" ")[0].strip_edges().to_lower()
		if subs_limite.has(parola):
			var timer := sub_corrente.substr(0, sub_corrente.length() - 6)
			var ogni := 10
			var pj := pack.path_join("parts").path_join(timer + ".json")
			if FileAccess.file_exists(pj):
				var d = JSON.parse_string(FileAccess.get_file_as_string(pj))
				if d is Dictionary:
					ogni = int(d.get("timer_interval", 10))
			if ogni <= 0:
				ogni = 10          # timer «a ogni fotogramma»: circa ogni 10-16 ms
			out["limiti_velocita"].append({"max": subs_limite[parola], "ogni_ms": ogni, "timer": timer})
	return out


## Sub NOME_Hit / NOME_UnHit: istruzioni «X.Collidable = v» e «X.Open = v» fuori da ogni If/Select/For.
## Restituisce [{"quando": "hit"|"unhit", "da": NOME, "pezzo": X, "cosa": "solido"|"aperto", "valore": bool}]
static func _regole_pezzi(righe: PackedStringArray) -> Array:
	var out: Array = []
	var re_sub := RegEx.create_from_string("(?i)^\\s*(?:Private\\s+|Public\\s+)?Sub\\s+(\\w+?)_(Hit|UnHit)\\s*(\\(|$)")
	var re_fine := RegEx.create_from_string("(?i)^\\s*End\\s+Sub")
	var re_apre := RegEx.create_from_string("(?i)^\\s*(If\\b.*\\bThen\\s*$|Select\\s+Case|For\\b|Do\\b|While\\b|With\\b)")
	var re_chiude := RegEx.create_from_string("(?i)^\\s*(End\\s+If|End\\s+Select|Next\\b|Loop\\b|Wend\\b|End\\s+With)")
	var re_set := RegEx.create_from_string("(?i)^\\s*(\\w+)\\.(Collidable|Open)\\s*=\\s*(\\w+)\\s*$")
	var da := ""
	var quando := ""
	var livello := 0
	for r in righe:
		var riga := r.split("'")[0]
		if da == "":
			var m := re_sub.search(riga)
			if m:
				da = m.get_string(1)
				quando = m.get_string(2).to_lower()
				livello = 0
			continue
		if re_fine.search(riga):
			da = ""
			continue
		if re_chiude.search(riga):
			livello = maxi(0, livello - 1)
			continue
		if re_apre.search(riga):
			livello += 1
			continue
		if livello > 0 or riga.strip_edges().to_lower().begins_with("if "):
			continue
		for pezzo in riga.split(":"):
			var ms := re_set.search(pezzo)
			if ms == null:
				continue
			var v := ms.get_string(3).to_lower()
			if not v in ["0", "1", "true", "false"]:
				continue
			out.append({"quando": quando, "da": da, "pezzo": ms.get_string(1), "cosa": "solido" if ms.get_string(2).to_lower() == "collidable" else "aperto",
				"valore": v in ["1", "true"]})
	return out

## 29/11: calci delle buche scritti nello script («NOME.Kick angolo, forza[, inclinazione]»): per ogni nome il calcio più
## forte (codice nostro: si legge il testo, come la misura di VPX). Restituisce {nome minuscolo: [angolo, forza, incl.]}
static func calci(testo: String) -> Dictionary:
	var out := {}
	var re_k := RegEx.create_from_string("(?i)\\b(\\w+)\\.kick\\s*\\(?\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)(?:\\s*,\\s*(-?[\\d.]+))?")
	for m in re_k.search_all(testo):
		var n := m.get_string(1).to_lower()
		var forza := float(m.get_string(3))
		if not out.has(n) or forza > float(out[n][1]):
			out[n] = [float(m.get_string(2)), forza, float(m.get_string(4)) if m.get_string(4) != "" else 0.0]
	return out
