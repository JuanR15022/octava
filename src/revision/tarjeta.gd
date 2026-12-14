class_name Tarjeta
extends RefCounted
## La tarjeta de una partida revisada: lo que queda de recuerdo en el album y lo que se exporta como imagen.
## Es solo un diccionario de datos sacados de la partida y del informe del analisis (apertura, precision, el
## momento que mas peso y la "pieza heroe"); como se dibuja lo decide src/ui/tarjeta_vista.gd.

const VALOR: Array[int] = [0, 1, 3, 3, 5, 9, 0]
## Lo que vale, para elegir a la heroe, haber jugado la jugada del mate (en puntos de material).
const PREMIO_MATE: int = 4


## Lo que identifica a una partida en el album: las mismas jugadas el mismo dia son la misma tarjeta.
static func id_de(partida: Partida) -> String:
	var texto: String = "%s|%s|%s|%s|%s" % [partida.fen_inicial, " ".join(partida.sans), str(partida.etiquetas.get("Date", "")),
		str(partida.etiquetas.get("White", "")), str(partida.etiquetas.get("Black", ""))]
	return texto.md5_text().substr(0, 16)


## "apertura": {"eco", "nombre"} ya con el nombre como se muestra, o {}. "sans": las jugadas como se muestran.
static func crear(partida: Partida, informe: Dictionary, momentos: PackedInt32Array, apertura: Dictionary,
		sans: PackedStringArray) -> Dictionary:
	var precision: PackedFloat64Array = informe.get("precision", PackedFloat64Array([-1.0, -1.0]))
	var tarjeta: Dictionary = {
		"id": id_de(partida),
		"fecha": str(partida.etiquetas.get("Date", "")),
		"blancas": str(partida.etiquetas.get("White", "?")),
		"negras": str(partida.etiquetas.get("Black", "?")),
		"resultado": partida.resultado,
		"fin": int(partida.fin),
		"eco": str(apertura.get("eco", "")),
		"apertura": str(apertura.get("nombre", "")),
		"precision": [float(precision[0]), float(precision[1])],
		"jugadas": (partida.jugadas.size() + 1) / 2,
		"fen": partida.posicion.fen(),
		"ultima": "",
		"momento": {},
		"heroe": heroe(partida, partida.ganador()),
		"cronica": Narrador.cronica(partida, informe, momentos, str(apertura.get("nombre", "")), sans),
	}
	# El tablero de la tarjeta muestra el momento que mas peso; si no hubo ninguno, la posicion final.
	var i: int = Narrador.vuelco(informe, momentos)
	var mostrar: int = i if i >= 0 else partida.jugadas.size() - 1
	var p: Posicion = partida.posicion_inicial()
	if p != null and mostrar >= 0 and mostrar < partida.jugadas.size():
		for n: int in mostrar:
			p.hacer(partida.jugadas[n])
		tarjeta["ultima"] = Notacion.uci(p, partida.jugadas[mostrar])
		p.hacer(partida.jugadas[mostrar])
		tarjeta["fen"] = p.fen()
	if i >= 0 and i < sans.size():
		var dato: Dictionary = (informe["jugadas"] as Array)[i]
		var antes: float = float(dato["ganar_antes"])
		var despues: float = float(dato["ganar_despues"])
		if int(dato.get("color", 0)) == 1:
			antes = 100.0 - antes
			despues = 100.0 - despues
		tarjeta["momento"] = {"indice": i, "numero": Narrador.numero_de(partida, i), "san": sans[i],
			"clase": int(dato.get("clase", Medida.Clase.MEJOR)), "antes": antes, "despues": despues}
	return tarjeta


