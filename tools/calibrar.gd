extends SceneTree
## Torneo de calibracion: mide la fuerza real de los 12 rivales y de los niveles 1 a 9 del bot, jugando como
## juegan en el programa (mismo libro, mismo motor, mismos limites), contra "anclas" (Stockfish con UCI_Elo fijo)
## y entre vecinos de la escalera. De los resultados sale el nivel de cada uno en la escala de las anclas, con
## su margen de error (maxima verosimilitud; anclas fijas).
## El nivel 10 es Stockfish sin limite: queda fuera de la escala (mas de 3190) y no se mide.
## Uso: godot --headless --path . -s tools/calibrar.gd -- [--partidas=6] [--paralelo=10] [--solo-ajuste]
## Deja logs/calibracion/partidas.tsv (se puede cortar y seguir: lo ya jugado no se repite) y datos/calibracion.json.

const CARPETA: String = "res://logs/calibracion"
const SALIDA: String = "res://datos/calibracion.json"
const ANCLA_MINIMA: int = 1320
const ANCLA_MAXIMA: int = 3190
const ANCLA_MS: int = 100
const TOPE_MEDIAS: int = 240
## Nivel supuesto de los tres primeros niveles del bot (no tienen "elo"): solo sirve para elegirles vecinos.
const SUPUESTO: Dictionary = {1: 500, 2: 750, 3: 950, 10: 3300}


class Jugador:
	var clave: String = ""
	var tipo: String = ""
	var nominal: int = 0
	var rival: Dictionary = {}
	var nivel: int = 0
	var con_maia: bool = false
	var motor: MotorUci
	var candidatas: Dictionary = {}
	var politica: Dictionary = {}
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	var respuesta: String = ""
	var pendiente: bool = false

	func iniciar() -> bool:
		motor = MotorUci.new()
		var hecho: bool = false
		if con_maia:
			hecho = motor.iniciar(Motores.lc0(), PackedStringArray(["--weights=" + Motores.red_maia(int(rival["maia"]))]))
			motor.opcion("Threads", 1)
			motor.opcion("VerboseMoveStats", true)
			motor.aviso.connect(_al_aviso)
		else:
			hecho = motor.iniciar(Motores.stockfish())
			motor.opcion("Threads", 1)
			motor.opcion("Hash", 16)
			if tipo == "ancla":
				motor.opcion("UCI_LimitStrength", true)
				motor.opcion("UCI_Elo", nominal)
			else:
				Nivel.configurar(motor, nivel)
		motor.info.connect(_al_info)
		motor.mejor_jugada.connect(_al_mejor)
		motor.nueva_partida()
		return hecho

	func _al_aviso(texto: String) -> void:
		var dato: Dictionary = Rivales.leer_politica(texto)
		if not dato.is_empty():
			politica[str(dato["uci"])] = float(dato["p"])

	func _al_info(datos: Dictionary) -> void:
		if (datos.get("pv", PackedStringArray()) as PackedStringArray).is_empty():
			return
		var candidata: Dictionary = {"uci": (datos["pv"] as PackedStringArray)[0]}
		if datos.has("mate"):
			candidata["mate"] = datos["mate"]
		else:
			candidata["cp"] = datos.get("cp", 0)
		candidatas[datos.get("multipv", 1)] = candidata

	## Lo mismo que hace la pantalla de la partida al recibir la jugada del motor.
	func _al_mejor(uci: String) -> void:
		var elegida: String = uci
		if con_maia:
			elegida = Rivales.elegir_maia(politica, uci, _medias, rival, azar)
		elif tipo != "ancla":
			var datos: Dictionary = Nivel.datos(nivel)
			if datos.has("candidatas") and candidatas.size() > 1:
				var lista: Array[Dictionary] = []
				for numero: Variant in candidatas:
					lista.append(candidatas[numero])
				elegida = Nivel.elegir(lista, int(datos["ruido_cp"]), azar)
		respuesta = elegida if not elegida.is_empty() else uci
		pendiente = false

	var _medias: int = 0

	func pedir(partida: Partida, ucis: PackedStringArray) -> void:
		candidatas.clear()
		politica.clear()
		respuesta = ""
		pendiente = true
		_medias = partida.medias_jugadas()
		if tipo == "rival":
			var de_libro: String = Rivales.de_libro(rival, ucis, azar)
			if not de_libro.is_empty() and Notacion.de_uci(partida.posicion, de_libro) != Posicion.JUGADA_NULA:
				respuesta = de_libro
				pendiente = false
				return
		if con_maia:
			motor.buscar(partida.fen_inicial, ucis, "nodes 1")
		elif tipo == "ancla":
			motor.buscar(partida.fen_inicial, ucis, "movetime %d" % ANCLA_MS)
		else:
			motor.buscar(partida.fen_inicial, ucis, Nivel.limites(nivel))


