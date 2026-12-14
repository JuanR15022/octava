class_name PorQue
extends RefCounted
## El "¿por que?" de una jugada, en palabras. Primero se juntan HECHOS comprobables (que captura, si da jaque o
## mate, que ataca, cuanto material cambia en la linea del motor) y solo despues se elige una frase hecha.
## Regla dura del proyecto: ninguna frase puede nombrar una jugada o casilla que no este en esos hechos; por eso
## toda frase pasa por validar() antes de mostrarse, y si no pasa se cae a la frase generica.

const VALOR: Array[int] = [0, 1, 3, 3, 5, 9, 0]
const MAXIMO_LINEA: int = 7


static func material(p: Posicion, color: int) -> int:
	var total: int = 0
	for casilla: int in 64:
		var pieza: int = p.pieza(casilla)
		if pieza != 0 and Posicion.color_de(pieza) == color:
			total += VALOR[Posicion.tipo_de(pieza)]
	return total


## Los hechos de jugar "j" en "p". "linea": jugadas UCI que el motor espera DESPUES de j (la primera es la
## respuesta del rival). "evaluacion": la del motor tras j, vista por quien juega j ({"cp"} o {"mate"}); puede ir vacia.
static func hechos(p: Posicion, j: int, linea: PackedStringArray, evaluacion: Dictionary, letras: String) -> Dictionary:
	var h: Dictionary = {"valido": false, "sans": PackedStringArray(), "casillas": PackedStringArray()}
	if p == null or not p.es_legal(j):
		return h
	# Lo que una frase puede nombrar. Se arman aparte y se guardan al final (un arreglo empaquetado dentro de un
	# diccionario se copia al leerlo: anadirle ahi no deja nada).
	var sans: PackedStringArray = PackedStringArray()
	var casillas: PackedStringArray = PackedStringArray()
	var color: int = p.turno
	var rival: int = 1 - color
	var desde: int = Posicion.desde_de(j)
	var hacia: int = Posicion.hacia_de(j)
	var marca: int = Posicion.marca_de(j)
	h["valido"] = true
	h["san"] = Notacion.san(p, j, letras)
	h["pieza"] = Posicion.tipo_de(p.pieza(desde))
	h["enroque"] = Posicion.es_enroque(j)
	h["promocion"] = Posicion.promocion_de(j)
	var capturada: int = 0
	if marca == Posicion.AL_PASO:
		capturada = Posicion.PEON
	elif not Posicion.es_enroque(j) and p.pieza(hacia) != 0:
		capturada = Posicion.tipo_de(p.pieza(hacia))
	h["captura"] = capturada
	sans.append(str(h["san"]))
	var q: Posicion = p.copia()
	q.hacer(j)
	h["jaque"] = q.en_jaque(rival)
	h["mate"] = bool(h["jaque"]) and q.legales().is_empty()
	h["ahogado"] = not bool(h["jaque"]) and q.legales().is_empty()
	var destino: int = hacia
	if Posicion.es_enroque(j):
		destino = -1
	h["casilla"] = Posicion.nombre_casilla(hacia) if destino >= 0 else ""
	if destino >= 0:
		casillas.append(str(h["casilla"]))
	# La pieza capturada estaba sin defensa si, ya hecha la captura, el rival no puede retomar en esa casilla.
	h["captura_libre"] = capturada != 0 and destino >= 0 and not q.atacada(destino, rival)
	# La pieza movida queda "colgada": atacada y sin nadie que la defienda.
	h["cuelga"] = destino >= 0 and int(h["pieza"]) != Posicion.REY and q.atacada(destino, rival) \
		and not q.atacada(destino, color)
	h["atacadas"] = _atacadas(q, destino, color) if destino >= 0 else PackedInt32Array()
	# Material a lo largo de la linea del motor: se toma lo peor de las dos ultimas posiciones, para no contar
	# una captura que el rival retoma en la jugada siguiente.
	var antes: int = material(p, color) - material(p, rival)
	var saldos: PackedInt32Array = PackedInt32Array([material(q, color) - material(q, rival) - antes])
	var respuesta: String = ""
	var respuesta_captura: int = 0
	var respuesta_casilla: String = ""
	# Una linea "completa" (la solucion de un puzzle) se sigue entera; la del motor, solo su comienzo.
	var completa: bool = bool(evaluacion.get("completa", false))
	for i: int in (linea.size() if completa else mini(linea.size(), MAXIMO_LINEA)):
		var jl: int = Notacion.de_uci(q, linea[i])
		if jl == Posicion.JUGADA_NULA:
			break
		if i == 0:
			respuesta = Notacion.san(q, jl, letras)
			if not Posicion.es_enroque(jl):
				respuesta_casilla = Posicion.nombre_casilla(Posicion.hacia_de(jl))
				if Posicion.marca_de(jl) == Posicion.AL_PASO:
					respuesta_captura = Posicion.PEON
				elif q.pieza(Posicion.hacia_de(jl)) != 0:
					respuesta_captura = Posicion.tipo_de(q.pieza(Posicion.hacia_de(jl)))
		q.hacer(jl)
		saldos.append(material(q, color) - material(q, rival) - antes)
	h["respuesta"] = respuesta
	h["respuesta_captura"] = respuesta_captura
	if not respuesta.is_empty():
		sans.append(respuesta)
		if not respuesta_casilla.is_empty():
			casillas.append(respuesta_casilla)
	h["sans"] = sans
	h["casillas"] = casillas
	var medias: int = saldos.size() - 1
	var saldo: int = saldos[medias]
	# Si la linea acaba justo en una captura, el otro bando aun podria retomar: se cuenta lo de antes.
	if completa:
		pass
	elif saldo > 0 and medias >= 1 and medias % 2 == 0:
		saldo = mini(saldo, saldos[medias - 1])
	elif saldo < 0 and medias >= 2 and medias % 2 == 1:
		saldo = maxi(saldo, saldos[medias - 1])
	h["saldo"] = saldo
	h["con_linea"] = saldos.size() >= 3
	h["mate_en"] = int(evaluacion["mate"]) if evaluacion.has("mate") else 0
	# Un mate al final de la variante se cuenta en esa línea, sin prometerlo contra otras defensas.
	if not evaluacion.has("mate") and medias >= 2 and medias % 2 == 0 and q.turno == rival and q.en_jaque(rival) \
			and q.legales().is_empty():
		@warning_ignore("integer_division")
		h["mate_en"] = medias / 2 + 1
	h["tiene_cp"] = evaluacion.has("cp")
	h["cp"] = int(evaluacion.get("cp", 0))
	h["mate_calculado"] = evaluacion.has("mate")
	# Las ideas que una persona ve en la jugada (que desarrolla, libera, prepara, amenaza...) y el plan: la jugada
	# propia que sigue en la linea, con sus propias ideas.
	h["ideas"] = Ideas.de_jugada(p, j)
	h["plan"] = ""
	h["plan_ideas"] = {}
	var r: Posicion = p.copia()
	r.hacer(j)
	if linea.size() >= 2 and not bool(h["mate"]):
		var jr: int = Notacion.de_uci(r, linea[0])
		if jr != Posicion.JUGADA_NULA:
			r.hacer(jr)
			var jp: int = Notacion.de_uci(r, linea[1])
			if jp != Posicion.JUGADA_NULA:
				h["plan"] = Notacion.san(r, jp, letras)
				h["plan_ideas"] = Ideas.de_jugada(r, jp)
				var con_plan: PackedStringArray = h["sans"]
				con_plan.append(str(h["plan"]))
				h["sans"] = con_plan
	return h