## La "pieza heroe": la que mas material capturo (y, si la hubo, la que jugo el mate) entre las del color dado;
## con -1 se mira entre las de los dos bandos. {} si ninguna capturo nada ni dio mate.
## Se sigue a cada pieza por el tablero desde su casilla de salida, asi que es un hecho de la partida, no una opinion.
static func heroe(partida: Partida, color: int) -> Dictionary:
	var p: Posicion = partida.posicion_inicial()
	if p == null:
		return {}
	p.ajedrez960 = partida.posicion.ajedrez960
	var quien: Dictionary = {}
	var fichas: Array[Dictionary] = []
	for casilla: int in 64:
		var pieza: int = p.pieza(casilla)
		if pieza != 0:
			quien[casilla] = fichas.size()
			fichas.append({"color": Posicion.color_de(pieza), "tipo": Posicion.tipo_de(pieza),
				"origen": Posicion.nombre_casilla(casilla), "capturado": 0, "mate": false, "coronada": false, "jugadas": 0})
	for j: int in partida.jugadas:
		var desde: int = Posicion.desde_de(j)
		var hacia: int = Posicion.hacia_de(j)
		var marca: int = Posicion.marca_de(j)
		var bando: int = p.turno
		if not quien.has(desde):
			return {}
		var ficha: Dictionary = fichas[int(quien[desde])]
		if Posicion.es_enroque(j):
			# El enroque se guarda como "el rey va a la casilla de su torre": se mueven las dos.
			var destinos: PackedInt32Array = Posicion.destinos_enroque(bando, marca)
			var rey: int = int(quien[desde])
			var torre: int = int(quien.get(hacia, -1))
			quien.erase(desde)
			quien.erase(hacia)
			quien[destinos[0]] = rey
			if torre >= 0:
				quien[destinos[1]] = torre
		else:
			var caida: int = hacia
			if marca == Posicion.AL_PASO:
				caida = hacia - 8 if bando == Posicion.BLANCO else hacia + 8
			if quien.has(caida):
				ficha["capturado"] = int(ficha["capturado"]) + VALOR[int(fichas[int(quien[caida])]["tipo"])]
				quien.erase(caida)
			quien[hacia] = quien[desde]
			quien.erase(desde)
			if Posicion.promocion_de(j) != 0:
				ficha["tipo"] = Posicion.promocion_de(j)
				ficha["coronada"] = true
		ficha["jugadas"] = int(ficha["jugadas"]) + 1
		p.hacer(j)
		if p.en_jaque(p.turno) and p.legales().is_empty():
			ficha["mate"] = true
	var mejor: Dictionary = {}
	var mayor: int = 0
	for ficha: Dictionary in fichas:
		if color >= 0 and int(ficha["color"]) != color:
			continue
		var puntos: int = int(ficha["capturado"]) + (PREMIO_MATE if bool(ficha["mate"]) else 0)
		if puntos > mayor or (puntos == mayor and puntos > 0 and int(ficha["jugadas"]) > int(mejor.get("jugadas", 0))):
			mayor = puntos
			mejor = ficha
	return mejor


## La media jugada que vale la pena ensenar: una brillante, si no una gran jugada, si no el mate, si no el
## momento que mas cambio la partida. -1 si no hay nada que destacar.
static func mejor_momento(partida: Partida, informe: Dictionary, momentos: PackedInt32Array) -> int:
	var jugadas: Array = informe.get("jugadas", [])
	for buscada: int in [Medida.Clase.BRILLANTE, Medida.Clase.GRAN_JUGADA]:
		var elegido: int = -1
		var mayor: float = -1.0
		for i: int in mini(jugadas.size(), partida.jugadas.size()):
			var dato: Dictionary = jugadas[i]
			if int(dato.get("clase", -1)) == buscada and float(dato.get("ganar_despues", 0.0)) > mayor:
				mayor = float(dato.get("ganar_despues", 0.0))
				elegido = i
		if elegido >= 0:
			return elegido
	if partida.fin == Partida.Fin.MATE and not partida.jugadas.is_empty():
		return partida.jugadas.size() - 1
	var i: int = Narrador.vuelco(informe, momentos)
	return i if i < partida.jugadas.size() else -1


## La frase de la pieza heroe, o "" si no hay.
static func texto_heroe(ficha: Dictionary) -> String:
	if ficha.is_empty():
		return ""
	var nombre: String = TranslationServer.translate("TAR_PIEZA_%d_%d" % [int(ficha.get("tipo", 1)), int(ficha.get("color", 0))])
	var capturado: int = int(ficha.get("capturado", 0))
	var puntos: String = TranslationServer.translate("TAR_PUNTO") if capturado == 1 else TranslationServer.translate("TAR_PUNTOS") % capturado
	if bool(ficha.get("mate", false)):
		if capturado > 0:
			return TranslationServer.translate("TAR_HEROE_CAPTURA_Y_MATE") % [nombre, puntos]
		return TranslationServer.translate("TAR_HEROE_MATE") % nombre
	return TranslationServer.translate("TAR_HEROE_CAPTURA") % [nombre, puntos]


## Nombre de archivo para exportar: solo letras, numeros y guiones, para que valga en cualquier disco.
static func nombre_de_archivo(tarjeta: Dictionary) -> String:
	var crudo: String = "octava_%s_%s-%s_%s" % [str(tarjeta.get("fecha", "")), str(tarjeta.get("blancas", "")),
		str(tarjeta.get("negras", "")), str(tarjeta.get("id", "")).substr(0, 6)]
	var limpio: String = ""
	for letra: String in crudo:
		var codigo: int = letra.unicode_at(0)
		var vale: bool = (codigo >= 48 and codigo <= 57) or (codigo >= 65 and codigo <= 90) or (codigo >= 97 and codigo <= 122) \
			or letra == "-" or letra == "_"
		limpio += letra if vale else ("" if letra == "." or letra == "?" else "_")
	while "__" in limpio:
		limpio = limpio.replace("__", "_")
	return limpio.substr(0, 80)
