# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Tabellone semplice e neutro: punti, pallina, record, messaggi, missioni. (La grafica a tema arriva nella Fase 7.)
##
## R12A (09/12/2026): se il tavolo sceglie uno STILE (`desc["tabellone"]["stile"]`, vedi `TabelloneStili`) il tabellone
## si veste con i dati di quello stile (colori, font, posizioni, cornice) e con le modifiche del tavolo sopra lo stile.
## Senza `stile` non cambia NIENTE: resta esattamente il tabellone di sempre. Gli effetti delle cifre (punti, segmenti,
## alone) sono un'immagine preparata solo quando cambia il punteggio: mai disegnata o calcolata a ogni fotogramma.
class_name Hud
extends CanvasLayer

## R12A: cornice dello stile, disegnata una volta sola (quando il controllo entra nell'albero).
class Cornice extends Control:
	var colore := Color.WHITE
	var spessore := 4
	var interno := 0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), colore, false, float(spessore))
		if interno > 0:
			var dentro := Vector2.ONE * float(spessore)
			draw_rect(Rect2(dentro, size - dentro * 2.0), Color(colore.r, colore.g, colore.b, 0.6), false, float(interno))

var regole: RegoleBase
var _punti: Label
var _info: Label
var _titolo: Label
var _sotto: Label
var _missioni: Label
var _obiettivo: Label                 # cosa fare adesso (riga sotto le missioni)
var _msg_fino := 0.0
var _font_titolo: FontFile
var _font_testo: FontFile
var _fps: Label
var _t := 0.0
## v0.21: tabellone regolabile dall'editor (desc["tabellone"]["altezza"], px su 720 di larghezza) e sempre
## CENTRATO sopra il tavolo, anche in una finestra larga del PC. _barra = [nodo, posizione, è_della_barra_alta].
var _barra: Array = []
var _alto := 150.0
var _scritte_in_alto := true
## R12A: stile del tabellone già sommato alle modifiche del tavolo ({} = tabellone di sempre) e i pezzi in più che
## lo stile aggiunge: la riga del record (separata dalla riga della pallina), la cornice e l'immagine delle cifre.
var _stile: Dictionary = {}
var _record: Label = null
var _cornice: Cornice = null
var _punti_img: TextureRect = null
var _effetto_testo := ""
var _effetti_fatti := 0
var _velo: ColorRect = null

## Altezza del tabellone scelta nel tavolo (px, schermo largo 720): 100 piccolo, 150 normale, 190 grande.
static func altezza_di(desc: Dictionary) -> float:
	var tb = desc.get("tabellone", {})
	return clampf(float(tb.get("altezza", 150.0)), 90.0, 220.0) if tb is Dictionary else 150.0

## R8A (03/12): quanto scuro è il velo fra l'immagine di sfondo del tabellone e le scritte (0 = nessun velo,
## 0,9 = quasi nero). Il tavolo può sceglierlo (desc["tabellone"]["velo"]); senza, vale quello di sempre (0,35).
## Serve a garantire la leggibilità di punti e messaggi su una foto di sfondo: le scritte stanno SOPRA il velo.
static func velo_di(desc: Dictionary) -> float:
	var tb = desc.get("tabellone", {})
	return clampf(float(tb.get("velo", 0.35)), 0.0, 0.9) if tb is Dictionary else 0.35

## v0.21: font del menu e del tabellone scelti nell'editor. Valore: "" = predefinito, "sans", "serif",
## oppure il nome di un font importato (desc["font_file"][nome] = file TTF/OTF in base64).
static func font_di(desc: Dictionary, valore: String, predefinito: String) -> Font:
	return TabelloneStili.fonte(desc, valore, predefinito)

