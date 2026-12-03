# SPDX-License-Identifier: GPL-3.0-or-later
## IMPORTA UNA COPIA DI UN TAVOLO VPX (G6, 03/12/2026): serve alle prove, non all'editor.
## Fa quello che fa l'editor (importazione delle forme, poi della cottura) e salva il tavolo in una cartella di prova,
## così le prove lavorano su una COPIA e il progetto vero non viene toccato. Legge soltanto il pack e la cottura.
## Uso: godot --headless --path . res://tools/importa_copia.tscn -- --pack=DIR --cottura=DIR --out=FILE.tavolo
extends Node

func _ready() -> void:
	var pack := Parametri.arg("pack")
	var cottura := Parametri.arg("cottura")
	var out := Parametri.arg("out")
	if pack == "" or cottura == "" or out == "":
		print("IMPORTA COPIA: servono --pack=DIR --cottura=DIR --out=FILE.tavolo")
		get_tree().quit(2)
		return
	var q := ProgettoEditor.new()
	var t0 := Time.get_ticks_msec()
	var r := q.esegui({"comando": "importa_vpx", "file": pack, "nome": "copia di prova G6"})
	if not bool(r.get("ok", false)):
		print("IMPORTA COPIA: importazione delle forme non riuscita: %s" % r.get("messaggio", ""))
		get_tree().quit(1)
		return
	r = q.esegui({"comando": "importa_cottura", "cartella": cottura})
	print("IMPORTA COPIA: cottura %s — %s" % ["riuscita" if bool(r.get("ok", false)) else "NON riuscita", r.get("messaggio", "")])
	if not FileTavolo.salva(q.desc, out) == OK:
		print("IMPORTA COPIA: non riesco a salvare %s" % out)
		get_tree().quit(1)
		return
	var conta := {}
	# il motore si può forzare nella copia (il tavolo pilota salvato usa «vpx», l'importazione non lo imposta)
	if Parametri.arg("motore") != "":
		q.desc["motore_fisico"] = Parametri.arg("motore")
		FileTavolo.salva(q.desc, out)
	for k in ["muri", "rampe", "porte"]:
		conta[k] = (q.desc.get(k, []) as Array).size()
	print("IMPORTA COPIA: salvato %s in %d ms (muri %d, rampe %d, porte %d)" % [out, Time.get_ticks_msec() - t0,
		int(conta["muri"]), int(conta["rampe"]), int(conta["porte"])])
	get_tree().quit(0)
