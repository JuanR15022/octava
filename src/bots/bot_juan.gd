class_name BotJuan
extends RefCounted
## "Bot Juan": un rival que juega como el dueno del programa. Sale de sus partidas (las jugadas aqui y los PGN que
## traiga): un libro con SUS aperturas, elegidas con la frecuencia con que el las juega, y un perfil de estilo
## (cuanto captura, cuanto da jaque, que piezas mueve mas, como enroca). Las jugadas las propone una red humana
## (Maia, a su nivel) y el perfil escoge, entre las naturales, la que mas se le parece.
## Honestidad (docs/PLAN.md): con menos de MINIMO_FIABLE partidas es solo "un bot de tu nivel con tus aperturas";
## el peso del estilo crece con cada partida y la pantalla dice cuantas lleva.

const ID: String = "bot_juan"
const MINIMO_FIABLE: int = 30
## Hasta que media jugada se anota el libro de aperturas.
const LIBRO_HASTA: int = 16
## Cuantos archivos de partidas (los mas recientes) entran en el perfil.
const MAXIMO_ARCHIVOS: int = 1500
## Lo habitual en partidas de aficionados (aproximado; sirve solo para comparar: mas o menos que lo normal).
const BASE_CAPTURAS: float = 0.19
const BASE_JAQUES: float = 0.06
const BASE_TIPOS: Array[float] = [0.0, 0.28, 0.15, 0.15, 0.14, 0.14, 0.14]
## Carpeta de las partidas guardadas (la misma de "Mis partidas"). Las pruebas la cambian.
static var carpeta: String = "user://partidas"
static var _perfil: Dictionary = {}
static var _firma: String = "-"


## Los nombres con que el dueno aparece en los PGN: el de las partidas del programa y sus usuarios de otros sitios.
static func nombres_propios() -> PackedStringArray:
	var nombres: PackedStringArray = PackedStringArray()
	for idioma: String in TranslationServer.get_loaded_locales():
		var traduccion: Translation = TranslationServer.get_translation_object(idioma)
		if traduccion != null and not str(traduccion.get_message("JUGADOR")).is_empty():
			nombres.append(str(traduccion.get_message("JUGADOR")).to_lower())
	for usuario: String in str(Ajustes.leer("mis_usuarios")).split(",", false):
		if not usuario.strip_edges().is_empty():
			nombres.append(usuario.strip_edges().to_lower())
	return nombres


## Con que color jugo el dueno esa partida (-1 si no es suya o no se sabe).
static func color_propio(partida: Partida, nombres: PackedStringArray) -> int:
	var blancas: String = str(partida.etiquetas.get("White", "")).to_lower()
	var negras: String = str(partida.etiquetas.get("Black", "")).to_lower()
	var es_blancas: bool = nombres.has(blancas)
	var es_negras: bool = nombres.has(negras)
	if es_blancas == es_negras:
		return -1
	# Partida entre dos personas en el mismo PC: no se sabe quien era quien.
	var otro: String = negras if es_blancas else blancas
	if otro == "jugador 2" or otro == "player 2":
		return -1
	return Posicion.BLANCO if es_blancas else Posicion.NEGRO


## Lo que aporta UNA partida al perfil, contando solo las jugadas de ese color: {"j" jugadas, "c" capturas,
## "q" jaques, "t" cuantas con cada tipo de pieza, "ec"/"el" enroques, "l" pares [lo jugado hasta ahi, su jugada]
## para el libro}. Son numeros y textos: se puede guardar tal cual en un archivo.
static func aporte(partida: Partida, color: int) -> Dictionary:
	var tipos: Array = [0, 0, 0, 0, 0, 0, 0]
	var dato: Dictionary = {"j": 0, "c": 0, "q": 0, "t": tipos, "ec": 0, "el": 0, "l": []}
	var p: Posicion = partida.posicion_inicial()
	if p == null:
		return dato
	var clasica: bool = partida.fen_inicial == Posicion.FEN_INICIAL
	var hechas: PackedStringArray = PackedStringArray()
	for i: int in partida.jugadas.size():
		var j: int = partida.jugadas[i]
		var era_suya: bool = p.turno == color
		var uci: String = Notacion.uci(p, j) if i < LIBRO_HASTA else ""
		if era_suya:
			dato["j"] = int(dato["j"]) + 1
			var tipo: int = Posicion.tipo_de(p.pieza(Posicion.desde_de(j)))
			tipos[tipo] = int(tipos[tipo]) + 1
			if Posicion.es_enroque(j):
				var lado: String = "ec" if (Posicion.hacia_de(j) & 7) > (Posicion.desde_de(j) & 7) else "el"
				dato[lado] = int(dato[lado]) + 1
			elif p.pieza(Posicion.hacia_de(j)) != 0:
				dato["c"] = int(dato["c"]) + 1
			if clasica and i < LIBRO_HASTA:
				(dato["l"] as Array).append([" ".join(hechas), uci])
		p.hacer(j)
		if era_suya and p.en_jaque(p.turno):
			dato["q"] = int(dato["q"]) + 1
		if i < LIBRO_HASTA:
			hechas.append(uci)
	return dato