func prepara(r: RegoleBase) -> void:
	regole = r
	# R12A: stile del tabellone scelto dal tavolo ({} = tabellone di sempre, nessuna differenza)
	_stile = TabelloneStili.per_tavolo(regole.tavolo.d)
	var dm = regole.tavolo.d.get("menu", {})
	if not dm is Dictionary:
		dm = {}
	_font_titolo = Hud.font_di(regole.tavolo.d, str(dm.get("font_titolo", "")), "serif")
	_font_testo = Hud.font_di(regole.tavolo.d, str(dm.get("font", "")), "sans")
	_alto = Hud.altezza_di(regole.tavolo.d)
	var cc: Dictionary = regole.tavolo.d.get("colori", {})
	var c1: Color = cc.get("primario", Color(0.86, 0.0, 0.1))
	var c2: Color = cc.get("secondario", Color(0.12, 0.6, 0.92))
	# R8A (03/12): scelte del tavolo per il tabellone, lette una volta sola
	var tb0 = regole.tavolo.d.get("tabellone", {})
	if not tb0 is Dictionary:
		tb0 = {}
	var velo_immagine := Hud.velo_di(regole.tavolo.d)
	# tabellone sottile e trasparente: il tavolo resta a tutto schermo
	var fondo := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var gr := Gradient.new()
	# R8A: colore di sfondo del tabellone di un tavolo VPX senza immagine di backdrop ma con un colore suo
	# (color_backdrop): si tinge la stessa sfumatura di sempre, la forma del tabellone non cambia.
	var cs = tb0.get("colore_fondo")
	# R12A: senza colore scelto dal tavolo, un tabellone con stile usa il colore di sfondo del suo stile
	var csf: Color = cs if cs is Color else (_stile["colori"]["fondo"] if not _stile.is_empty() else Color(0, 0, 0))
	gr.set_color(0, Color(csf.r, csf.g, csf.b, 0.78))
	gr.set_color(1, Color(csf.r, csf.g, csf.b, 0.0))
	gt.gradient = gr
	fondo.texture = gt
	fondo.stretch_mode = TextureRect.STRETCH_SCALE
	fondo.position = Vector2(0, 0)
	fondo.size = Vector2(720, 150)
	var pannello := str(regole.tavolo.d.get("cartella_grafica", "res://addons/pinball_editor_2d/grafica/")) + "pannello.png"
	var con_pannello := ResourceLoader.exists(pannello) and not Parametri.senza("grafica")
	if con_pannello:
		fondo.texture = load(pannello)
		fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE      # 1440x300 disegnato a 720x150
		fondo.size = Vector2(720, 150)
	# v0.34 (28/11): immagine propria del tavolo (es. lo schienale .directb2s di VPX): riempie la striscia del tabellone,
	# si vede la fascia scelta («taglio»); un velo scuro tiene leggibili punti e messaggi. Senza: tabellone predefinito.
	var velo: ColorRect = null
	var tex_tb: Texture2D = null
	if str(tb0.get("immagine", "")) != "" and not con_pannello:
		tex_tb = PittorePezzi.texture(regole.tavolo.d, str(tb0["immagine"]))
	if tex_tb:
		var iw := float(tex_tb.get_width())
		var ih := float(tex_tb.get_height())
		var reg := Rect2(0, 0, iw, iw * 150.0 / 720.0)
		if reg.size.y > ih:
			reg.size = Vector2(ih * 720.0 / 150.0, ih)
			reg.position.x = (iw - reg.size.x) * 0.5
		reg.position.y = (ih - reg.size.y) * clampf(float(tb0.get("taglio", 0.5)), 0.0, 1.0)
		var at := AtlasTexture.new()
		at.atlas = tex_tb
		at.region = reg
		fondo.texture = at
		fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fondo.size = Vector2(720, 150)
		# R8A: il velo scuro sta FRA l'immagine e le scritte (che sono aggiunte dopo, quindi sempre sopra) e la sua
		# densità si sceglie per tavolo: con una foto di sfondo serve più velo che con un colore piatto.
		velo = ColorRect.new()
		velo.color = Color(0, 0, 0, velo_immagine)
		velo.size = Vector2(720, 150)
	add_child(fondo)
	_velo = velo
	if velo:
		add_child(velo)
		_barra.append([velo, velo.position, true])
	if con_pannello:
		_punti = _label(Vector2(57, 19), Vector2(606, 46), 40, c2, _font_testo)
		_info = _label(Vector2(57, 62), Vector2(606, 21), 16, Color(0.92, 0.92, 0.95), _font_testo)
		_missioni = _label(Vector2(57, 82), Vector2(606, 20), 13, Color(0.8, 0.85, 0.95), _font_testo)
		_obiettivo = _label(Vector2(57, 101), Vector2(606, 22), 15, c2.lightened(0.25), _font_testo)
	else:
		_punti = _label(Vector2(0, 4), Vector2(720, 62), 54, c2, _font_testo)
		_info = _label(Vector2(0, 62), Vector2(720, 26), 20, Color(0.92, 0.92, 0.95), _font_testo)
		_missioni = _label(Vector2(0, 88), Vector2(720, 24), 16, Color(0.8, 0.85, 0.95), _font_testo)
		_obiettivo = _label(Vector2(0, 110), Vector2(720, 24), 17, c2.lightened(0.25), _font_testo)
	_titolo = _label(Vector2(0, 420), Vector2(720, 80), 56, c1, _font_titolo)
	_sotto = _label(Vector2(0, 500), Vector2(720, 44), 28, c2, _font_testo)
	for l in [_punti, _info, _missioni, _obiettivo]:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 6)
	_punti.add_theme_color_override("font_outline_color", c1.darkened(0.2))
	_punti.add_theme_constant_override("outline_size", 8)
	_punti.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_punti.add_theme_constant_override("shadow_offset_y", 3)
	for l in [_titolo, _sotto]:
		l.add_theme_color_override("font_outline_color", Color(1, 1, 1))
		l.add_theme_constant_override("outline_size", 10)
	_sotto.add_theme_color_override("font_color", c1.lightened(0.3))
	_titolo.add_theme_color_override("font_shadow_color", c2)
	_titolo.add_theme_constant_override("shadow_offset_x", 3)
	_titolo.add_theme_constant_override("shadow_offset_y", 4)
	# il tabellone, al posto delle righe piccole, come le scritte di un flipper vero. «centro» = come prima.
	var tb = regole.tavolo.d.get("tabellone", {})
	_scritte_in_alto = not (tb is Dictionary and str(tb.get("scritte", "alto")) == "centro")
	if _scritte_in_alto:
		_titolo.position = Vector2(0, 60)
		_titolo.size = Vector2(720, 50)
		_sotto.position = Vector2(0, 106)
		_sotto.size = Vector2(720, 30)
		_sotto.add_theme_font_size_override("font_size", 22)
		for l in [_titolo, _sotto]:
			l.add_theme_constant_override("outline_size", 6)
		_titolo.add_theme_constant_override("shadow_offset_x", 2)
		_titolo.add_theme_constant_override("shadow_offset_y", 2)
	# R12A: uno stile scelto dal tavolo veste i pezzi qui sopra (posizioni, colori, font, cornice, effetto delle cifre)
	if not _stile.is_empty():
		_applica_stile()
	var della_barra: Array = [fondo, _punti, _info, _missioni, _obiettivo]
	for n in [_cornice, _punti_img, _record]:
		if n != null:
			della_barra.append(n)
	for n in della_barra:
		_barra.append([n, n.position, true])
	for n in [_titolo, _sotto]:
		_barra.append([n, n.position, _scritte_in_alto])
	get_viewport().size_changed.connect(_sistema)
	_sistema()
	_fps = _label(Vector2(8, 1240), Vector2(200, 30), 20, Color(0.6, 1.0, 0.6), _font_testo)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	regole.messaggio.connect(_messaggio)