## Tipos de las piezas rivales que la pieza recien movida ataca y que valen la pena: valen mas que ella o estan
## sin defensa. El rey cuenta si queda en jaque por esa pieza.
static func _atacadas(q: Posicion, casilla: int, color: int) -> PackedInt32Array:
	var tipos: PackedInt32Array = PackedInt32Array()
	var espejo: Posicion = q.copia()
	espejo.turno = color
	espejo.al_paso = -1
	var propia: int = VALOR[Posicion.tipo_de(q.pieza(casilla))]
	var vistas: Dictionary = {}
	for m: int in espejo.generar_pseudo():
		var objetivo_en: int = Posicion.hacia_de(m)
		if Posicion.desde_de(m) != casilla or Posicion.es_enroque(m) or vistas.has(objetivo_en):
			continue
		var objetivo: int = espejo.pieza(objetivo_en)
		if objetivo == 0 or Posicion.color_de(objetivo) == color:
			continue
		vistas[objetivo_en] = true
		var tipo: int = Posicion.tipo_de(objetivo)
		if tipo == Posicion.REY or VALOR[tipo] > propia or not q.atacada(objetivo_en, 1 - color):
			tipos.append(tipo)
	# Con dos piezas de verdad atacadas, los peones sueltos sobran en la frase.
	var sin_peones: PackedInt32Array = PackedInt32Array()
	for tipo: int in tipos:
		if tipo != Posicion.PEON:
			sin_peones.append(tipo)
	return sin_peones if sin_peones.size() >= 2 else tipos


