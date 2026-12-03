# SPDX-License-Identifier: GPL-3.0-or-later
## BAKE PACKAGE TEST (0.37-dev, 29/11/2026): versioned package with manifest, integrity check and readable result
## «riuscita / con avvisi / parziale / non riuscita» (addons/pinball_editor_2d/editor/pacchetto_cottura.gd,
## docs/BAKE_PACKAGE_FORMAT.md). Builds a small synthetic bake in user://, never touches real bakes.
## Optional: PACCHETTO_REALE=/path/to/bake also checks a real bake folder (read only).
## Use: godot --headless --path . res://tests/test_pacchetto.tscn
extends Node

const P := preload("res://addons/pinball_editor_2d/editor/pacchetto_cottura.gd")
const DIR := "user://prova_pacchetto"

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _scrivi(nome: String, testo: String) -> void:
	var f := FileAccess.open(DIR.path_join(nome), FileAccess.WRITE)
	f.store_string(testo)
	f.close()


func _png(nome: String, w: int, h: int) -> void:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.4, 0.8))
	img.save_png(DIR.path_join(nome))


func _prepara() -> void:
	var d := DirAccess.open("user://")
	if d.dir_exists("prova_pacchetto"):
		var dd := DirAccess.open(DIR)
		for f in dd.get_files():
			dd.remove(f)
	else:
		d.make_dir("prova_pacchetto")
	var inv := []
	for i in 16:
		inv.append(1.0 if i % 5 == 0 else 0.0)
	_scrivi("play2d.json", JSON.stringify({"formato_versione": 1, "larghezza": 40, "altezza": 80, "inv_vp": inv,
		"pagine_atlante": 2, "parti": [{"nome": "Flipper1", "tipo": "flipper"}]}))
	_scrivi("editor2d.json", JSON.stringify({"urti": [{"tipo": "linea"}], "fisica": {}}))
	# R4: la cottura completa ha anche la misura dei tiri (senza, il pacchetto è «con avvisi»: vedi le prove sotto)
	_scrivi("misura2d.json", JSON.stringify({"tiri": [], "prove": []}))
	_png("fondo.png", 40, 80)
	_png("sopra.png", 40, 80)
	_png("atlas.png", 16, 16)
	_png("atlas_1.png", 16, 16)
	_png("palla.png", 8, 8)


func _ready() -> void:
	var cart := ProjectSettings.globalize_path(DIR)
	_prepara()
	var r := P.verifica(cart)
	_prova("old bake without manifest = «con avvisi» (integrity cannot be checked)", r["esito"] == "con avvisi" and not r["manifesto"], r["testo"])
	var m := P.scrivi_manifesto(cart, {"programma": "test"})
	_prova("manifest written with every file", m["ok"] and int(m["file"]) == 8, str(m))
	r = P.verifica(cart)
	_prova("complete bake with manifest = «riuscita»", r["esito"] == "riuscita" and r["manifesto"], r["testo"])
	# R4 (03/12): la misura dei tiri (misura2d.json) è un dato che si può perdere: se manca, il pacchetto lo DICE
	DirAccess.remove_absolute(cart.path_join("misura2d.json"))
	P.scrivi_manifesto(cart, {"programma": "test"})                 # manifesto rifatto: integrità a posto, manca il dato
	r = P.verifica(cart)
	_prova("bake without the measured physics (misura2d.json) = «con avvisi», message names the file",
		r["esito"] == "con avvisi" and "misura2d.json" in r["testo"], r["testo"])
	_scrivi("misura2d.json", JSON.stringify({"tiri": [], "prove": []}))
	P.scrivi_manifesto(cart, {"programma": "test"})
	r = P.verifica(cart)
	_prova("measure back in the bake = «riuscita» again (only the file matters here: it is read at import)",
		r["esito"] == "riuscita", r["testo"])
	_png("atlas_1.png", 17, 16)
	r = P.verifica(cart)
	_prova("changed atlas page = «parziale» (integrity)", r["esito"] == "parziale" and "atlas_1.png" in r["testo"], r["testo"])
	_prepara()
	DirAccess.remove_absolute(cart.path_join("editor2d.json"))
	r = P.verifica(cart)
	_prova("missing engine physics file (editor2d.json) = «parziale»", r["esito"] == "parziale", r["testo"])
	_prepara()
	DirAccess.remove_absolute(cart.path_join("play2d.json"))
	r = P.verifica(cart)
	_prova("missing play2d.json = «non riuscita»", r["esito"] == "non riuscita", r["testo"])
	_prepara()
	_scrivi("pacchetto.json", JSON.stringify({"schema": P.SCHEMA, "versione_schema": P.VERSIONE_SCHEMA + 1, "file": {}}))
	r = P.verifica(cart)
	_prova("newer schema = «non riuscita» with a clear message", r["esito"] == "non riuscita" and "aggiorna il plugin" in r["testo"], r["testo"])
	_prepara()
	_png("fondo.png", 30, 80)
	r = P.verifica(cart)
	_prova("background of the wrong size = warning", r["esito"] == "con avvisi" and "30x80" in r["testo"], r["testo"])
	r = P.verifica(cart.path_join("non_esiste"))
	_prova("missing folder = «non riuscita»", r["esito"] == "non riuscita", r["testo"])
	var vera := OS.get_environment("PACCHETTO_REALE")
	if vera != "":
		r = P.verifica(vera)
		print(r["testo"])
		_prova("real bake can be imported (not «non riuscita»)", r["esito"] != "non riuscita", r["testo"])
	print("==== PACCHETTO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