class Mesa:
	var blanco: Jugador
	var negro: Jugador
	var partida: Partida
	var ucis: PackedStringArray = PackedStringArray()
	var esperando: bool = false
	var resultado: float = -1.0
	var motivo: String = ""
	var empezo: int = 0

	func de_turno() -> Jugador:
		return blanco if partida.turno() == 0 else negro

	func avanzar() -> void:
		blanco.motor.procesar()
		negro.motor.procesar()
		if resultado >= 0.0:
			return
		if not blanco.motor.esta_listo() or not negro.motor.esta_listo():
			if Time.get_ticks_msec() - empezo > 60000 or not blanco.motor.vivo() or not negro.motor.vivo():
				resultado = 0.5
				motivo = "motor:%s:%s:%s" % ["B" if blanco.motor.vivo() else "b", "N" if negro.motor.vivo() else "n", " ".join(ucis.slice(-4))]
			return
		var jugador: Jugador = de_turno()
		if not esperando:
			jugador.pedir(partida, ucis)
			esperando = true
		if jugador.pendiente:
			if not jugador.motor.vivo():
				resultado = 0.5
				motivo = "motor:%s:%s" % [jugador.clave, " ".join(ucis.slice(-3))]
			return
		esperando = false
		var j: int = Notacion.de_uci(partida.posicion, jugador.respuesta)
		# Lc0 escribe el enroque como "rey a la torre" (e1h1): al otro motor se le pasa siempre en UCI corriente.
		var limpia: String = "" if j == Posicion.JUGADA_NULA else Notacion.uci(partida.posicion, j)
		if j == Posicion.JUGADA_NULA or not partida.jugar(j):
			resultado = 0.5
			motivo = "ilegal:" + jugador.respuesta
			return
		ucis.append(limpia)
		if partida.terminada():
			var ganador: int = partida.ganador()
			resultado = 0.5 if ganador < 0 else (1.0 if ganador == 0 else 0.0)
			motivo = "fin%d" % partida.fin
		elif partida.puede_reclamar_tablas():
			resultado = 0.5
			motivo = "reclamo"
		elif partida.medias_jugadas() >= TOPE_MEDIAS:
			resultado = 0.5
			motivo = "tope"

	func cerrar() -> void:
		blanco.motor.cerrar()
		negro.motor.cerrar()


var _por_pareja: int = 6
var _paralelo: int = 10
var _solo_ajuste: bool = false
## Con --solo=a,b solo se juegan las parejas en que participa alguno de esos (por ejemplo --solo=nivel:1,rival:nico).
var _solo: PackedStringArray = PackedStringArray()
var _pendientes: Array[Array] = []
var _mesas: Array[Mesa] = []
var _jugadas: Array[Array] = []
var _participantes: Dictionary = {}
var _total: int = 0
var _hechas: int = 0
var _inicio: int = 0
var _ultimo_aviso: int = 0
var _archivo: FileAccess


func _initialize() -> void:
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--partidas="):
			_por_pareja = maxi(2, argumento.get_slice("=", 1).to_int())
		elif argumento.begins_with("--paralelo="):
			_paralelo = clampi(argumento.get_slice("=", 1).to_int(), 1, 16)
		elif argumento.begins_with("--solo="):
			_solo = argumento.get_slice("=", 1).split(",", false)
		elif argumento == "--solo-ajuste":
			_solo_ajuste = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	_armar_participantes()
	_leer_jugadas()
	if not _solo_ajuste:
		_armar_parejas()
		var ruta: String = CARPETA.path_join("partidas.tsv")
		_archivo = FileAccess.open(ruta, FileAccess.READ_WRITE) if FileAccess.file_exists(ruta) else FileAccess.open(ruta, FileAccess.WRITE)
		if _archivo != null:
			_archivo.seek_end()
	_total = _pendientes.size()
	_inicio = Time.get_ticks_msec()
	print("Calibracion: %d participantes, %d partidas ya jugadas, %d por jugar (%d a la vez)." % [_participantes.size(),
		_jugadas.size(), _total, _paralelo])


func _ficha(clave: String) -> Dictionary:
	return _participantes[clave]


func _armar_participantes() -> void:
	for rival: Dictionary in Rivales.LISTA:
		_participantes["rival:" + str(rival["id"])] = {"tipo": "rival", "nominal": int(rival["elo"]), "rival": rival,
			"nivel": int(rival["nivel"]), "maia": Rivales.usa_maia(rival)}
	for nivel: int in range(1, Nivel.cuantos()):
		var datos: Dictionary = Nivel.datos(nivel)
		_participantes["nivel:%d" % nivel] = {"tipo": "nivel", "nominal": int(datos.get("elo", SUPUESTO.get(nivel, 1000))),
			"nivel": nivel, "maia": false}


