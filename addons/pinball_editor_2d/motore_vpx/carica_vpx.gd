@tool
## COSTRUISCE IL MOTORE VPX DALLA COTTURA (Pinball Editor 2D 0.36-dev, 28/11/2026, D-031).
## Legge editor2d.json (formato 3: «urti_tutti», «fisica», «tavolo») e crea gli stessi oggetti d'urto che VPX usa in
## gioco, con i loro materiali (elasticità, calo, attrito, dispersione, soglia). Uguale per TUTTI i tavoli: niente
## nomi, niente casi particolari. Codice nostro (legge un formato nostro); il motore è in fisica_vpx.gd.
class_name CaricaVPX

const U = preload("res://addons/pinball_editor_2d/motore_vpx/urti_vpx.gd")

const RUOLI := {"primitiva": U.Tipo.PRIMITIVE, "bersaglio": U.Tipo.HIT_TARGET, "sensore": U.Tipo.TRIGGER,
	"kicker": U.Tipo.KICKER, "spinner": U.Tipo.SPINNER, "cancello": U.Tipo.GATE, "paletta": U.Tipo.FLIPPER,
	"molla": U.Tipo.PLUNGER}

## Restituisce {"fisica": FisicaVPX, "saltati": {tipo: n}, "oggetti": n}
static func da_file(percorso: String, seme := 0) -> Dictionary:
	var js = JSON.parse_string(FileAccess.get_file_as_string(percorso))
	if not js is Dictionary:
		return {"fisica": null, "errore": "editor2d.json non leggibile"}
	return da_info(js, seme)

