## Collaudo dei MECCANISMI del motore su un tavolo di prova semplice (non legato a nessun tema):
## livelli (piano rialzato), passaggio che risale su un livello, binari concatenati con deviatore, porte mobili,
## spinner, captive ball, bersagli mobili, prigione con palline visibili, sicurezza dei livelli.
## Avvio: godot --headless --fixed-fps 60 --path . res://tests/test_motore.tscn
extends Node

var tavolo: TavoloFisico
var eventi: Array = []
var ok := 0
var falliti: Array[String] = []

const ZONA := [Vector2(50, 50), Vector2(350, 50), Vector2(350, 250), Vector2(50, 250)]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_esegui.call_deferred()

static func descrizione() -> Dictionary:
	var d := {}
	d["nome"] = "prova"
	d["dimensioni"] = Vector2(600, 1000)
	d["campo"] = 590.0
	d["centro_x"] = 300.0
	d["raggio_pallina"] = 13.5
	var z := PackedVector2Array(ZONA)
	z.append(ZONA[0])
	d["muri"] = [
		{"id": "scatola", "punti": PackedVector2Array([Vector2(0, 1060), Vector2(0, 0), Vector2(600, 0), Vector2(600, 1060)]), "tipo": "legno"},
		{"id": "palco", "punti": z, "tipo": "metallo", "livello": 1},
		# canale della captive ball
		{"id": "canale_sx", "punti": PackedVector2Array([Vector2(470, 470), Vector2(470, 300), Vector2(504, 300), Vector2(504, 470)]), "tipo": "metallo"},
	]
	d["livelli"] = {1: {"altezza": 40.0, "zona": PackedVector2Array(ZONA)}}
	d["cancello"] = [Vector2(595, 0), Vector2(595, 1)]
	d["lancio"] = {"pos": Vector2(598, 2000), "corsia_x": 597.0}
	d["palette"] = [{"id": "mini", "perno": Vector2(300, 225), "verso": -1.0, "lunghezza": 45.0, "comando": "paletta_sx", "livello": 1, "spessore": 8.0}]
	d["paletta_angoli"] = Vector2(0.5, -0.5)
	d["fionde"] = []
	d["bumper"] = [{"id": "bumper_palco", "pos": Vector2(200, 130), "raggio": 25.0, "livello": 1}]
	d["bersagli"] = []
	for i in 3:
		d["bersagli"].append({"id": "fila_t%d" % i, "pos": Vector2(150 + 40 * i, 950), "angolo": 0.0, "dim": Vector2(24, 8), "abbattibile": true, "gruppo": "fila_t"})
	d["bersagli_mobili"] = [{"id": "barca", "gruppo": "barca", "da": Vector2(100, 420), "a": Vector2(220, 420), "periodo": 2.0, "dim": Vector2(40, 10), "sparisce": 1.0}]
	d["buche"] = [
		{"id": "vuk", "pos": Vector2(100, 760), "raggio": 15.0, "tipo": "passaggio", "passaggio": "sotto"},
		{"id": "prigione", "pos": Vector2(550, 700), "raggio": 15.0, "tipo": "prigione", "posti": [Vector2(550, 640), Vector2(550, 610)],
			"uscita": Vector2(550, 760), "uscita_dir": Vector2(0, 1), "uscita_vel": 300.0},
	]
	d["passaggi"] = [{"id": "sotto", "percorso": PackedVector2Array([Vector2(100, 760), Vector2(100, 200)]), "vel_interna": 800.0,
		"uscita": Vector2(120, 200), "uscita_dir": Vector2(0, -1), "uscita_vel": 300.0, "variazione": 0.0, "uscita_livello": 1}]
	d["rampe"] = [
		{"id": "r1", "punti": [Vector3(300, 760, 0), Vector3(300, 650, 30), Vector3(300, 560, 50)]},
		{"id": "r2", "punti": [Vector3(300, 560, 50), Vector3(300, 400, 45), Vector3(300, 160, 40)], "livello_fine": 1},
		{"id": "r3", "punti": [Vector3(300, 560, 50), Vector3(380, 640, 25), Vector3(400, 760, 0)]},
	]
	d["deviatori"] = [{"id": "D", "rampa": "r1", "aperto_verso": "r2", "chiuso_verso": "r3"}]
	d["bocca_rampa"] = 30.0
	d["porte"] = [{"id": "porta", "punti": PackedVector2Array([Vector2(150, 560), Vector2(250, 560)])}]
	d["spinner"] = [{"id": "spinner", "pos": Vector2(60, 600), "larghezza": 40.0}]
	d["captive"] = [{"id": "bilancia", "casa": Vector2(487, 440), "fermo": [Vector2(470, 462), Vector2(504, 462)], "bersaglio": Vector2(487, 318), "corsa": 125.0}]
	d["sensori"] = []
	d["cancelli"] = [{"id": "cg", "pos": Vector2(450, 900), "larghezza": 60.0, "angolo": 0.0}]
	return d

