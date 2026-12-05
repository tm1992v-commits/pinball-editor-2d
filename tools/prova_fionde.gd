# SPDX-License-Identifier: GPL-3.0-or-later
## Prova delle FIONDE (02/12/2026): partita automatica con grafica; a ogni evento «fionda» del gioco controlla che la grafica reagisca:
## immagini dello script che partono (le «gomme» che scattano), lampo di luce sul punto del colpo e lampo del pezzo.
## Stampa FIONDE_RIEPILOGO: quanti colpi di fionda, quanti con animazione, quanti con la luce. Esce con codice 1 se non ce n'è nessuno.
## Uso: godot --path . res://tools/prova_fionde.tscn -- --tavolo_file=F [--secondi=90]
extends Node

var colpi := 0
var con_anim := 0
var con_luce := 0
var con_lampo := 0

func _ready() -> void:
	# R4: --seme=N rende ripetibile la partita automatica (spinta delle fionde, mano finta). Senza --seme il seme resta
	# quello casuale di ogni avvio, come prima.
	if Parametri.arg("seme") != "":
		seed(int(Parametri.arg("seme")))
	var main = load("res://addons/pinball_editor_2d/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var t: TavoloFisico = main.tavolo
	var v: Vista2D = main.vista
	main.regole.salva_record = false
	t.autoplay = true
	main.regole.nuova_partita()
	t.evento.connect(func(tipo: String, id: String, _pos: Vector2):
		if tipo != "fionda":
			return
		colpi += 1
		if v.giocattoli_in_moto() > 0:
			con_anim += 1
		if not v._lampi.is_empty():
			con_luce += 1
		if v.lampo(id) > 0.0:
			con_lampo += 1
		print("FIONDA colpo %d id=%s animazioni in moto=%d lampi=%d lampo_pezzo=%.2f" % [colpi, id, v.giocattoli_in_moto(), v._lampi.size(), v.lampo(id)]))
	# R10C3 (07/12/2026): LA PARTITA AUTOMATICA A FINESTRA NON È RIPETIBILE. Misurato su /tmp/r10c/ombra.tavolo con
	# lo stesso --seme=21112026: due giri dello STESSO tavolo danno colpi_fionda=10 e 19, e le tracce divergono già a
	# t≈17,0 s (fine della prima pallina). Il seme fissa i numeri casuali, non il tempo dei fotogrammi: il motore VPX
	# avanza a passi da 1 ms accumulando il delta di fotogramma e gli ingressi finti dell'autoplay si campionano a ogni
	# fotogramma, quindi la pallina esce di quei pochi ms e TUTTO il resto della partita cambia. Perciò il numero di
	# colpi di fionda dell'autoplay va da 0 a ~20 senza che niente sia rotto: da solo non può decidere se la prova passa.
	# Oltre all'autoplay (che continua a girare) si spara una pallina DRITTA sul centro di una fionda: quel colpo c'è
	# sempre, e la prova verifica quello che le interessa (immagini che partono, luce e lampo del pezzo sul colpo).
	for k in 3:
		get_tree().create_timer(5.0 + 4.0 * k).timeout.connect(func(): _spara(t))
	var secondi := float(Parametri.arg("secondi")) if Parametri.arg("secondi") != "" else 90.0
	await get_tree().create_timer(secondi).timeout
	print("FIONDE_RIEPILOGO colpi=%d con_animazione=%d con_luce=%d con_lampo_pezzo=%d" % [colpi, con_anim, con_luce, con_lampo])
	get_tree().quit(0 if colpi > 0 and con_anim == colpi and con_luce == colpi else 1)

## R10C3: il centro di una fionda del tavolo (muro con un tratto-fionda: il lato attivo e la sua normale verso il campo).
func _fionda_bersaglio(t: TavoloFisico) -> Dictionary:
	for m in t.d.get("muri", []):
		var tratti: Array = m.get("fionde_tratti", [])
		for tr in tratti:
			if not (tr is Array) or (tr as Array).size() < 2:
				continue
			var a: Vector2 = Vector2(tr[0])
			var b: Vector2 = Vector2(tr[1])
			if a.distance_to(b) < 20.0:
				continue
			var pts: PackedVector2Array = m.get("punti", PackedVector2Array(m.get("controllo", [])))
			if pts.size() < 2:
				continue
			var centro := Vector2.ZERO
			for q in pts:
				centro += q
			centro /= maxf(1.0, float(pts.size()))
			var n := (b - a).orthogonal().normalized()
			if n.dot((a + b) * 0.5 - centro) < 0.0:
				n = -n
			return {"p": (a + b) * 0.5, "n": n, "id": str(m.get("id", ""))}
	return {}

## R10C3: spara una pallina dritta sul centro della fionda (tiro di prova, sempre uguale: parte 55 mm davanti al lato).
func _spara(t: TavoloFisico) -> void:
	var f := _fionda_bersaglio(t)
	if f.is_empty():
		print("TIRO_FIONDA nessuna fionda trovata nel tavolo: la prova resta quella dell'autoplay")
		return
	var p: Vector2 = Vector2(f["p"]) + Vector2(f["n"]) * 55.0
	var v: Vector2 = -Vector2(f["n"]) * 900.0
	var prima := colpi
	t.genera_pallina(p, v)
	print("TIRO_FIONDA verso %s da %s a %.0f mm/s" % [str(f["id"]), str(p.round()), v.length()])
	get_tree().create_timer(2.5).timeout.connect(func():
		print("TIRO_FIONDA esito: colpi dopo il tiro %d (prima %d) → %s" % [colpi, prima, "PRESO" if colpi > prima else "MANCATO"]))