static func da_info(js: Dictionary, seme := 0) -> Dictionary:
	var f := FisicaVPX.new(seme)
	var fis: Dictionary = js.get("fisica", {})
	f.profilo = U.Profilo.V10_9 if str(fis.get("profilo_fisico", "10.8")) == "10.9" else U.Profilo.V10_8
	var g: Array = fis.get("gravita", [0, 0, -U.GRAVITYCONST])
	f.gravita = Vector3(float(g[0]), float(g[1]), float(g[2]))
	f.difficolta = float(fis.get("difficolta", 0.5))
	f.hard_scatter = deg_to_rad(float(fis.get("dispersione_dura_gradi", 0.0)))
	f.piano_implicito = bool(fis.get("piano_implicito", true))
	# piano di gioco e vetro (PhysicsEngine::AddCabinetBoundingHitShapes)
	var pf: Dictionary = fis.get("piano", {})
	f.piano = U.HitPlane.new(Vector3(0, 0, 1), 0.0)
	f.piano.fisica = f
	f.piano.friction = float(pf.get("attrito", 0.075))
	f.piano.elasticity = float(pf.get("elasticita", 0.25))
	f.piano.elasticity_falloff = float(pf.get("caduta_elasticita", 0.0))
	f.piano.scatter = deg_to_rad(float(pf.get("dispersione_gradi", 0.0)))
	var bordi: Array = (js.get("tavolo", {}) as Dictionary).get("bordi", [0, 0, 952, 2162])
	var L := float(bordi[0])
	var T := float(bordi[1])
	var R := float(bordi[2])
	var B := float(bordi[3])
	var vt: Array = fis.get("vetro", [210.0, 210.0])
	var gtop := float(vt[0])
	var gbot := float(vt[1])
	var gn := Vector3(0, B - T, gbot - gtop).normalized()
	var gN := Vector3(0, gn.z, -gn.y)
	f.vetro = U.HitPlane.new(gN, gN.dot(Vector3(0, T, gtop)))
	f.vetro.fisica = f
	f.vetro.elasticity = 0.2
	var low := minf(gtop, gbot)
	for seg in [[Vector2(R, T), Vector2(R, B), low], [Vector2(L, B), Vector2(L, T), low], [Vector2(R, B), Vector2(L, B), gbot], [Vector2(L, T), Vector2(R, T), gtop]]:
		var ls := U.LineSeg.new(seg[0], seg[1], 0.0, float(seg[2]))
		ls.fe = false
		f.aggiungi(ls)
	# forze dei bumper e delle fionde
	var bumper := {}
	for bb in fis.get("bumper", []):
		bumper[str(bb.get("parte", ""))] = bb
	var fionde := {}
	for fi in fis.get("fionde", []):
		fionde[str(fi.get("parte", ""))] = fi
	var pal := {}
	for pd in fis.get("palette", []):
		pal[str(pd.get("parte", ""))] = pd
	var saltati := {}
	# spinner e cancelletti: proprietà del pezzo (elementi), altezza della superficie dal riquadro dell'urto
	var props := {}
	for e in js.get("elementi", []):
		if str(e.get("tipo", "")) in ["spinner", "cancello", "molla", "kicker"]:
			props[str(e.get("nome", ""))] = e.get("proprieta", {})
	var cancelli := {}
	for e in js.get("elementi", []):
		if str(e.get("tipo", "")) == "bersaglio":
			var bz := BersagliVPX.Bersaglio.new(e.get("proprieta", {}), f)
			if bz.parte == "":
				bz.parte = str(e.get("nome", ""))
			f.bersagli[bz.parte.to_lower()] = bz
	for u in js.get("urti_tutti", []):
		var tu := str(u.get("tipo", ""))
		if tu == "molla" and props.has(str(u.get("parte", ""))):
			var m := PezziVPX.MollaVPX.new(props[u["parte"]], u.get("box", [0, 0, 0, 0, 0, 50]), f)
			m.parte = str(u["parte"])
			m.enabled = bool(u.get("attivo", true))
			m.friction = float(u.get("attrito", 0.3))
			f.aggiungi_mobile(m)
			f.molle.append(m)
			continue
		if (tu == "spinner" or tu == "cancello") and props.has(str(u.get("parte", ""))):
			var bx: Array = u.get("box", [0, 0, 0, 0, 0, 50])
			var pz = PezziVPX.SpinnerVPX.new(props[u["parte"]], float(bx[2]), f) if tu == "spinner" else PezziVPX.CancelloVPX.new(props[u["parte"]], float(bx[2]), f)
			pz.parte = str(u["parte"])
			pz.elasticity = float(u.get("elasticita", 0.3))
			pz.elasticity_falloff = float(u.get("caduta_elasticita", 0.0))
			pz.friction = float(u.get("attrito", 0.3))
			pz.scatter = deg_to_rad(float(u.get("dispersione_gradi", 0.0)))
			if tu == "cancello":
				pz.enabled = pz.collidable and bool(u.get("attivo", true))
				cancelli[pz.parte] = pz
			else:
				pz.enabled = bool(u.get("attivo", true))
			f.aggiungi_mobile(pz)
			(f.cancelli if tu == "cancello" else f.spinner).append(pz)
			continue
		if str(u.get("tipo", "")) == "paletta" and pal.has(str(u.get("parte", ""))):
			var bx: Array = u.get("box", [0, 0, 0, 0, 0, 50])
			var pv := PalettaVPX.new(pal[str(u["parte"])], float(bx[2]), float(bx[5]), f.profilo)
			pv.enabled = bool(u.get("attivo", true))
			f.aggiungi_mobile(pv)
			f.palette.append(pv)
			continue
		var o: U.Urto = null
		if str(u.get("ruolo", "")) == "kicker" and tu == "sensore" and (u.get("p", []) as Array).size() == 3:
			var pk: Array = u["p"]
			var bxk: Array = u.get("box", [0, 0, 0, 0, 0, 0])
			o = BucaVPX.new(Vector2(pk[0], pk[1]), float(pk[2]), float(bxk[2]), float(bxk[5]), props.get(str(u.get("parte", "")), {}))
			f.buche.append(o)
		else:
			o = _crea(u, f, bumper, fionde)
		if o == null:
			var t := str(u.get("tipo", ""))
			saltati[t] = int(saltati.get(t, 0)) + 1
			continue
		o.parte = str(u.get("parte", ""))
		o.enabled = bool(u.get("attivo", true))
		o.elasticity = float(u.get("elasticita", 0.3))
		o.elasticity_falloff = float(u.get("caduta_elasticita", 0.0))
		o.friction = float(u.get("attrito", 0.3))
		o.scatter = deg_to_rad(float(u.get("dispersione_gradi", 0.0)))
		o.threshold = float(u.get("soglia", 0.0))
		o.fe = bool(u.get("eventi", true))   # m_fe (cotture dal 29/11; prima: sempre sì)
		if str(u.get("ruolo", "")) == "bersaglio":
			o.bersaglio = f.bersagli.get(o.parte.to_lower())
		var r := str(u.get("ruolo", ""))
		if RUOLI.has(r) and (o.tipo_obj == U.Tipo.NORMALE or r == "kicker"):
			o.tipo_obj = RUOLI[r]
		if props.has(o.parte) and not o is BucaVPX:
			o.fe = false        # muro del senso unico e staffe: oggetti senza eventi propri (m_fe spento in VPX)
			if o is U.LineSeg and str(u.get("tipo", "")) == "linea":
				o.ball_radius_end_tolerance = f.profilo == U.Profilo.V10_9
		f.aggiungi(o)
	for o in f.urti:
		if cancelli.has(o.parte) and o is U.LineSeg and not o is U.TriggerLineSeg:
			cancelli[o.parte].blockseg = o
	f.prepara()
	return {"fisica": f, "saltati": saltati, "oggetti": f.urti.size()}

