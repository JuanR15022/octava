class_name Errores
extends RefCounted
## "Tus errores": saca de una partida revisada las jugadas donde se perdio mucho y las deja listas para
## practicar (la posicion, lo que se jugo, lo que era mejor y las lineas del motor, que son los hechos con los
## que despues se explica el porque).

## Perdida minima de probabilidad de ganar (de 0 a 1) para que una jugada cuente como error que vale la pena repasar.
const UMBRAL: float = 0.10


static func _solo_nota(evaluacion: Dictionary, signo: int) -> Dictionary:
	if evaluacion.has("mate"):
		return {"mate": signo * int(evaluacion["mate"])}
	if evaluacion.has("cp"):
		return {"cp": signo * int(evaluacion["cp"])}
	return {}


## Los datos de la media jugada i de un informe, con "p" en la posicion ANTERIOR a esa jugada.
static func dato(p: Posicion, jugadas: Array, i: int) -> Dictionary:
	var d: Dictionary = jugadas[i]
	var linea: PackedStringArray = d.get("linea", PackedStringArray())
	var despues: Dictionary = d.get("evaluacion", {})
	var refutacion: PackedStringArray = despues.get("pv", PackedStringArray())
	var antes: Dictionary = (jugadas[i - 1] as Dictionary).get("evaluacion", {}) if i > 0 else {}
	return {
		"fen": p.fen(), "mejor": str(d.get("mejor_uci", "")), "jugada": str(d.get("uci", "")),
		"linea": Array(linea.slice(1)), "refutacion": Array(refutacion),
		# La nota tras la jugada la da el motor desde el rival: se le cambia el signo para verla desde quien jugo.
		"eval_mala": _nota_jugada_hecha(despues), "eval_buena": _solo_nota(antes, 1),
	}


static func _nota_jugada_hecha(despues: Dictionary) -> Dictionary:
	var nota: Dictionary = _solo_nota(despues, -1)
	# Para un mate a favor, la distancia desde antes incluye también la jugada propia que se está explicando.
	if int(nota.get("mate", 0)) > 0:
		nota["mate"] = int(nota["mate"]) + 1
	return nota


## Los errores de ese color en una partida ya analizada (informe de Analizador).
static func de_informe(partida: Partida, informe: Dictionary, color: int) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	var p: Posicion = partida.posicion_inicial()
	var jugadas: Array = informe.get("jugadas", [])
	if p == null:
		return lista
	for i: int in mini(jugadas.size(), partida.jugadas.size()):
		var d: Dictionary = jugadas[i]
		var mejor: String = str(d.get("mejor_uci", ""))
		if int(d.get("color", -1)) == color and float(d.get("perdida", 0.0)) >= UMBRAL and not mejor.is_empty() \
				and mejor != str(d.get("uci", "")) and Notacion.de_uci(p, mejor) != Posicion.JUGADA_NULA:
			lista.append(dato(p, jugadas, i))
		p.hacer(partida.jugadas[i])
	return lista


## El error como puzzle: empieza ya en la posicion y hay que encontrar la jugada que era mejor.
static func puzzle_de(error: Dictionary) -> Dictionary:
	return {"id": "er:" + str(error.get("fen", "")), "fen": str(error.get("fen", "")),
		"ucis": PackedStringArray([str(error.get("mejor", ""))]), "nivel": 0, "temas": PackedStringArray(), "directo": true}


static func _lista_uci(valor: Variant) -> PackedStringArray:
	var salida: PackedStringArray = PackedStringArray()
	if valor is Array or valor is PackedStringArray:
		for uci: Variant in valor:
			salida.append(str(uci))
	return salida


static func _nota(valor: Variant) -> Dictionary:
	var salida: Dictionary = {}
	if valor is Dictionary:
		for clave: String in ["cp", "mate"]:
			if (valor as Dictionary).has(clave):
				salida[clave] = int((valor as Dictionary)[clave])
	return salida