static func _nombre(tipo: int) -> String:
	return TranslationServer.translate("PQ_PIEZA_%d" % tipo)


static func _lista(tipos: PackedInt32Array) -> String:
	var nombres: PackedStringArray = PackedStringArray()
	var orden: Array = Array(tipos)
	orden.sort_custom(func(a: int, b: int) -> bool: return (a == Posicion.REY) or (b != Posicion.REY and VALOR[a] > VALOR[b]))
	for tipo: int in orden:
		nombres.append(TranslationServer.translate("PQ_LA_%d" % tipo))
	if nombres.size() <= 1:
		return "" if nombres.is_empty() else nombres[0]
	var ultimo: String = nombres[nombres.size() - 1]
	nombres.remove_at(nombres.size() - 1)
	return ", ".join(nombres) + TranslationServer.translate("PQ_Y") + ultimo


static func _t(clave: String) -> String:
	return TranslationServer.translate(clave)


## Las ideas de una jugada como predicados en segunda persona ("desarrollas el caballo"), de la mas fuerte a la
## mas suave. Solo ideas que se ven en el tablero (src/aprender/ideas.gd).
static func predicados(ideas: Dictionary) -> PackedStringArray:
	var lista: PackedStringArray = PackedStringArray()
	if ideas.has("amenaza") and bool((ideas["amenaza"] as Dictionary).get("mate", false)):
		lista.append(_t("ID_AMENAZA_MATE"))
	if ideas.has("clava"):
		var clava: Dictionary = ideas["clava"]
		lista.append(_t("ID_CLAVA") % [_t("PQ_LA_%d" % int(clava["clavada"])), _t("PQ_LA_%d" % int(clava["detras"]))])
	if ideas.has("descubre"):
		var descubre: Dictionary = ideas["descubre"]
		lista.append(_t("ID_DESCUBRE") % [_t("PQ_LA_%d" % int(descubre["pieza"])), _t("PQ_LA_%d" % int(descubre["objetivo"]))])
	if ideas.has("amenaza") and (ideas["amenaza"] as Dictionary).has("tipo"):
		lista.append(_t("ID_AMENAZA") % _t("PQ_LA_%d" % int((ideas["amenaza"] as Dictionary)["tipo"])))
	if ideas.has("salva"):
		lista.append(_t("ID_SALVA") % _t("PQ_LA_%d" % int(ideas["salva"])))
	if ideas.has("defiende"):
		lista.append(_t("ID_DEFIENDE") % _t("PQ_LA_%d" % int(ideas["defiende"])))
	if ideas.has("desarrolla"):
		lista.append(_t("ID_DESARROLLA_%d" % int(ideas["desarrolla"])))
	if ideas.has("centro"):
		lista.append(_t("ID_CENTRO"))
	if ideas.has("libera"):
		lista.append(_t("ID_LIBERA_%d" % int(ideas["libera"])))
	if ideas.has("prepara_enroque"):
		lista.append(_t("ID_PREPARA_ENROQUE"))
	if ideas.has("columna"):
		lista.append(_t("ID_COLUMNA"))
	return lista


## Lo que una jugada floja estropea sin perder material: el refugio del rey o el enroque.
static func _debilidades(ideas: Dictionary) -> PackedStringArray:
	var lista: PackedStringArray = PackedStringArray()
	if ideas.has("debilita_rey"):
		lista.append(_t("ID_DEBILITA_REY"))
	if ideas.has("mueve_rey_temprano"):
		lista.append(_t("ID_REY_TEMPRANO"))
	return lista