## El perfil que sale de sumar esos aportes: {"partidas", "jugadas", "libro", "capturas", "jaques", "tipos"
## (7 fracciones), "enroque_corto", "enroque_largo"}.
static func sumar(aportes: Array) -> Dictionary:
	var libro: Dictionary = {}
	var cuenta_tipos: Array[int] = [0, 0, 0, 0, 0, 0, 0]
	var capturas: int = 0
	var jaques: int = 0
	var jugadas: int = 0
	var cortos: int = 0
	var largos: int = 0
	for dato: Variant in aportes:
		var uno: Dictionary = dato
		jugadas += int(uno.get("j", 0))
		capturas += int(uno.get("c", 0))
		jaques += int(uno.get("q", 0))
		cortos += int(uno.get("ec", 0))
		largos += int(uno.get("el", 0))
		var de_tipos: Array = uno.get("t", [])
		for tipo: int in range(1, mini(7, de_tipos.size())):
			cuenta_tipos[tipo] += int(de_tipos[tipo])
		for par: Variant in uno.get("l", []):
			var clave: String = str((par as Array)[0])
			var uci: String = str((par as Array)[1])
			if not libro.has(clave):
				libro[clave] = {}
			(libro[clave] as Dictionary)[uci] = int((libro[clave] as Dictionary).get(uci, 0)) + 1
	var tipos: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for tipo: int in range(1, 7):
		tipos[tipo] = float(cuenta_tipos[tipo]) / float(maxi(1, jugadas))
	var suyas: int = aportes.size()
	return {"partidas": suyas, "jugadas": jugadas, "libro": libro, "capturas": float(capturas) / float(maxi(1, jugadas)),
		"jaques": float(jaques) / float(maxi(1, jugadas)), "tipos": tipos,
		"enroque_corto": float(cortos) / float(maxi(1, suyas)), "enroque_largo": float(largos) / float(maxi(1, suyas))}


## El perfil que sale de esas partidas. Solo cuentan las del dueno y solo SUS jugadas.
static func construir(partidas: Array[Partida], nombres: PackedStringArray) -> Dictionary:
	var aportes: Array = []
	for partida: Partida in partidas:
		var color: int = color_propio(partida, nombres)
		if color >= 0 and partida.jugadas.size() >= 2:
			aportes.append(aporte(partida, color))
	return sumar(aportes)


## Donde se recuerda lo ya leido de cada archivo de la carpeta.
static func ruta_memoria() -> String:
	return carpeta.trim_suffix("/") + "_bot_juan.json"


