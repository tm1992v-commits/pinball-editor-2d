@tool
## TAVOLO COL MOTORE VPX (Pinball Editor 2D 0.36-dev, 29/11/2026, D-031): lo stesso gioco di TavoloFisico (regole,
## luci, punteggi, disegno, comandi), ma le palline le muove la fisica di VPX riscritta in GDScript (motore_vpx/),
## costruita dalla cottura del tavolo (editor2d.json). Vale per ogni tavolo importato da una cottura di VPX.
## Come funziona:
## - il tavolo si costruisce come prima (pezzi, disegno, regole); le palline però non urtano i corpi di Godot
##   (collisioni spente, «congelate»): la loro posizione arriva ogni fotogramma dalla pallina VPX corrispondente;
## - palette e molla: i comandi del giocatore premono le palette e tirano la molla VPX; la grafica segue i loro angoli;
## - gli eventi del motore VPX (colpito, entra, fionda, abbattuto…) diventano gli eventi del gioco con il nome del pezzo
##   nell'editor (campo «vpx» dei pezzi importati), così regole, missioni e luci funzionano senza cambiare;
## - buche: «scarico» = pallina persa; le altre tengono la pallina il loro tempo e poi la calciano come lo script di VPX.
## Codice nostro (collega il gioco al motore). Il tavolo si sceglie con desc["motore_fisico"] = "vpx" (pannello del
## tavolo) oppure, per prova, con l'argomento --motore_vpx; senza, si usa il motore di prima (niente cambia).
class_name TavoloVPX
extends TavoloFisico

const MM := 0.53975                  # 1 unità di VPX in mm
const U = preload("res://addons/pinball_editor_2d/motore_vpx/urti_vpx.gd")

var fisica: FisicaVPX = null
var errore := ""
var _vpx_di := {}                    # Pallina -> PallaVPX
var _pallina_di := {}                # PallaVPX -> Pallina
var _acc_ms := 0.0
var _id_di := {}                     # nome VPX (minuscolo) -> [categoria, id nell'editor]
var _palette_vpx := {}               # id paletta dell'editor -> PalettaVPX
var _tenute_vpx := {}                # BucaVPX -> secondi prima del calcio
var _molla = null                    # PezziVPX.MollaVPX della corsia di lancio
var _tirata := false
var _calci := {}                     # buca VPX (minuscolo) -> [angolo, forza, inclinazione] dallo script del tavolo

## Il tavolo può usare il motore VPX? (serve la cottura con le forme d'urto)
static func adatto(desc: Dictionary) -> bool:
	return file_fisica(desc) != ""

static func file_fisica(desc: Dictionary) -> String:
	var arg := str(Parametri.arg("vpx_cottura")) if Parametri.argomenti.has("vpx_cottura") else ""
	for f in [str(desc.get("vpx_fisica", "")), str(desc.get("vpx_cottura", "")).path_join("editor2d.json"), arg.path_join("editor2d.json")]:
		if f != "" and f != "editor2d.json" and FileAccess.file_exists(f):
			return f
	return ""

static func scelto(desc: Dictionary) -> bool:
	return adatto(desc) and (str(desc.get("motore_fisico", "")) == "vpx" or Parametri.argomenti.has("motore_vpx"))

func _ready() -> void:
	super._ready()
	var r := CaricaVPX.da_file(file_fisica(d))
	fisica = r.get("fisica")
	if fisica == null:
		errore = str(r.get("errore", "cottura non leggibile"))
		push_warning("TavoloVPX: " + errore)
		return
	var sv := ScriptVPX.analizza(str(d.get("vpx_pack", "")))
	fisica.limiti_velocita = sv.get("limiti_velocita", [])
	fisica.imposta_regole_pezzi(sv.get("regole_pezzi", []))
	_calci = sv.get("calci", {})
	for k in d:
		if d[k] is Array:
			for e in d[k]:
				if e is Dictionary and str(e.get("vpx", "")) != "" and e.has("id"):
					_id_di[str(e["vpx"]).to_lower()] = [str(k), str(e["id"])]
	for id in palette:
		var info: Dictionary = palette[id].get_meta("info")
		var pv = fisica.paletta(str(info.get("vpx", "")))
		if pv:
			_palette_vpx[id] = pv
	if not fisica.molle.is_empty():
		_molla = fisica.molle[0]

## mm dell'editor <-> unità VPX (vista dall'alto: stessa origine, stessa scala)
static func a_mm(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y) * MM

static func a_vpx(p: Vector2) -> Vector2:
	return p / MM

func _nuova_pallina(pos: Vector2) -> Pallina:
	var b := super._nuova_pallina(pos)
	b.collision_layer = 0
	b.collision_mask = 0
	b.freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
	b.freeze = true
	if fisica:
		var p := a_vpx(pos)
		var z := 25.0
		if _molla and pos == _lancio_pos:
			p = Vector2((_molla.x + _molla.x2) * 0.5, _molla.pos - 25.5)
			z = _molla.bb_min.z + 25.0
		var vb := fisica.nuova_pallina(Vector3(p.x, p.y, z), Vector3.ZERO, r_pallina / MM, 1.0)
		_vpx_di[b] = vb
		_pallina_di[vb] = b
	return b