## Dos predicados unidos con "y" (o uno solo).
static func _unir(lista: PackedStringArray, cuantos: int = 2) -> String:
	var partes: PackedStringArray = lista.slice(0, cuantos)
	if partes.size() <= 1:
		return "" if partes.is_empty() else partes[0]
	var ultimo: String = partes[partes.size() - 1]
	partes.remove_at(partes.size() - 1)
	return ", ".join(partes) + _t("PQ_Y") + ultimo


## La razon principal de una jugada buena, empezando por "Con <sujeto>". "sujeto": la jugada escrita o "ella".
## Sin plan: eso lo pone quien llama.
static func razon(h: Dictionary, sujeto: String, ampliar: bool = true) -> String:
	var atacadas: PackedInt32Array = h["atacadas"]
	var saldo: int = int(h["saldo"])
	var gana: bool = saldo >= 1
	var puntos: String = _t("PQ_PUNTO") if saldo == 1 else _t("PQ_PUNTOS") % saldo
	var ideas: Dictionary = h.get("ideas", {})
	var extra: PackedStringArray = predicados(ideas)
	if bool(h["mate"]):
		return _t("PQ_MATE") % sujeto
	if int(h["mate_en"]) < 0:
		return _t("PQ_E_MATE") % [sujeto, -int(h["mate_en"])]
	if int(h["mate_en"]) > 1:
		return _t("PQ_MATE_EN" if bool(h["mate_calculado"]) else "PQ_MATE_EN_LINEA") % [sujeto, int(h["mate_en"])]
	if atacadas.size() >= 2 and gana and not bool(h["cuelga"]):
		return _t("PQ_HORQUILLA") % [sujeto, _lista(atacadas)]
	if int(h["captura"]) != 0 and bool(h["captura_libre"]) and gana:
		return _t("PQ_COLGADA") % [sujeto, _nombre(int(h["captura"]))]
	if int(h["captura"]) != 0 and gana:
		return _t("PQ_CAPTURA_GANA") % [sujeto, _nombre(int(h["captura"])), puntos]
	if int(h["promocion"]) != 0:
		return _t("PQ_PROMOCION") % sujeto
	if gana and bool(h["con_linea"]):
		var base: String = _t("PQ_MATERIAL") % [sujeto, puntos]
		return base if extra.is_empty() or not ampliar else base + " " + _t("PQ_ADEMAS") % extra[0]
	if bool(h["enroque"]):
		return _t("PQ_ENROQUE") % sujeto
	if bool(h["jaque"]):
		var jaque: String = _t("PQ_JAQUE") % sujeto
		return jaque if extra.is_empty() or not ampliar else jaque + " " + _t("PQ_ADEMAS") % extra[0]
	if not extra.is_empty():
		return _t("PQ_IDEAS") % [sujeto, _unir(extra)]
	if int(h["captura"]) != 0:
		return _t("PQ_CAMBIO") % [sujeto, _nombre(int(h["captura"]))]
	if not atacadas.is_empty():
		return _t("PQ_PRESION") % [sujeto, _nombre(atacadas[0])]
	return _t("PQ_CONCRETA") % [sujeto, _t("PQ_LA_%d" % int(h["pieza"])), str(h["casilla"])]


## El plan en una frase: la jugada propia que sigue en la linea y lo que hace. "" si no hay.
static func plan(h: Dictionary) -> String:
	var siguiente: String = str(h.get("plan", ""))
	var respuesta: String = str(h.get("respuesta", ""))
	if siguiente.is_empty() or respuesta.is_empty():
		return ""
	var ideas: PackedStringArray = predicados(h.get("plan_ideas", {}))
	if ideas.is_empty():
		return _t("PQ_PLAN") % [respuesta, siguiente]
	return _t("PQ_PLAN_IDEA") % [respuesta, siguiente, _unir(ideas, 1)]


## Por que es buena la jugada de esos hechos (la que recomienda el motor): la razon y, si cabe, el plan.
static func explicar_buena(h: Dictionary) -> String:
	if not bool(h.get("valido", false)):
		return ""
	var san: String = h["san"]
	var frase: String = razon(h, san)
	var siguiente: String = plan(h)
	if not siguiente.is_empty() and not bool(h["mate"]) and int(h["mate_en"]) == 0:
		frase += " " + siguiente
	if not validar(frase, h):
		frase = razon(h, san)
	if not validar(frase, h):
		frase = _t("PQ_CONCRETA") % [san, _t("PQ_LA_%d" % int(h["pieza"])), str(h["casilla"])]
	return frase