## El perfil del dueno con lo que hay hoy en su carpeta de partidas. Leer un PGN cuesta, y pueden ser cientos: lo
## que aporta cada archivo se recuerda (ruta_memoria) y solo se leen los nuevos. Si cambian sus nombres de usuario
## se vuelve a leer todo, porque cambia cuales partidas son suyas. Cuentan los MAXIMO_ARCHIVOS mas recientes.
static func perfil() -> Dictionary:
	var archivos: Array[String] = []
	# En un programa recien instalado la carpeta todavia no existe.
	for archivo: String in (DirAccess.get_files_at(carpeta) if DirAccess.dir_exists_absolute(carpeta) else PackedStringArray()):
		if archivo.ends_with(".pgn"):
			archivos.append(archivo)
	archivos.sort()
	if archivos.size() > MAXIMO_ARCHIVOS:
		archivos = archivos.slice(archivos.size() - MAXIMO_ARCHIVOS)
	var nombres: PackedStringArray = nombres_propios()
	var firma: String = "%s|%d|%s|%s" % [carpeta, archivos.size(), "" if archivos.is_empty() else archivos[archivos.size() - 1],
		",".join(nombres)]
	if firma == _firma:
		return _perfil
	var memoria: Dictionary = {}
	var leida: Variant = Guardado.leer_json(ruta_memoria(), null)
	if leida is Dictionary and str((leida as Dictionary).get("nombres", "")) == ",".join(nombres) \
			and (leida as Dictionary).get("archivos", null) is Dictionary:
		memoria = (leida as Dictionary)["archivos"]
	var al_dia: Dictionary = {}
	var aportes: Array = []
	var nuevos: int = 0
	for archivo: String in archivos:
		if not memoria.has(archivo):
			nuevos += 1
			var del_archivo: Array = []
			for partida: Partida in Pgn.importar(FileAccess.get_file_as_string(carpeta.path_join(archivo)))["partidas"]:
				var color: int = color_propio(partida, nombres)
				if color >= 0 and partida.jugadas.size() >= 2:
					del_archivo.append(aporte(partida, color))
			memoria[archivo] = del_archivo
		al_dia[archivo] = memoria[archivo]
		aportes.append_array(memoria[archivo] as Array)
	if nuevos > 0 or al_dia.size() != memoria.size():
		Guardado.escribir_json(ruta_memoria(), {"version": 1, "nombres": ",".join(nombres), "archivos": al_dia})
	_perfil = sumar(aportes)
	_firma = firma
	return _perfil


## De 0 a 1: cuanto se puede confiar en el perfil (1 desde MINIMO_FIABLE partidas).
static func fiabilidad(de_perfil: Dictionary) -> float:
	return clampf(float(int(de_perfil.get("partidas", 0))) / float(MINIMO_FIABLE), 0.0, 1.0)


## La jugada de SU libro para lo que va de partida ("" si el nunca estuvo ahi). Cada una sale con la frecuencia
## con que el la juega.
static func de_libro(de_perfil: Dictionary, ucis: PackedStringArray, azar: RandomNumberGenerator) -> String:
	var opciones: Dictionary = (de_perfil.get("libro", {}) as Dictionary).get(" ".join(ucis), {})
	var total: int = 0
	for uci: Variant in opciones:
		total += int(opciones[uci])
	if total <= 0:
		return ""
	var tiro: int = azar.randi_range(1, total)
	for uci: Variant in opciones:
		tiro -= int(opciones[uci])
		if tiro <= 0:
			return str(uci)
	return ""


## Cuanto le gusta esa jugada a alguien con ese perfil (1 = ni mas ni menos que a cualquiera). Con pocas partidas
## se queda cerca de 1: el estilo pesa segun lo fiable que sea.
static func gusto(p: Posicion, j: int, de_perfil: Dictionary) -> float:
	var peso: float = fiabilidad(de_perfil)
	if peso <= 0.0 or j == Posicion.JUGADA_NULA:
		return 1.0
	var tipos: Array = de_perfil.get("tipos", [])
	var tipo: int = Posicion.tipo_de(p.pieza(Posicion.desde_de(j)))
	var total: float = 1.0
	if tipo > 0 and tipo < tipos.size():
		total *= lerpf(1.0, clampf(float(tipos[tipo]) / BASE_TIPOS[tipo], 0.7, 1.4), peso)
	if not Posicion.es_enroque(j) and p.pieza(Posicion.hacia_de(j)) != 0:
		total *= lerpf(1.0, clampf(float(de_perfil.get("capturas", BASE_CAPTURAS)) / BASE_CAPTURAS, 0.7, 1.4), peso)
	var despues: Posicion = p.copia()
	despues.hacer(j)
	if despues.en_jaque(despues.turno):
		total *= lerpf(1.0, clampf(float(de_perfil.get("jaques", BASE_JAQUES)) / BASE_JAQUES, 0.7, 1.4), peso)
	return total