func genera_pallina(pos: Vector2, vel: Vector2) -> Pallina:
	var b := super.genera_pallina(pos, vel)
	if _vpx_di.has(b):
		_vpx_di[b].vel = Vector3(vel.x, vel.y, 0.0) / MM * 0.01   # mm/s -> VPU per 10 ms
	return b

func lancia(forza: float) -> void:
	if _molla == null:
		super.lancia(forza)
		return
	if pallina_in_corsia == null:
		return
	pallina_in_corsia = null
	caricando = false
	carica = 0.0
	_tirata = false
	_molla.fire_script()
	_segnala("lancio", "lancio", _lancio_pos)

func inizia_carica() -> void:
	super.inizia_carica()
	if caricando and _molla and not _tirata:
		_molla.pull_back()
		_tirata = true

func spingi(direzione: Vector2) -> void:
	if fisica == null:
		super.spingi(direzione)
		return
	for vb in _pallina_di:
		vb.vel += Vector3(direzione.x, direzione.y, 0.0) * Parametri.f("spinta_nudge", 160.0) / MM * 0.01

func togli_tutte() -> void:
	super.togli_tutte()
	if fisica:
		fisica.palline.clear()
	_vpx_di.clear()
	_pallina_di.clear()
	_tenute_vpx.clear()

func _physics_process(delta: float) -> void:
	if fisica == null:
		super._physics_process(delta)
		return
	t_gioco += delta
	# nuove palline e lancio automatico (come TavoloFisico)
	if pallina_in_corsia == null and not _coda.is_empty():
		var auto: bool = _coda.pop_front()
		pallina_in_corsia = _nuova_pallina(_lancio_pos)
		_auto_lancio = 2.0 if (auto or autoplay) else -1.0
	# pallina tornata ferma sulla molla (lancio troppo debole o ricaduta): di nuovo «in corsia», come TavoloFisico
	if pallina_in_corsia == null and _molla:
		for b: Pallina in palline:
			var vb = _vpx_di.get(b)
			if vb and vb.pos.x > _molla.x - 5.0 and vb.pos.x < _molla.x2 + 5.0 and vb.pos.y > _molla.pos - 40.0 \
					and vb.pos.y < _molla.frame_start + 5.0 and vb.vel.length() < 0.5:
				pallina_in_corsia = b
				_tirata = false
				_auto_lancio = 2.0 if autoplay else -1.0
				_segnala("ricaduta", "lancio", b.global_position)
				break
	if pallina_in_corsia != null:
		if autoplay and _auto_lancio < 0.0:
			_auto_lancio = 2.0
		if _auto_lancio > 0.0:
			_auto_lancio -= delta
			# molla VPX: tenuta tirata circa 1,4 s (in VPX ci vuole ~1,2 s per mandare la pallina in cima)
			if _molla and not _tirata and _auto_lancio < 1.4:
				_molla.pull_back()
				_tirata = true
			if _auto_lancio <= 0.0:
				_auto_lancio = -1.0
				lancia(1.0)
		elif caricando:
			carica = minf(1.0, carica + delta / Parametri.f("lancio_tempo_carica", 0.9))
	# palette: comandi del giocatore (o giocatore automatico) → bobina della paletta VPX
	for id in palette:
		var p: AnimatableBody2D = palette[id]
		var info: Dictionary = p.get_meta("info")
		var su := Comandi.premuto(info["comando"])
		if autoplay:
			su = _decidi(id, info, delta)
		if palette_forzate.has(id):
			su = bool(palette_forzate[id])
		if tilt:
			su = false
		p.set_meta("su", su)
		var pv = _palette_vpx.get(id)
		if pv:
			pv.premi(su)
			var corsa: float = pv.angle_end - pv.angle_start
			var f := clampf((pv.angle_cur - pv.angle_start) / corsa, 0.0, 1.0) if absf(corsa) > 1.0e-6 else 0.0
			p.rotation = rot_paletta(info, f)
	# buche che tengono la pallina: calcio dopo il loro tempo
	for k in _tenute_vpx.keys():
		_tenute_vpx[k] -= delta
		if _tenute_vpx[k] <= 0.0:
			_tenute_vpx.erase(k)
			_calcia(k)
	# fisica VPX: passi fissi da 1 ms
	# al massimo 25 ms di fisica per fotogramma (come il tetto di VPX al tempo di fisica per fotogramma): se il
	# calcolo resta indietro il gioco rallenta un attimo invece di accumulare ritardo («effetto valanga»)
	_acc_ms = minf(_acc_ms + delta * 1000.0, 25.0)
	var n := int(_acc_ms)
	_acc_ms -= n
	fisica.eventi.clear()
	var t0 := Time.get_ticks_usec()
	var c0 := fisica.conta_test
	var g0 := fisica.conta_giri
	fisica.avanza_ms(n)
	if OS.has_environment("TAVOLO_VPX_LENTO") and Time.get_ticks_usec() - t0 > 20000:
		for vb in fisica.palline:
			print("LENTO %d ms di fisica in %.1f ms, giri %d, test %d, pallina %s vel %s presa %s" % [n, (Time.get_ticks_usec() - t0) / 1000.0, fisica.conta_giri - g0, fisica.conta_test - c0, vb.pos, vb.vel, vb.locked_in_kicker])
	for e in fisica.eventi:
		_evento_vpx(str(e[0]), str(e[1]), e[2])
	if OS.has_environment("TAVOLO_VPX_TRACCIA") and int(t_gioco * 2.0) != int((t_gioco - delta) * 2.0):
		for vb in fisica.palline:
			print("TVPX t=%.1f pos=%s vel=%s presa=%s palette=%d eventi=%s" % [t_gioco, vb.pos, vb.vel, vb.locked_in_kicker, _palette_vpx.size(), fisica.eventi.slice(0, 3)])
	# palline: posizione dal motore VPX
	var dim: Vector2 = d.get("dimensioni", Vector2(514, 1142))
	for b: Pallina in palline.duplicate():
		var vb = _vpx_di.get(b)
		if vb == null:
			continue
		if not fisica.palline.has(vb) or vb.pos.z < -40.0:
			_perdi(b)
			continue
		var pp := a_mm(vb.pos)
		b.global_position = pp
		b.altezza = maxf(0.0, (vb.pos.z - vb.radius) * MM / 1000.0)
		if pp.y > dim.y + 200.0 or pp.x < -50.0 or pp.x > dim.x + 50.0 or pp.y < -150.0:
			_intervento(b, "FUORI")
			_perdi(b)