func _esegui() -> void:
	await get_tree().process_frame
	tavolo = TavoloFisico.new(descrizione())
	add_child(tavolo)
	tavolo.evento.connect(func(t, id, _p): eventi.append(t + ":" + id))
	await passi(2)
	await _test_livelli()
	await _test_vuk()
	await _test_deviatore()
	await _test_porta()
	await _test_spinner()
	await _test_captive()
	await _test_mobile()
	await _test_prigione()
	await _test_sicurezza_livello()
	await _test_cancello()
	await _test_fila()
	await _test_fisica_tavolo()
	await _test_magnete_attira()
	_test_vpx_buca()
	_test_vpx_bersaglio()
	_test_vpx_mondo()
	_test_vpx_mondo_mobili()
	await _test_calo()          # (chiude il tavolo di prova: resta l'ultima)
	print("\n==== MOTORE: %d OK, %d FALLITI ====" % [ok, falliti.size()])
	for f in falliti:
		print("  FALLITO: ", f)
	get_tree().quit(0 if falliti.is_empty() else 1)

func controlla(cond: bool, nome: String) -> void:
	if cond:
		ok += 1
		print("OK       ", nome)
	else:
		falliti.append(nome)
		print("FALLITO  ", nome)

func passi(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func pulisci() -> void:
	tavolo.togli_tutte()
	eventi.clear()
	await passi(4)

func aspetta(ev: String, max_s: float) -> bool:
	for i in int(max_s * 240.0):
		if eventi.has(ev):
			return true
		await get_tree().physics_frame
	return false

func _pallina(pos: Vector2, vel: Vector2, liv := 0) -> Pallina:
	var b := tavolo.genera_pallina(pos, vel)
	if liv > 0:
		b.imposta_livello(liv, tavolo.quota_livello(liv))
	return b

# ---------------------------------------------------------------- prove
## Calo del rimbalzo sulla gomma (falloff come VPX, 24/11): colpo forte = rimbalzo in proporzione minore;
## metallo invariato. Tavolo a parte con le pareti di tools/misura_rimbalzi.gd.
func _rimbalzo(t: TavoloFisico, punto: Vector2, v: float) -> float:
	t.togli_tutte()
	await passi(3)
	var b := t.genera_pallina(punto - Vector2(120, 0), Vector2(v, 0))
	var arrivo := 0.0
	for i in 240:
		await get_tree().physics_frame
		var vn := b.linear_velocity.x
		arrivo = maxf(arrivo, vn)
		if vn < -1.0 and b.global_position.distance_to(punto) > 30.0:
			return -vn / maxf(arrivo, 1.0)
	return 0.0

func _test_calo() -> void:
	tavolo.togli_tutte()
	tavolo.queue_free()
	await passi(2)
	var m := preload("res://tools/misura_rimbalzi.gd").new()
	var t := TavoloFisico.new(m._desc())
	m.free()
	add_child(t)
	await passi(2)
	var lento := await _rimbalzo(t, Vector2(600, 180), 500.0)
	var forte := await _rimbalzo(t, Vector2(600, 180), 3000.0)
	var met_l := await _rimbalzo(t, Vector2(600, 480), 500.0)
	var met_f := await _rimbalzo(t, Vector2(600, 480), 3000.0)
	controlla(lento > 0.6 and forte > 0.3 and forte < 0.5, "gomma: rimbalzo che cala col colpo (%.2f a 0,5 m/s, %.2f a 3 m/s; VPX 0,70 e 0,42)" % [lento, forte])
	controlla(absf(met_l - met_f) < 0.05, "metallo: rimbalzo uguale a ogni velocità (%.2f / %.2f)" % [met_l, met_f])
	t.queue_free()
	await passi(2)
	# v0.34 (28/11): fionda fatta con un muro PIENO (come le fionde di VPX): il lato «fionda» deve spingere
	var dm: Dictionary = m2_desc()
	var fio := {"id": "fionda_piena", "tipo": "metallo", "pieno": true, "chiuso": true,
		"controllo": PackedVector2Array([Vector2(1000, 300), Vector2(1000, 700), Vector2(1030, 700), Vector2(1030, 300)]),
		"fionda": [true, false, false, false], "forza_fionda": 900.0}
	CurveEditor.rigenera(fio)
	dm["muri"].append(fio)
	var t2 := TavoloFisico.new(dm)
	add_child(t2)
	var ev2: Array = []
	t2.evento.connect(func(ti, id, _p): ev2.append(ti + ":" + id))
	await passi(2)
	var bf := t2.genera_pallina(Vector2(900, 500), Vector2(300, 0))
	var vmax := 0.0
	for i in 240:
		await get_tree().physics_frame
		if is_instance_valid(bf):
			vmax = maxf(vmax, -bf.linear_velocity.x)
	controlla(ev2.has("fionda:fionda_piena#0") and vmax > 600.0, "fionda su muro pieno: spinge (torna a %.0f mm/s, arrivata a 300)" % vmax)
	t2.queue_free()

func m2_desc() -> Dictionary:
	var m := preload("res://tools/misura_rimbalzi.gd").new()
	var d: Dictionary = m._desc()
	m.free()
	return d

func _test_fila() -> void:
	await pulisci()
	var regole: RegoleBase = load("res://addons/pinball_editor_2d/tavoli/base/regole_tavolo.gd").new()
	add_child(regole)
	regole.collega(tavolo)
	regole.stato = RegoleBase.GIOCO
	var prima := regole.punti
	for i in 3:
		_pallina(Vector2(150 + 40 * i, 1000), Vector2(0, -700))
		await aspetta("bersaglio:fila_t%d" % i, 1.0)
		await passi(10)
	var giu: bool = tavolo.bersagli_giu["fila_t0"] and tavolo.bersagli_giu["fila_t2"]
	controlla(regole.punti - prima >= 5000, "fila di abbattibili: tutti giù = premio")
	await pulisci()
	await passi(400)
	controlla(giu and not tavolo.bersagli_giu["fila_t0"] and not tavolo.bersagli_giu["fila_t2"], "fila di abbattibili: poi si rialzano")
	regole.queue_free()

func _test_cancello() -> void:
	await pulisci()
	var b := _pallina(Vector2(450, 960), Vector2(0, -900))
	var passata := await aspetta("cancello:cg", 1.0)
	await passi(30)
	controlla(passata and b.global_position.y < 880.0, "cancelletto: la pallina che sale passa (e lo segnala)")
	await pulisci()
	var c := _pallina(Vector2(450, 830), Vector2(0, 1200))
	await passi(40)
	controlla(c.global_position.y < 895.0, "cancelletto: la pallina che scende si ferma (senso unico)")
	await pulisci()
	var veloce := _pallina(Vector2(450, 850), Vector2(0, 3200))
	await passi(20)
	controlla(veloce.global_position.y < 895.0, "cancelletto: tiene anche a 3200 mm/s")

func _test_livelli() -> void:
	await pulisci()
	var b := _pallina(Vector2(200, 230), Vector2(0, -700), 1)
	controlla(await aspetta("bumper:bumper_palco", 1.5), "livelli: pallina sul Palco colpisce il bumper del Palco")
	await passi(240)
	controlla(Geometry2D.is_point_in_polygon(b.global_position, PackedVector2Array(ZONA)), "livelli: pallina sul Palco resta dentro i muri del Palco")
	controlla(b.quota == 40.0 and b.altezza == 40.0, "livelli: altezza grafica della pallina = altezza del Palco")
	await pulisci()
	var c := _pallina(Vector2(200, 330), Vector2(0, -1100), 0)
	await passi(150)
	controlla(not eventi.has("bumper:bumper_palco"), "livelli: pallina del piano principale passa SOTTO il Palco senza toccarlo")
	controlla(c.global_position.y < 200 or c.linear_velocity.y > 0, "livelli: attraversa la zona del Palco")
	controlla(tavolo.palette["mini"].collision_layer == 2, "livelli: la mini paletta sta sul livello del Palco")

func _test_vuk() -> void:
	await pulisci()
	var b := _pallina(Vector2(100, 700), Vector2(0, 300), 0)
	var entrata := await aspetta("passaggio_entrata:vuk", 1.0)
	var uscita := await aspetta("passaggio_uscita:sotto", 2.0)
	controlla(entrata and uscita, "VUK: la pallina entra nella buca e riappare")
	await passi(2)
	controlla(b.livello == 1 and b.collision_mask == 2, "VUK: riappare sul livello del Palco")

func _test_deviatore() -> void:
	await pulisci()
	tavolo.imposta_deviatore("D", false)
	var b := _pallina(Vector2(300, 800), Vector2(0, -1600))
	controlla(await aspetta("rampa:r3", 3.0), "deviatore chiuso: binario r1 prosegue su r3")
	controlla(not eventi.has("rampa:r2"), "deviatore chiuso: non va su r2")
	await passi(30)
	controlla(b.livello == 0, "deviatore chiuso: scende sul piano principale")
	controlla(eventi.has("rampa:r1"), "binari collegati: di solito conta ogni pezzo (r1 e r3)")
	await pulisci()
	tavolo.d["rampe_catena_una"] = true
	_pallina(Vector2(300, 800), Vector2(0, -1600))
	controlla(await aspetta("rampa:r3", 3.0) and not eventi.has("rampa:r1"), "binari collegati (tavolo da VPX): il giro conta una rampa sola")
	tavolo.d.erase("rampe_catena_una")
	await pulisci()
	tavolo.imposta_deviatore("D", true)
	var c := _pallina(Vector2(300, 800), Vector2(0, -1600))
	controlla(await aspetta("rampa:r2", 3.0), "deviatore aperto: binario r1 prosegue su r2")
	await passi(10)
	controlla(c.livello == 1, "deviatore aperto: r2 porta la pallina sul Palco")
	await pulisci()
	tavolo.imposta_deviatore("D", false)
	var e := _pallina(Vector2(300, 800), Vector2(0, -500))
	controlla(await aspetta("rampa_fallita:r1", 3.0), "binario: tiro debole torna indietro")
	await passi(20)
	controlla(e.livello == 0 and not e.sul_binario(), "binario: dopo il tiro debole resta sul piano principale")

func _test_porta() -> void:
	await pulisci()
	var b := _pallina(Vector2(200, 640), Vector2(0, -900))
	var minimo := 9999.0
	for i in 240:
		if is_instance_valid(b):
			minimo = minf(minimo, b.global_position.y)
		await get_tree().physics_frame
	controlla(minimo > 540.0, "porta chiusa: la pallina rimbalza")
	await pulisci()
	tavolo.apri_porta("porta", true)
	await passi(2)
	var c := _pallina(Vector2(200, 640), Vector2(0, -900))
	minimo = 9999.0
	for i in 240:
		if is_instance_valid(c):
			minimo = minf(minimo, c.global_position.y)
		await get_tree().physics_frame
	controlla(minimo < 480.0, "porta aperta: la pallina passa")
	# chiusura con la pallina sulla linea: aspetta che si liberi
	await pulisci()
	var d2 := _pallina(Vector2(200, 560), Vector2.ZERO)
	d2.tieni(Vector2(200, 560))
	tavolo.apri_porta("porta", false)
	await passi(30)
	var ancora_aperta: bool = tavolo._porte["porta"].get_child(0).disabled
	d2.rilascia(Vector2(0, 400))
	await passi(120)
	controlla(ancora_aperta and not tavolo._porte["porta"].get_child(0).disabled, "porta: si chiude solo quando la pallina se n'è andata")

func _test_spinner() -> void:
	await pulisci()
	_pallina(Vector2(60, 700), Vector2(0, -1100))
	controlla(await aspetta("spinner:spinner", 1.0), "spinner: la pallina lo fa girare")
	controlla(tavolo.spinner_giri["spinner"] >= 5, "spinner: tiro veloce = molti giri (%d)" % tavolo.spinner_giri["spinner"])
	controlla(tavolo.spinner_vel["spinner"] > 0.0, "spinner: velocità di rotazione per la grafica")

func _test_captive() -> void:
	await pulisci()
	await passi(240)
	var cb: RigidBody2D = tavolo.captive["bilancia"]
	controlla(cb.global_position.distance_to(Vector2(487, 440)) < 15.0, "captive: a riposo sta a casa, sul fermo")
	_pallina(Vector2(487, 640), Vector2(0, -1500))
	controlla(await aspetta("captive:bilancia", 1.5), "captive: la pallina di gioco la colpisce e lei tocca il bersaglio")
	await passi(720)
	controlla(cb.global_position.distance_to(Vector2(487, 440)) < 15.0, "captive: torna a casa da sola e non esce dal canale")

func _test_mobile() -> void:
	await pulisci()
	var p0: Vector2 = tavolo.mobili["barca"].position
	# (28/11) lo spostamento più grande nel tempo: la barca va avanti e indietro, alla fine può essere tornata al via
	var mossa := 0.0
	for i in 120:
		await get_tree().physics_frame
		mossa = maxf(mossa, tavolo.mobili["barca"].position.distance_to(p0))
	controlla(mossa > 20.0, "bersaglio mobile: si muove")
	# tiro sotto la posizione attuale: lo colpisce
	var colpito := false
	for k in 4:
		await pulisci()
		var x: float = tavolo.mobili["barca"].position.x
		_pallina(Vector2(x, 520), Vector2(0, -1200))
		if await aspetta("bersaglio:barca", 0.4):
			colpito = true
			break
	controlla(colpito, "bersaglio mobile: si colpisce mirando dove si trova")
	# 19/11: colpito sparisce (la pallina ci passa attraverso) e torna dopo "sparisce" secondi
	await passi(2)
	controlla(not tavolo.mobile_visibile("barca") and tavolo.mobili["barca"].collision_layer == 0, "bersaglio mobile: colpito sparisce")
	await pulisci()
	await passi(int(1.3 * 240))
	controlla(tavolo.mobile_visibile("barca") and tavolo.mobili["barca"].collision_layer != 0, "bersaglio mobile: torna dopo qualche secondo")

func _test_prigione() -> void:
	await pulisci()
	var a := _pallina(Vector2(550, 790), Vector2(0, -420))
	controlla(await aspetta("prigione:prigione", 1.0), "prigione: la prima pallina entra")
	await passi(6)
	controlla(a.tenuta and a.global_position.distance_to(Vector2(550, 640)) < 2.0, "prigione: la pallina resta visibile nel primo posto")
	eventi.clear()
	var b := _pallina(Vector2(550, 790), Vector2(0, -420))
	controlla(await aspetta("prigione:prigione", 1.0), "prigione: la seconda pallina entra")
	await passi(6)
	controlla(b.global_position.distance_to(Vector2(550, 610)) < 2.0, "prigione: seconda pallina nel secondo posto")
	tavolo.libera_prigione("prigione", 0.3)
	await passi(360)
	controlla((not is_instance_valid(a) or not a.tenuta) and (not is_instance_valid(b) or not b.tenuta) and tavolo.prigionieri["prigione"].is_empty(), "prigione: libera tutte le palline (multiball)")

func _test_sicurezza_livello() -> void:
	await pulisci()
	var prima := tavolo.incastri
	var b := _pallina(Vector2(200, 275), Vector2.ZERO, 1)
	await passi(10)
	controlla(b.livello == 1 and Geometry2D.is_point_in_polygon(b.global_position, PackedVector2Array(ZONA)) and tavolo.incastri > prima,
		"sicurezza: pallina del Palco uscita dal bordo viene rimessa sul Palco")

## v0.35: fisica propria del tavolo (misurata in VPX): senza «fisica» tutto come prima; la paletta con la curva
## misurata la segue (20 campioni da 1 ms = 20 ms di salita); angoli di VPX convertiti nella nostra rotazione.
func _test_fisica_tavolo() -> void:
	await pulisci()
	controlla(is_equal_approx(tavolo.gravita(), Parametri.f("gravita", 950.0)), "fisica del tavolo: senza valori propri la gravità è quella di sempre")
	controlla(absf(MisuraFisicaVPX.rot_da_vpx(120.0, 1.0) - deg_to_rad(30.0)) < 0.001 and absf(MisuraFisicaVPX.rot_da_vpx(240.0, -1.0) - deg_to_rad(-30.0)) < 0.001,
		"fisica del tavolo: angoli delle palette di VPX nella nostra rotazione (sinistra e destra)")
	var p: Node2D = tavolo.palette["mini"]
	var info: Dictionary = p.get_meta("info")
	var su: Array = []
	for i in 21:
		su.append(i / 20.0)
	info["curva_su"] = su
	info["curva_giu"] = su.duplicate()
	info["curva_giu"].reverse()
	tavolo.palette_forzate["mini"] = true
	await passi(3)
	var f3 := float(p.get_meta("frazione", 0.0))
	await passi(3)
	var f6 := float(p.get_meta("frazione", 0.0))
	controlla(f3 > 0.4 and f3 < 0.8 and f6 >= 0.99, "fisica del tavolo: la paletta segue la curva misurata (%.2f dopo 12 ms, %.2f dopo 25 ms)" % [f3, f6])
	controlla(absf(p.rotation - tavolo.rot_paletta(info, 1.0)) < 0.001, "fisica del tavolo: in cima la paletta è all'angolo alzato")
	tavolo.palette_forzate["mini"] = false
	await passi(6)
	controlla(float(p.get_meta("frazione", 1.0)) <= 0.01, "fisica del tavolo: lasciata torna giù con la curva di ritorno")
	info.erase("curva_su")
	info.erase("curva_giu")
	tavolo.palette_forzate.erase("mini")

## v0.35: magnete «attira» (come i magneti dei tavoli VPX): spento non fa niente, acceso dal sensore tira la pallina verso
## il centro, si spegne da solo dopo «acceso_per».
func _test_magnete_attira() -> void:
	var d := descrizione()
	d["campi"] = [{"id": "mag", "tipo": "attira", "pos": Vector2(450, 700), "raggio": 40.0, "forza_vpx": 5.0, "acceso": false,
		"accendi_con": ["s_mag"], "acceso_per": 0.5}]
	var t := TavoloFisico.new(d)
	add_child(t)
	await passi(2)
	var b0 := t.genera_pallina(Vector2(470, 700), Vector2.ZERO)
	await passi(24)
	var spento := absf(b0.global_position.x - 470.0) < 1.0
	b0.queue_free()
	t.palline.erase(b0)
	t._segnala("sensore", "s_mag", Vector2(450, 700))
	var acceso := bool(t.campi_accesi["mag"])
	var b := t.genera_pallina(Vector2(470, 700), Vector2.ZERO)
	await passi(24)
	var tirata := b.global_position.x < 466.0
	await passi(int(0.5 * Engine.physics_ticks_per_second))
	controlla(spento and acceso and tirata and not bool(t.campi_accesi["mag"]),
		"magnete «attira»: spento fermo, acceso dal sensore tira verso il centro, si spegne da solo (x=%.1f)" % b.global_position.x)
	t.queue_free()
	await passi(2)

## 0.36-dev (29/11): motore VPX, buca e bersaglio che cade, su un tavolo minimo costruito qui (niente tavoli di terzi)
static func _vpx_minimo(urti: Array, elementi: Array) -> FisicaVPX:
	var js := {"fisica": {"gravita": [0.0, 0.3, -1.78]}, "tavolo": {"bordi": [0, 0, 1000, 2000]}, "urti_tutti": urti, "elementi": elementi}
	return CaricaVPX.da_info(js)["fisica"]

## 29/11 (piano «MONDO C++»): lo stesso tavolo minimo nel motore C++ completo (MotoreVPX, classi originali di VPX) e
## nel motore GDScript: la pallina deve fare lo stesso percorso, con gli stessi eventi
static func _tavolo_mondo(con_paletta: bool) -> Dictionary:
	var urti := [
		{"tipo": "linea", "parte": "Muro", "p": [300, 600, 300, 1500], "box": [300, 600, 0, 300, 1500, 50], "elasticita": 0.6},
		{"tipo": "linea", "parte": "Muro", "p": [300, 1500, 300, 600], "box": [300, 600, 0, 300, 1500, 50], "elasticita": 0.6},
		{"tipo": "linea", "parte": "Muro", "p": [700, 1500, 700, 600], "box": [700, 600, 0, 700, 1500, 50], "elasticita": 0.6},
		{"tipo": "linea", "parte": "Muro", "p": [700, 600, 700, 1500], "box": [700, 600, 0, 700, 1500, 50], "elasticita": 0.6},
		{"tipo": "fionda", "parte": "Sling", "p": [420, 1250, 330, 1100], "box": [330, 1100, 0, 420, 1250, 50], "elasticita": 0.5},
		{"tipo": "cerchio", "parte": "B1", "p": [520, 900, 30], "box": [490, 870, 0, 550, 930, 50], "elasticita": 0.4},
		{"tipo": "fionda", "parte": "Sling", "p": [330, 1100, 420, 1250], "box": [330, 1100, 0, 420, 1250, 50], "elasticita": 0.5},
		{"tipo": "sensore", "parte": "S1", "p": [350, 1040, 40], "box": [310, 1000, 0, 390, 1080, 50]},
	]
	var fis := {"gravita": [0.0, 0.3, -1.78], "bumper": [{"parte": "B1", "forza": 8.0, "soglia": 1.0}],
		"fionde": [{"parte": "Sling", "forza": 6.0, "soglia": 2.0}]}
	if con_paletta:
		urti.append({"tipo": "paletta", "parte": "LF", "box": [380, 1350, 0, 560, 1450, 50]})
		fis["palette"] = [{"parte": "LF", "centro": [400, 1400], "raggio_base": 21.5, "raggio_punta": 13.0, "lunghezza": 130.0,
			"angolo_inizio": 121.0, "angolo_fine": 70.0}]
	return {"fisica": fis, "tavolo": {"bordi": [0, 0, 1000, 2000]}, "urti_tutti": urti, "elementi": []}

func _test_vpx_mondo() -> void:
	if not ClassDB.class_exists("MotoreVPX"):
		print("  (motore C++ assente: prova del mondo C++ saltata)")
		return
	for con_paletta in [false, true]:
		var js := _tavolo_mondo(con_paletta)
		var fc: FisicaVPX = CaricaVPX.da_info(js)["fisica"]
		FisicaVPX.solo_gdscript = true
		var fg: FisicaVPX = CaricaVPX.da_info(_tavolo_mondo(con_paletta))["fisica"]
		FisicaVPX.solo_gdscript = false
		controlla(fc.mondo != null and fg.mondo == null, "mondo C++: tavolo minimo tutto in C++ (%s), riserva GDScript a parte" % fc.perche_gdscript)
		var bc := fc.nuova_pallina(Vector3(450, 700, 25), Vector3(1.5, 2.0, 0))
		var bg := fg.nuova_pallina(Vector3(450, 700, 25), Vector3(1.5, 2.0, 0))
		var scarto := 0.0
		for t in 300:
			if t == 150:
				fc.nuova_pallina(Vector3(360, 950, 25), Vector3(-0.5, 4.0, 0))
				fg.nuova_pallina(Vector3(360, 950, 25), Vector3(-0.5, 4.0, 0))
			if t > 150:
				scarto = maxf(scarto, fc.palline[1].pos.distance_to(fg.palline[1].pos))
			if con_paletta and t == 60:
				fc.palette[0].premi(true)
				fg.palette[0].premi(true)
			fc.avanza_ms(10)
			fg.avanza_ms(10)
			scarto = maxf(scarto, bc.pos.distance_to(bg.pos))
		var ev_c := fc.eventi.map(func(e): return e[0] + ":" + e[1])
		var ev_g := fg.eventi.map(func(e): return e[0] + ":" + e[1])
		print("  mondo C++ %s: scarto massimo %.4f VPU in 3 s, fine C++ %s GDScript %s, eventi C++ %s | GDScript %s" % ["con paletta" if con_paletta else "senza paletta", scarto, bc.pos, bg.pos, ev_c, ev_g])
		controlla(scarto < 1.0 and ev_c == ev_g and ev_c.has("entra:S1") and ev_c.has("fionda:Sling"), "mondo C++ (%s): stesso percorso del GDScript (scarto %.3f VPU) e stessi eventi" % ["paletta" if con_paletta else "muri, bumper, fionda, sensore", scarto])
		if con_paletta:
			controlla(absf(fc.palette[0].angle_cur - fg.palette[0].angle_cur) < 0.001, "mondo C++: paletta originale di VPX allo stesso angolo del GDScript")

## 29/11: spinner, cancelletto e molla ORIGINALI di VPX nel motore C++ contro la versione GDScript (lancio con
## Plunger.PullBack / Plunger.Fire, la pallina sale, passa il cancelletto e fa girare lo spinner)
static func _tavolo_mobili() -> Dictionary:
	var urti := [
		{"tipo": "linea", "parte": "Corsia", "p": [820, 1900, 820, 300], "box": [820, 300, 0, 820, 1900, 50]},
		{"tipo": "linea", "parte": "Corsia", "p": [880, 300, 880, 1900], "box": [880, 300, 0, 880, 1900, 50]},
		{"tipo": "molla", "parte": "Molla", "box": [825, 1720, 0, 875, 1820, 50], "attrito": 0.8},
		{"tipo": "cancello", "parte": "Porta", "box": [800, 1180, 0, 900, 1220, 50]},
		{"tipo": "spinner", "parte": "Gira", "box": [810, 780, 0, 890, 820, 60]},
	]
	var el := [
		{"tipo": "molla", "nome": "Molla", "proprieta": {"X": 850.0, "Y": 1800.0, "Width": 25.0, "Stroke": 80.0, "ParkPosition": 0.1667, "FireSpeed": 300.0, "PullSpeed": 0.5}},
		{"tipo": "cancello", "nome": "Porta", "proprieta": {"X": 850.0, "Y": 1200.0, "Length": 60.0, "Height": 50.0, "Rotation": 0.0, "CloseAngle": 0.0, "OpenAngle": 90.0, "TwoWay": true}},
		{"tipo": "spinner", "nome": "Gira", "proprieta": {"X": 850.0, "Y": 800.0, "Length": 60.0, "Height": 60.0, "Rotation": 0.0, "Damping": 0.9879, "Elasticity": 0.3}},
	]
	return {"fisica": {"gravita": [0.0, 0.3, -1.78]}, "tavolo": {"bordi": [0, 0, 1000, 2000]}, "urti_tutti": urti, "elementi": el}

func _test_vpx_mondo_mobili() -> void:
	if not ClassDB.class_exists("MotoreVPX"):
		return
	var fc: FisicaVPX = CaricaVPX.da_info(_tavolo_mobili())["fisica"]
	FisicaVPX.solo_gdscript = true
	var fg: FisicaVPX = CaricaVPX.da_info(_tavolo_mobili())["fisica"]
	FisicaVPX.solo_gdscript = false
	controlla(fc.mondo != null and fc._mobili_mondo.size() == 3, "mondo C++: spinner, cancelletto e molla originali nel motore C++ (%s)" % fc.perche_gdscript)
	var bc := fc.nuova_pallina(Vector3(850, 1707, 25))
	var bg := fg.nuova_pallina(Vector3(850, 1707, 25))
	var y_c := 2000.0
	var y_g := 2000.0
	for t in 300:
		if t == 5:
			fc.molle[0].pull_back()
			fg.molle[0].pull_back()
		if t == 100:
			fc.molle[0].fire_script()
			fg.molle[0].fire_script()
		fc.avanza_ms(4)
		fg.avanza_ms(4)
		y_c = minf(y_c, bc.pos.y)
		y_g = minf(y_g, bg.pos.y)
	var giri_c := fc.eventi.filter(func(e): return e[0] == "giro").size()
	var giri_g := fg.eventi.filter(func(e): return e[0] == "giro").size()
	var porta_c := fc.eventi.any(func(e): return e[1] == "Porta")
	var porta_g := fg.eventi.any(func(e): return e[1] == "Porta")
	print("  mondo C++ mobili: pallina fino a y %.0f (GDScript %.0f), giri spinner %d (%d), cancelletto %s (%s), molla a riposo %.2f (%.2f)" % [y_c, y_g, giri_c, giri_g, porta_c, porta_g, fc.molle[0].pos, fg.molle[0].pos])
	# la pallina appoggiata sulla molla che si tira è un contatto rigido: piccole differenze di arrotondamento crescono,
	# il confronto preciso è sul banco contro VPX (tools/banco_vpx.tscn)
	controlla(y_c < 750.0 and y_g < 750.0 and absf(y_c - y_g) < 80.0 and giri_c > 0 and absf(giri_c - giri_g) <= 1 and porta_c == porta_g and absf(fc.molle[0].pos - fg.molle[0].pos) < 0.5,
		"mondo C++: lancio della molla, cancelletto e spinner originali come il GDScript (in cima a y %.0f / %.0f)" % [y_c, y_g])

func _test_vpx_buca() -> void:
	var f := _vpx_minimo([{"tipo": "sensore", "ruolo": "kicker", "parte": "K", "p": [500, 1000, 15], "box": [485, 985, 0, 515, 1015, 40]}],
		[{"tipo": "kicker", "nome": "K", "proprieta": {"Legacy": true, "FallThrough": false, "HitAccuracy": 0.7}}])
	var k = f.buca("K")
	var b := f.nuova_pallina(Vector3(500, 900, 25), Vector3(0, 3, 0))
	f.avanza_ms(800)
	var presa: bool = k != null and k.palla_presa == b and b.locked_in_kicker and b.pos.distance_to(Vector3(500, 1000, 25)) < 0.5
	controlla(presa and f.eventi.any(func(e): return e[0] == "entra" and e[1] == "K"), "motore VPX: la buca prende la pallina e la tiene al centro (evento entra)")
	k.kick(0.0, 10.0)
	f.avanza_ms(100)
	controlla(not b.locked_in_kicker and b.pos.y < 980.0 and k.palla_presa == null, "motore VPX: il calcio dello script fa uscire la pallina verso l'alto")
	var n = k.crea_pallina(25.0, 1.0)
	controlla(n != null and k.palla_presa == n and n.locked_in_kicker, "motore VPX: pallina nuova creata nella buca, già presa (CreateBall)")
	controlla(k.distruggi_pallina() == 1 and not f.palline.has(n), "motore VPX: DestroyBall toglie la pallina dalla buca")

func _test_vpx_bersaglio() -> void:
	var tri := {"tipo": "triangolo", "ruolo": "bersaglio", "parte": "T", "soglia": 0.0, "eventi": true,
		"p": [450, 800, 0, 550, 800, 0, 500, 800, 60], "normale": [0, 1, 0], "box": [450, 800, 0, 550, 800, 60]}
	var f := _vpx_minimo([tri], [{"tipo": "bersaglio", "nome": "T", "proprieta": {"Name": "T", "DrawStyle": 2, "Visible": true, "DropSpeed": 0.5, "RaiseDelay": 100}}])
	var t = f.bersaglio("T")
	var b := f.nuova_pallina(Vector3(500, 900, 25), Vector3(0, -15, 0))
	f.avanza_ms(60)
	var colpito: bool = f.eventi.any(func(e): return e[0] == "colpito" and e[1] == "T")
	controlla(colpito and b.vel.y > 0.0, "motore VPX: il bersaglio in piedi ferma la pallina e manda «colpito»")
	f.avanza_ms(150)
	controlla(t != null and t.is_dropped and f.eventi.any(func(e): return e[0] == "abbattuto" and e[1] == "T"), "motore VPX: il bersaglio colpito scende (52 unità a DropSpeed) e manda «abbattuto»")
	f.palline.clear()
	var b2 := f.nuova_pallina(Vector3(500, 900, 25), Vector3(0, -15, 0))
	f.avanza_ms(150)
	controlla(b2.pos.y < 760.0, "motore VPX: la pallina passa sopra il bersaglio abbattuto")
	f.palline.clear()          # come in VPX: rialzato subito «in piedi», una pallina lì sopra lo colpirebbe di nuovo
	t.imposta_giu(false)
	f.avanza_ms(300)
	controlla(not t.is_dropped and f.eventi.any(func(e): return e[0] == "rialzato"), "motore VPX: lo script rialza il bersaglio dopo l'attesa (RaiseDelay)")