static func _v3(a: Array, i: int) -> Vector3:
	return Vector3(float(a[i]), float(a[i + 1]), float(a[i + 2]))

static func _crea(u: Dictionary, f: FisicaVPX, bumper: Dictionary, fionde: Dictionary) -> U.Urto:
	var t := str(u.get("tipo", ""))
	var p = u.get("p", [])
	var box: Array = u.get("box", [0, 0, 0, 0, 0, 0])
	var zl := float(box[2])
	var zh := float(box[5])
	match t:
		"linea":
			return U.LineSeg.new(Vector2(p[0], p[1]), Vector2(p[2], p[3]), zl, zh)
		"fionda":
			var s := U.LineSegSlingshot.new(Vector2(p[0], p[1]), Vector2(p[2], p[3]), zl, zh)
			var d: Dictionary = fionde.get(str(u.get("parte", "")), {})
			s.forza = float(d.get("forza", 0.0))
			s.soglia_fionda = float(d.get("soglia", 0.0))
			return s
		"punto":
			return U.HitLineZ.new(Vector2(p[0], p[1]), zl, zh)
		"punto3d":
			return U.HitPoint.new(Vector3(box[0], box[1], box[2]))
		"filo":
			return U.HitLine3D.new(_v3(p, 0), _v3(p, 3))
		"triangolo":
			var n = u.get("normale")
			var tr := U.HitTriangle.new(_v3(p, 0), _v3(p, 3), _v3(p, 6), f.profilo, _v3(n, 0) if n is Array else null)
			return null if tr.degenere() else tr
		"poligono":
			var pts := PackedVector3Array()
			for q in p:
				pts.append(Vector3(q[0], q[1], q[2]))
			return U.Hit3DPoly.new(pts) if pts.size() >= 3 else null
		"cerchio":
			var nome := str(u.get("parte", ""))
			if bumper.has(nome):
				var b := U.BumperHitCircle.new(Vector2(p[0], p[1]), float(p[2]), zl, zh)
				b.forza = float(bumper[nome].get("forza", 0.0))
				b.soglia = float(bumper[nome].get("soglia", 0.0))
				return b
			return U.HitCircle.new(Vector2(p[0], p[1]), float(p[2]), zl, zh)
		"sensore":
			if not p is Array:
				return null
			if p.size() == 4:
				return U.TriggerLineSeg.new(Vector2(p[0], p[1]), Vector2(p[2], p[3]), zl, zh)
			if p.size() == 3:
				return U.TriggerHitCircle.new(Vector2(p[0], p[1]), float(p[2]), zl, zh)
	return null