## Tabellone centrato sullo schermo e grande quanto scelto nell'editor (la vista lascia lo stesso spazio libero).
func _sistema() -> void:
	var largo := get_viewport().get_visible_rect().size.x
	var k := _alto / 150.0
	for b in _barra:
		var n: Control = b[0]
		if b[2]:
			n.scale = Vector2(k, k)
			n.position = Vector2(b[1]) * k + Vector2((largo - 720.0 * k) * 0.5, 0)
		else:
			n.position = Vector2(b[1]) + Vector2((largo - 720.0) * 0.5, 0)

## R12A: veste il tabellone con lo stile scelto dal tavolo (dati, non codice per stile). Chiamata una volta sola,
## in `prepara`: posizioni, colori, font e cornice si leggono qui, poi cambia solo il testo.
func _applica_stile() -> void:
	var col: Dictionary = _stile["colori"]
	var pz: Dictionary = _stile["pezzi"]
	var fnt: Dictionary = _stile["font"]
	var f_punti := Hud.font_di(regole.tavolo.d, str(fnt.get("punti", "")), "sans")
	var f_testo := Hud.font_di(regole.tavolo.d, str(fnt.get("testo", "")), "sans")
	var f_msg := Hud.font_di(regole.tavolo.d, str(fnt.get("messaggi", "")), "serif")
	if f_testo == null:
		f_testo = Hud.font_di(regole.tavolo.d, "", "sans")
	_font_testo = f_testo
	_font_titolo = f_msg
	_vesti(_punti, pz["punti"], col["punti"], f_punti if f_punti != null else f_testo, col["fondo"])
	_vesti(_info, pz["pallina"], col["testo"], f_testo, col["fondo"])
	_vesti(_missioni, pz["missioni"], col["testo"], f_testo, col["fondo"])
	_vesti(_obiettivo, pz["obiettivo"], col["testo"], f_testo, col["fondo"])
	# il record ha una sua riga (nel tabellone di sempre sta nella stessa riga della pallina)
	_record = _label(Vector2(pz["record"]["pos"]), Vector2(pz["record"]["dim"]), int(pz["record"]["corpo"]),
		col["testo"], f_testo)
	_record.text = ""
	_vesti(_record, pz["record"], col["testo"], f_testo, col["fondo"])
	if _scritte_in_alto:
		_vesti(_titolo, pz["messaggi"], col["messaggi"], f_msg, col["fondo"])
		_vesti(_sotto, pz["sotto"], col["messaggi"].lightened(0.2), f_testo, col["fondo"])
	else:
		# scritte in mezzo al tavolo (come prima): posizione di sempre, colori e font dello stile
		_titolo.add_theme_font_override("font", f_msg)
		_titolo.add_theme_color_override("font_color", col["messaggi"])
		_sotto.add_theme_font_override("font", f_testo)
		_sotto.add_theme_color_override("font_color", col["messaggi"].lightened(0.2))
		_sotto.add_theme_font_size_override("font_size", maxi(6, int(pz["sotto"]["corpo"])))
	var sp := int(_stile["cornice"].get("spessore", 0))
	if sp > 0:
		_cornice = Cornice.new()
		_cornice.colore = col["cornice"]
		_cornice.spessore = sp
		_cornice.interno = int(_stile["cornice"].get("interno", 0))
		_cornice.position = Vector2.ZERO
		_cornice.size = Vector2(720, 150)
		_cornice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_cornice)
		move_child(_cornice, 2 if _velo != null else 1)        # sopra lo sfondo e il velo, sotto le scritte
	if str(_stile["effetto"]) != "nessuno":
		_punti_img = TextureRect.new()
		_punti_img.position = Vector2(pz["punti"]["pos"])
		_punti_img.size = Vector2(pz["punti"]["dim"])
		_punti_img.stretch_mode = TextureRect.STRETCH_SCALE
		_punti_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_punti_img)
		_punti.visible = false
		_aggiorna_effetto(RegoleBase.formatta(regole.punti))

