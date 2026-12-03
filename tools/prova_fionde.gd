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
	var secondi := float(Parametri.arg("secondi")) if Parametri.arg("secondi") != "" else 90.0
	await get_tree().create_timer(secondi).timeout
	print("FIONDE_RIEPILOGO colpi=%d con_animazione=%d con_luce=%d con_lampo_pezzo=%d" % [colpi, con_anim, con_luce, con_lampo])
	get_tree().quit(0 if colpi > 0 and con_anim == colpi and con_luce == colpi else 1)