func _perdi(b: Pallina) -> void:
	var vb = _vpx_di.get(b)
	if vb:
		fisica.togli_pallina(vb)
		_pallina_di.erase(vb)
	_vpx_di.erase(b)
	_scarica(b)

func _calcia(k) -> void:
	var sc = _calci.get(k.parte.to_lower())
	if sc != null:
		k.kick(float(sc[0]), float(sc[1]), float(sc[2]))   # calcio scritto nello script del tavolo (come in VPX)
		return
	var cat_id: Array = _id_di.get(k.parte.to_lower(), [])
	var info := {}
	for bu in d.get("buche", []):
		if cat_id.size() == 2 and str(bu.get("id", "")) == cat_id[1]:
			info = bu
	var dir: Vector2 = Vector2(info.get("uscita_dir", Vector2(0, -1))).normalized()
	var vel := float(info.get("uscita_vel", 650.0)) / MM * 0.01
	k.kick(rad_to_deg(atan2(dir.x, -dir.y)), vel)

func _evento_vpx(tipo: String, parte: String, vb) -> void:
	var cat_id: Array = _id_di.get(parte.to_lower(), [])
	if cat_id.is_empty():
		# buca che nell'editor non c'è (es. sostituita da una prigione): se la prende, la calcia come lo script
		if tipo == "entra":
			var kk = fisica.buca(parte)
			if kk and kk.palla_presa != null:
				_tenute_vpx[kk] = 1.0
		return
	var cat: String = cat_id[0]
	var id: String = cat_id[1]
	var pos := a_mm(vb.pos) if vb != null else Vector2.ZERO
	match cat:
		"bumper":
			if tipo == "colpito":
				_segnala("bumper", id, pos)
		"fionde":
			if tipo == "fionda" or tipo == "colpito":
				_segnala("fionda", id, pos)
		"bersagli":
			if tipo == "colpito":
				_segnala("bersaglio", id, pos)
			elif tipo == "abbattuto":
				bersagli_giu[id] = true
			elif tipo == "rialzato":
				bersagli_giu[id] = false
		"sensori":
			if tipo == "entra":
				_segnala("sensore", id, pos)
		"spinner":
			if tipo == "colpito":
				_segnala("spinner", id, pos)
		"cancelli":
			if tipo == "colpito":
				_segnala("cancello", id, pos)
		"buche":
			if tipo != "entra":
				return
			_segnala("buca", id, pos)
			var info := {}
			for bu in d.get("buche", []):
				if str(bu.get("id", "")) == id:
					info = bu
			var k = fisica.buca(parte)
			if str(info.get("tipo", "")) == "scarico":
				if k:
					k.distruggi_pallina()
				var b = _pallina_di.get(vb)
				if b:
					_perdi(b)
			elif k:
				_tenute_vpx[k] = float(info.get("tempo", 1.0))

## Rialza i bersagli abbattuti di un gruppo (regole): nel motore VPX come IsDropped = False dello script
func rialza(gruppo: String) -> void:
	super.rialza(gruppo)
	if fisica == null:
		return
	for bz in d.get("bersagli", []):
		if str(bz.get("gruppo", "")) == gruppo:
			var t = fisica.bersaglio(str(bz.get("vpx", "")))
			if t:
				t.imposta_giu(false)
			bersagli_giu[str(bz.get("id", ""))] = false