## Posizione, misura, colore, font e contorno di un pezzo del tabellone: tutto dai dati dello stile.
func _vesti(l: Label, p: Dictionary, col: Color, font: Font, fondo: Color) -> void:
	l.position = Vector2(p.get("pos", Vector2.ZERO))
	l.size = Vector2(p.get("dim", Vector2(720, 24)))
	if font != null:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", maxi(6, int(p.get("corpo", 20))))
	l.add_theme_color_override("font_color", col)
	# contorno e ombra del colore opposto al fondo, così le cifre si leggono su un tabellone scuro e su uno chiaro
	var fuori := Color(1, 1, 1, 0.9) if fondo.get_luminance() > 0.5 else Color(0, 0, 0, 0.85)
	l.add_theme_color_override("font_outline_color", fuori)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_shadow_color", Color(fuori.r, fuori.g, fuori.b, 0.35))
	l.add_theme_constant_override("shadow_offset_y", 2)

## R12A: le cifre del punteggio in un'immagine, rifatta SOLO quando il testo cambia (mai a ogni fotogramma).
func _aggiorna_effetto(testo: String) -> void:
	if _punti_img == null or testo == _effetto_testo:
		return
	_effetto_testo = testo
	_punti_img.texture = TabelloneStili.immagine_punti(testo, _stile)
	_effetti_fatti += 1

func _label(pos: Vector2, dim: Vector2, corpo: int, col: Color, font: Font = null) -> Label:
	var l := Label.new()
	if font:
		l.add_theme_font_override("font", font)
	l.position = pos
	l.size = dim
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", corpo)
	l.add_theme_color_override("font_color", col)
	add_child(l)
	return l