## La jugada de Bot Juan. "politica": uci -> cuanto la jugaria una persona de su nivel (de Maia, 0 a 1). Solo
## entran las jugadas naturales (las que la red de verdad considera), asi el estilo no lo vuelve mas flojo; entre
## ellas gana la que mas pesa una vez contado su gusto. En la apertura reparte, para no repetir siempre la partida.
static func elegir(politica: Dictionary, preferida: String, p: Posicion, de_perfil: Dictionary, medias_jugadas: int,
		azar: RandomNumberGenerator) -> String:
	if politica.size() < 2:
		return preferida
	var mayor: float = 0.0
	for uci: Variant in politica:
		mayor = maxf(mayor, float(politica[uci]))
	var pesos: Dictionary = {}
	var total: float = 0.0
	var mejor: String = preferida
	var mejor_peso: float = -1.0
	var orden: Array = politica.keys()
	orden.sort()
	for uci: Variant in orden:
		var natural: float = float(politica[uci])
		if natural < maxf(0.08, mayor * 0.4):
			continue
		var j: int = Notacion.de_uci(p, str(uci))
		if j == Posicion.JUGADA_NULA:
			continue
		var peso: float = natural * gusto(p, j, de_perfil)
		pesos[uci] = peso
		total += peso
		if peso > mejor_peso:
			mejor_peso = peso
			mejor = str(uci)
	if medias_jugadas < 10 and total > 0.0:
		var tiro: float = azar.randf() * total
		for uci: Variant in pesos:
			tiro -= float(pesos[uci])
			if tiro <= 0.0:
				return str(uci)
	return mejor


## Su nivel: el del dueno en ese ritmo, o 100 puntos mas si pidio que le exija.
static func elo(ritmo: String, hoy: int) -> int:
	var puntos: int = int(round(float(MiNivel.nivel(MiNivel.ritmo_de(ritmo), hoy)["puntos"])))
	return puntos + (100 if bool(Ajustes.leer("bot_juan_exigente")) else 0)


## Bot Juan como un rival mas (mismo formato que Rivales.LISTA). Sin Maia juega con el "nivel" mas cercano.
static func rival(ritmo: String, hoy: int) -> Dictionary:
	var puntos: int = elo(ritmo, hoy)
	var cercano: Dictionary = Rivales.LISTA[0]
	for otro: Dictionary in Rivales.LISTA:
		if absi(int(otro["elo"]) - puntos) < absi(int(cercano["elo"]) - puntos):
			cercano = otro
	return {"id": ID, "nombre": "Bot Juan", "elo": puntos, "nivel": int(cercano["nivel"]), "maia": puntos,
		"voz": Voces.REEMPLAZO_JUAN, "ritmo": 1.0,
		"piel": "d2a07c", "pelo": "2a2018", "ropa": "c9a24a", "fondo": "2f3b4a", "peinado": 0, "accesorio": 0}


## Lo que el programa sabe de como juega, en renglones para mostrar (hechos contados, nada inventado).
static func rasgos(de_perfil: Dictionary) -> Array[String]:
	var renglones: Array[String] = []
	if int(de_perfil.get("jugadas", 0)) < 20:
		return renglones
	var capturas: float = float(de_perfil["capturas"])
	renglones.append(TranslationServer.translate("BJ_CAPTURAS") % [int(round(capturas * 100.0)),
		TranslationServer.translate(_comparar(capturas, BASE_CAPTURAS))])
	var jaques: float = float(de_perfil["jaques"])
	renglones.append(TranslationServer.translate("BJ_JAQUES") % [int(round(jaques * 100.0)),
		TranslationServer.translate(_comparar(jaques, BASE_JAQUES))])
	renglones.append(TranslationServer.translate("BJ_ENROQUE") % [int(round(float(de_perfil["enroque_corto"]) * 100.0)),
		int(round(float(de_perfil["enroque_largo"]) * 100.0))])
	var primera: String = mas_jugada(de_perfil, PackedStringArray())
	if not primera.is_empty():
		var j: int = Notacion.de_uci(Posicion.inicial(), primera)
		if j != Posicion.JUGADA_NULA:
			renglones.append(TranslationServer.translate("BJ_PRIMERA") % Notacion.san(Posicion.inicial(), j))
	return renglones


static func _comparar(valor: float, base: float) -> String:
	if valor > base * 1.15:
		return "BJ_MAS"
	if valor < base * 0.85:
		return "BJ_MENOS"
	return "BJ_IGUAL"


## La jugada que mas repite en ese punto de su libro ("" si no hay).
static func mas_jugada(de_perfil: Dictionary, ucis: PackedStringArray) -> String:
	var opciones: Dictionary = (de_perfil.get("libro", {}) as Dictionary).get(" ".join(ucis), {})
	var mejor: String = ""
	for uci: Variant in opciones:
		if mejor.is_empty() or int(opciones[uci]) > int(opciones[mejor]):
			mejor = str(uci)
	return mejor