## Por que la jugada hecha era peor que la recomendada. "" si no hay nada comprobable que decir.
static func explicar(error: Dictionary, letras: String) -> String:
	var p: Posicion = Posicion.desde_fen(str(error.get("fen", "")))
	if p == null:
		return ""
	var mala: Dictionary = PorQue.hechos(p, Notacion.de_uci(p, str(error.get("jugada", ""))),
		_lista_uci(error.get("refutacion", [])), _nota(error.get("eval_mala", {})), letras)
	var buena: Dictionary = PorQue.hechos(p, Notacion.de_uci(p, str(error.get("mejor", ""))),
		_lista_uci(error.get("linea", [])), _nota(error.get("eval_buena", {})), letras)
	var frase: String = ""
	if bool(mala.get("valido", false)):
		frase = PorQue.explicar_mala(mala, buena)
	elif bool(buena.get("valido", false)):
		frase = PorQue.explicar_buena(buena)
	return frase if PorQue.validar_con(frase, [mala, buena]) else ""


## Explicacion de la media jugada i de una partida revisada ("p" es la posicion anterior a ella).
## "floja": si la jugada perdio lo bastante como para llamarla imprecision o peor.
static func explicar_jugada(p: Posicion, jugadas: Array, i: int, floja: bool, letras: String) -> String:
	var d: Dictionary = dato(p, jugadas, i)
	var j: int = Notacion.de_uci(p, str(d["jugada"]))
	if str(d["mejor"]).is_empty() or str(d["mejor"]) == str(d["jugada"]):
		return PorQue.explicar_buena(PorQue.hechos(p, j, _lista_uci(d["refutacion"]), _nota(d["eval_mala"]), letras))
	if floja:
		return explicar(d, letras)
	var propia: Dictionary = PorQue.hechos(p, j, _lista_uci(d["refutacion"]), _nota(d["eval_mala"]), letras)
	if not bool(propia.get("valido", false)):
		return ""
	return PorQue.explicar_buena(propia)


## Los hechos con los que se explica la media jugada i: los de la jugada hecha y, si el motor preferia otra, los de
## esa otra. Son lo unico que el redactor puede nombrar.
static func hechos_de_jugada(p: Posicion, jugadas: Array, i: int, letras: String) -> Array[Dictionary]:
	var varios: Array[Dictionary] = []
	var d: Dictionary = dato(p, jugadas, i)
	var hecha: Dictionary = PorQue.hechos(p, Notacion.de_uci(p, str(d["jugada"])), _lista_uci(d["refutacion"]), _nota(d["eval_mala"]), letras)
	if bool(hecha.get("valido", false)):
		varios.append(hecha)
	if not str(d["mejor"]).is_empty() and str(d["mejor"]) != str(d["jugada"]):
		var mejor: Dictionary = PorQue.hechos(p, Notacion.de_uci(p, str(d["mejor"])), _lista_uci(d["linea"]), _nota(d["eval_buena"]), letras)
		if bool(mejor.get("valido", false)):
			varios.append(mejor)
	return varios


## Se calcula una sola vez: la plantilla y el redactor comparten los hechos de ambas jugadas.
static func guion(p: Posicion, jugadas: Array, i: int, floja: bool, letras: String) -> Dictionary:
	return guion_de_hechos(hechos_de_jugada(p, jugadas, i, letras), floja)


static func guion_de_hechos(hechos: Array[Dictionary], floja: bool) -> Dictionary:
	if hechos.is_empty():
		return {"texto": "", "hechos": hechos}
	var propia: Dictionary = hechos[0]
	var texto: String
	if hechos.size() > 1 and floja:
		texto = PorQue.explicar_mala(propia, hechos[1])
	else:
		texto = PorQue.explicar_buena(propia)
	return {"texto": texto if PorQue.validar_con(texto, hechos) else "", "hechos": hechos}


## Por que es buena la jugada recomendada (para cuando el jugador ya la encontro).
static func explicar_mejor(error: Dictionary, letras: String) -> String:
	var p: Posicion = Posicion.desde_fen(str(error.get("fen", "")))
	if p == null:
		return ""
	var buena: Dictionary = PorQue.hechos(p, Notacion.de_uci(p, str(error.get("mejor", ""))),
		_lista_uci(error.get("linea", [])), _nota(error.get("eval_buena", {})), letras)
	return PorQue.explicar_buena(buena)


## El color con el que jugo la persona, si la partida se jugo aqui contra el bot; -1 si no se sabe.
static func color_del_jugador(partida: Partida) -> int:
	var yo: String = TranslationServer.translate("JUGADOR")
	var blancas: bool = str(partida.etiquetas.get("White", "")) == yo
	var negras: bool = str(partida.etiquetas.get("Black", "")) == yo
	if blancas == negras:
		return -1
	return 0 if blancas else 1