func _ancla_de(puntos: int) -> int:
	return clampi(roundi(float(puntos) / 50.0) * 50, ANCLA_MINIMA, ANCLA_MAXIMA)


func _leer_jugadas() -> void:
	var ruta: String = CARPETA.path_join("partidas.tsv")
	if not FileAccess.file_exists(ruta):
		return
	for linea: String in FileAccess.get_file_as_string(ruta).split("\n", false):
		var campos: PackedStringArray = linea.split("\t")
		if campos.size() >= 3 and _cuenta(campos[4] if campos.size() > 4 else ""):
			_jugadas.append([campos[0], campos[1], campos[2].to_float()])


## Una partida cortada porque un motor se cayo o contesto una jugada imposible no dice nada de la fuerza de nadie:
## queda anotada en el archivo, pero no entra en las cuentas (y se vuelve a jugar).
func _cuenta(motivo: String) -> bool:
	return not motivo.begins_with("motor") and not motivo.begins_with("ilegal")


func _ya_jugadas(a: String, b: String) -> int:
	var cuantas: int = 0
	for jugada: Array in _jugadas:
		if (jugada[0] == a and jugada[1] == b) or (jugada[0] == b and jugada[1] == a):
			cuantas += 1
	return cuantas


func _armar_parejas() -> void:
	var orden: Array = _participantes.keys()
	orden.sort_custom(func(a: Variant, b: Variant) -> bool: return int(_ficha(a)["nominal"]) < int(_ficha(b)["nominal"]))
	var parejas: Dictionary = {}
	for i: int in orden.size():
		var clave: String = orden[i]
		var nominal: int = int(_ficha(clave)["nominal"])
		for desfase: int in [-150, 150]:
			parejas[[clave, "ancla:%d" % _ancla_de(nominal + desfase)]] = true
		for salto: int in [1, 2]:
			if i + salto < orden.size():
				parejas[[clave, str(orden[i + salto])]] = true
	for pareja: Variant in parejas:
		var a: String = (pareja as Array)[0]
		var b: String = (pareja as Array)[1]
		if not _solo.is_empty() and not _solo.has(a) and not _solo.has(b):
			continue
		var faltan: int = _por_pareja - _ya_jugadas(a, b)
		for k: int in maxi(0, faltan):
			_pendientes.append([a, b] if k % 2 == 0 else [b, a])
	# Mezcladas (siempre igual): asi no quedan todas las lentas juntas al final.
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	azar.seed = 20261210
	for i: int in range(_pendientes.size() - 1, 0, -1):
		var otro: int = azar.randi_range(0, i)
		var cambio: Array = _pendientes[i]
		_pendientes[i] = _pendientes[otro]
		_pendientes[otro] = cambio


func _crear_jugador(clave: String, semilla: int) -> Jugador:
	var jugador: Jugador = Jugador.new()
	jugador.clave = clave
	jugador.azar.seed = semilla
	if clave.begins_with("ancla:"):
		jugador.tipo = "ancla"
		jugador.nominal = clave.get_slice(":", 1).to_int()
	else:
		var ficha: Dictionary = _ficha(clave)
		jugador.tipo = str(ficha["tipo"])
		jugador.nominal = int(ficha["nominal"])
		jugador.nivel = int(ficha["nivel"])
		jugador.con_maia = bool(ficha["maia"])
		jugador.rival = ficha.get("rival", {})
	return jugador


func _process(_delta: float) -> bool:
	if _solo_ajuste:
		_ajustar()
		return true
	while _mesas.size() < _paralelo and not _pendientes.is_empty():
		var pareja: Array = _pendientes.pop_back()
		var mesa: Mesa = Mesa.new()
		var numero: int = _hechas + _mesas.size() + _jugadas.size()
		mesa.blanco = _crear_jugador(str(pareja[0]), 1000 + numero * 2)
		mesa.negro = _crear_jugador(str(pareja[1]), 1001 + numero * 2)
		mesa.partida = Partida.nueva()
		mesa.empezo = Time.get_ticks_msec()
		if not mesa.blanco.iniciar() or not mesa.negro.iniciar():
			push_error("No arranca un motor para %s contra %s" % [pareja[0], pareja[1]])
			mesa.cerrar()
			return true
		_mesas.append(mesa)
	for i: int in range(_mesas.size() - 1, -1, -1):
		var mesa: Mesa = _mesas[i]
		mesa.avanzar()
		if mesa.resultado >= 0.0:
			_hechas += 1
			if _cuenta(mesa.motivo):
				_jugadas.append([mesa.blanco.clave, mesa.negro.clave, mesa.resultado])
			if _archivo != null:
				_archivo.store_line("%s\t%s\t%s\t%d\t%s" % [mesa.blanco.clave, mesa.negro.clave, str(mesa.resultado),
					mesa.partida.medias_jugadas(), mesa.motivo])
				_archivo.flush()
			mesa.cerrar()
			_mesas.remove_at(i)
	var ahora: int = Time.get_ticks_msec()
	if ahora - _ultimo_aviso > 60000:
		_ultimo_aviso = ahora
		print("  %d de %d partidas (%d min)" % [_hechas, _total, (ahora - _inicio) / 60000])
	if _mesas.is_empty() and _pendientes.is_empty():
		_ajustar()
		return true
	OS.delay_msec(2)
	return false