## Por que es mala la jugada que se hizo. "mala": hechos de la jugada hecha (con la respuesta del motor como
## linea); "buena": hechos de la que el motor preferia (puede ir vacio).
static func explicar_mala(mala: Dictionary, buena: Dictionary) -> String:
	if not bool(mala.get("valido", false)):
		return ""
	var san: String = mala["san"]
	var respuesta: String = mala["respuesta"]
	var frase: String = ""
	var debil: PackedStringArray = _debilidades(mala.get("ideas", {}))
	if bool(mala["ahogado"]):
		frase = _t("PQ_E_AHOGADO") % san
	elif int(mala["mate_en"]) < 0:
		frase = _t("PQ_E_MATE") % [san, -int(mala["mate_en"])]
	elif bool(mala["cuelga"]) and int(mala["respuesta_captura"]) == int(mala["pieza"]) and int(mala["saldo"]) <= -1 \
			and not respuesta.is_empty():
		frase = _t("PQ_E_CUELGA") % [san, _nombre(int(mala["pieza"])), respuesta]
	elif int(mala["saldo"]) <= -1 and not respuesta.is_empty() and bool(mala["con_linea"]):
		frase = _t("PQ_E_MATERIAL") % [san, respuesta, -int(mala["saldo"])]
	elif not debil.is_empty():
		frase = _t("PQ_E_DEBIL") % [san, debil[0]]
	elif bool(buena.get("valido", false)) and (bool(buena["mate"]) or int(buena["mate_en"]) > 0 or int(buena["saldo"]) >= 1):
		frase = _t("PQ_E_PASA") % san
	if frase.is_empty() or not validar(frase, mala):
		frase = razon(mala, san) if respuesta.is_empty() else _t("PQ_E_RESPUESTA") % [san, respuesta]
	if bool(buena.get("valido", false)) and str(buena["san"]) != san:
		frase += " " + _t("PQ_ERA_MEJOR") % [str(buena["san"]), razon(buena, _t("PQ_ELLA"), false)]
	return frase


## La frase para decirla en voz alta: la jugada de la que se habla se nombra como "esta jugada" (la notacion no se
## lee); las demas jugadas las pasa a palabras TextoHablado al decirlas.
static func para_voz(texto: String, hechos: Array) -> String:
	if hechos.is_empty() or texto.is_empty():
		return texto
	var principal: String = str((hechos[0] as Dictionary).get("san", ""))
	if principal.is_empty():
		return texto
	var dicho: String = texto
	for forma: Array in [["Con " + principal, _t("PQ_VOZ_CON")], ["Tras " + principal, _t("PQ_VOZ_TRAS")],
			["With " + principal, _t("PQ_VOZ_CON")], ["After " + principal, _t("PQ_VOZ_TRAS")]]:
		dicho = dicho.replace(str(forma[0]), str(forma[1]))
	if dicho.begins_with(principal + " "):
		dicho = _t("PQ_VOZ_ESTA") + dicho.substr(principal.length())
	return dicho


## Verdadero si la frase solo nombra jugadas y casillas que estan en los hechos.
static func validar(frase: String, h: Dictionary) -> bool:
	var resto: String = frase
	var sans: Array = Array(h.get("sans", PackedStringArray()))
	sans.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for san: String in sans:
		resto = resto.replace(san, " ")
	var casillas: PackedStringArray = h.get("casillas", PackedStringArray())
	var patron: RegEx = RegEx.new()
	patron.compile("[a-h][1-8]|O-O|0-0")
	for hallado: RegExMatch in patron.search_all(resto):
		if not casillas.has(hallado.get_string()):
			return false
	return true


## Lo mismo, pero para una frase armada con varios juegos de hechos (la jugada hecha y la mejor).
static func validar_con(frase: String, varios: Array[Dictionary]) -> bool:
	var sans: PackedStringArray = PackedStringArray()
	var casillas: PackedStringArray = PackedStringArray()
	for h: Dictionary in varios:
		sans.append_array(h.get("sans", PackedStringArray()))
		casillas.append_array(h.get("casillas", PackedStringArray()))
	return validar(frase, {"sans": sans, "casillas": casillas})