## Il titolo si rimpicciolisce se è lungo, così non esce mai dallo schermo.
func _imposta_titolo(testo: String) -> void:
	_titolo.text = testo
	var corpo := 40 if _scritte_in_alto else 56
	var limite := 690.0
	if not _stile.is_empty():
		corpo = maxi(10, int(_stile["pezzi"]["messaggi"]["corpo"]))
		limite = float(Vector2(_stile["pezzi"]["messaggi"]["dim"]).x)
	var f: Font = _font_titolo
	if f == null:
		f = _font_testo
	if f == null:
		f = ThemeDB.fallback_font
	while corpo > 26 and f.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x + 2 * 12 > limite:
		corpo -= 2
	_titolo.add_theme_font_size_override("font_size", corpo)

func _messaggio(titolo: String, sotto: String, durata: float) -> void:
	_imposta_titolo(titolo)
	_sotto.text = sotto
	_msg_fino = _t + durata

func _process(delta: float) -> void:
	_t += delta
	_fps.text = ("FPS %d" % Engine.get_frames_per_second()) if bool(Parametri.valore("sistema", "mostra_fps", false)) else ""
	# R12A: con un effetto, le cifre sono un'immagine rifatta solo quando il punteggio cambia
	if _punti_img == null:
		_punti.text = RegoleBase.formatta(regole.punti)
	else:
		_aggiorna_effetto(RegoleBase.formatta(regole.punti))
	if regole.scrive_iniziali():
		# v0.23: iniziali per la classifica (la lettera scelta è tra parentesi)
		var lt := ""
		for i in 3:
			lt += ("[%s]" % regole.iniziali[i]) if i == regole.iniziali_pos else (" %s " % regole.iniziali[i])
		_imposta_titolo(Testi.t("CLASSIFICA!"))
		_sotto.text = lt
		_info.text = Testi.t("palette = lettera · lancio o START = conferma")
		_msg_fino = _t
	elif regole.stato == RegoleBase.ATTESA or regole.stato == RegoleBase.GAME_OVER:
		var riga_record := Testi.t("RECORD  %s") % RegoleBase.formatta(regole.record)
		if _record != null:
			_record.text = riga_record
			_info.text = ""
		else:
			_info.text = riga_record
		if _t > _msg_fino:
			if _titolo.text != regole.titolo:
				_imposta_titolo(regole.titolo)
			# v0.17: scritta dell'attesa in sala scelta nell'editor, alternata a «premi START»
			var scritta := str(RegiaDati.attesa(regole.tavolo.d).get("scritta", "")) if regole.tavolo != null else ""
			if scritta != "" and fmod(_t, 7.0) >= 3.5:
				_sotto.text = scritta
			else:
				_sotto.text = "premi START (Invio)" if fmod(_t, 1.2) < 0.8 else ""
	else:
		var info := Testi.t("PALLINA %d / %d      BONUS x%d") % [regole.pallina, regole.palline_max, regole.moltiplicatore]
		if regole.extra_palline > 0:
			info += "      EXTRA %d" % regole.extra_palline     # 20/11: palline extra da giocare (TIRA ANCORA)
		if _info.text != info:
			_info.text = info
		if _record != null:
			_record.text = ""
		if _t > _msg_fino:
			_imposta_titolo("")
			_sotto.text = ""
	if regole.has_method("riga_missioni"):
		_missioni.text = regole.riga_missioni()
	elif "missioni_fatte" in regole:
		var r = regole
		var nomi: Array = r.MISSIONI_BREVI if "MISSIONI_BREVI" in r else r.MISSIONI
		var parti := PackedStringArray()
		for i in nomi.size():
			parti.append(("● " if r.missioni_fatte[i] else "○ ") + nomi[i])
		_missioni.text = "   ".join(parti)
	_obiettivo.text = regole.obiettivo() if regole.has_method("obiettivo") else ""
	# mentre c'è una scritta grande, le righe piccole del tabellone lasciano il posto
	var scritta := _scritte_in_alto and (_titolo.text != "" or _sotto.text != "")
	if scritta:
		for l in [_info, _missioni, _obiettivo]:
			l.visible = false
	elif _scritte_in_alto:
		for l in [_info, _missioni, _obiettivo]:
			l.visible = true
	if _record != null:
		_record.visible = _record.text != "" and not scritta