## Maxima verosimilitud con las anclas fijas. Cada participante lleva ademas dos tablas "de mentira" contra su
## nivel supuesto: pesan poco y evitan que quien gano o perdio todo se vaya al infinito.
func _ajustar() -> void:
	var nivel: Dictionary = {}
	for clave: String in _participantes:
		nivel[clave] = float(_ficha(clave)["nominal"])
	var q: float = log(10.0) / 400.0
	for _vuelta: int in 400:
		for clave: String in _participantes:
			var suma: float = 0.0
			var info: float = 0.0
			var nominal: float = float(_ficha(clave)["nominal"])
			var esperado_previo: float = 1.0 / (1.0 + pow(10.0, (nominal - float(nivel[clave])) / 400.0))
			suma += 2.0 * (0.5 - esperado_previo)
			info += 2.0 * esperado_previo * (1.0 - esperado_previo)
			for jugada: Array in _jugadas:
				var soy_blanco: bool = jugada[0] == clave
				if not soy_blanco and jugada[1] != clave:
					continue
				var otro: String = jugada[1] if soy_blanco else jugada[0]
				var su_nivel: float = float(otro.get_slice(":", 1).to_int()) if otro.begins_with("ancla:") else float(nivel.get(otro, 1500.0))
				var esperado: float = 1.0 / (1.0 + pow(10.0, (su_nivel - float(nivel[clave])) / 400.0))
				var puntos: float = float(jugada[2]) if soy_blanco else 1.0 - float(jugada[2])
				suma += puntos - esperado
				info += esperado * (1.0 - esperado)
			nivel[clave] = float(nivel[clave]) + clampf(suma / maxf(0.05, info * q), -60.0, 60.0)
	var salida: Dictionary = {"fecha": Time.get_date_string_from_system(), "escala": "Stockfish UCI_Elo (anclas a %d ms por jugada)" % ANCLA_MS,
		"partidas": _jugadas.size(), "rivales": {}, "niveles": {}}
	var claves: Array = _participantes.keys()
	claves.sort_custom(func(a: Variant, b: Variant) -> bool: return float(nivel[a]) < float(nivel[b]))
	print("\nResultado (%d partidas):" % _jugadas.size())
	for clave: String in claves:
		var info: float = 0.0
		var jugadas: int = 0
		var puntos: float = 0.0
		for jugada: Array in _jugadas:
			var soy_blanco: bool = jugada[0] == clave
			if not soy_blanco and jugada[1] != clave:
				continue
			var otro: String = jugada[1] if soy_blanco else jugada[0]
			var su_nivel: float = float(otro.get_slice(":", 1).to_int()) if otro.begins_with("ancla:") else float(nivel.get(otro, 1500.0))
			var esperado: float = 1.0 / (1.0 + pow(10.0, (su_nivel - float(nivel[clave])) / 400.0))
			info += esperado * (1.0 - esperado)
			jugadas += 1
			puntos += float(jugada[2]) if soy_blanco else 1.0 - float(jugada[2])
		var margen: int = 400 if info <= 0.01 else mini(400, roundi(1.96 / (q * sqrt(info)) / 10.0) * 10)
		var dato: Dictionary = {"elo": roundi(float(nivel[clave]) / 10.0) * 10, "margen": margen, "partidas": jugadas,
			"nominal": int(_ficha(clave)["nominal"])}
		(salida["rivales" if clave.begins_with("rival:") else "niveles"] as Dictionary)[clave.get_slice(":", 1)] = dato
		print("  %-16s %4d ± %3d   (decia %4d; %4.1f de %d)" % [clave, int(dato["elo"]), margen, int(dato["nominal"]), puntos, jugadas])
	if _jugadas.is_empty():
		print("Sin partidas: no se escribe nada.")
		return
	var archivo: FileAccess = FileAccess.open(SALIDA, FileAccess.WRITE)
	archivo.store_string(JSON.stringify(salida, "\t") + "\n")
	print("Escrito " + SALIDA)
