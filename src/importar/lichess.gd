class_name Lichess
extends RefCounted
## Traer cosas de lichess por su API publica (sin cuenta ni clave): un estudio, un capitulo, una partida o las
## ultimas partidas de un usuario, siempre en PGN. Lo que se trae queda en el PC de quien lo pide, para su uso:
## los estudios son de sus autores y por eso NO vienen dentro del programa (docs/DATOS.md).
## Aqui solo se decide que pedir; la descarga la hace la pantalla.

const SERVIDOR: String = "https://lichess.org"
const MAXIMO_PARTIDAS: int = 50
## Como se presenta el programa al servidor. Sin datos de la persona.
const CABECERAS: PackedStringArray = ["Accept: application/x-chess-pgn", "User-Agent: Octava (ajedrez de escritorio)"]


static func _es_id(texto: String, largo: int) -> bool:
	if texto.length() != largo:
		return false
	for letra: String in texto:
		if not (letra >= "a" and letra <= "z") and not (letra >= "A" and letra <= "Z") and not (letra >= "0" and letra <= "9"):
			return false
	return true


static func _es_usuario(texto: String) -> bool:
	if texto.length() < 2 or texto.length() > 30:
		return false
	for letra: String in texto:
		if not (letra >= "a" and letra <= "z") and not (letra >= "A" and letra <= "Z") and not (letra >= "0" and letra <= "9") \
				and letra != "_" and letra != "-":
			return false
	return true


## Entiende lo que escribio la persona: el enlace de un estudio, de un capitulo, de una partida, de un perfil, o
## un nombre de usuario a secas. Devuelve {"tipo", "url"} o {} si no es nada de eso.
static func pedido(escrito: String) -> Dictionary:
	var texto: String = escrito.strip_edges()
	if texto.is_empty():
		return {}
	var ruta: String = texto
	for prefijo: String in ["https://", "http://"]:
		if ruta.begins_with(prefijo):
			ruta = ruta.substr(prefijo.length())
	var es_enlace: bool = ruta.begins_with("lichess.org/") or ruta.begins_with("www.lichess.org/")
	if not es_enlace:
		# Sin enlace solo puede ser un usuario.
		if _es_usuario(texto):
			return {"tipo": "usuario", "url": _de_usuario(texto)}
		return {}
	ruta = ruta.substr(ruta.find("/") + 1)
	for corte: String in ["#", "?"]:
		if corte in ruta:
			ruta = ruta.substr(0, ruta.find(corte))
	var partes: PackedStringArray = ruta.split("/", false)
	if partes.is_empty():
		return {}
	if partes[0] == "study" and partes.size() >= 2 and _es_id(partes[1], 8):
		var opciones: String = "?clocks=false&comments=true&variations=true"
		if partes.size() >= 3 and _es_id(partes[2], 8):
			return {"tipo": "capitulo", "url": "%s/api/study/%s/%s.pgn%s" % [SERVIDOR, partes[1], partes[2], opciones]}
		return {"tipo": "estudio", "url": "%s/api/study/%s.pgn%s" % [SERVIDOR, partes[1], opciones]}
	if partes[0] == "@" and partes.size() >= 2 and _es_usuario(partes[1]):
		return {"tipo": "usuario", "url": _de_usuario(partes[1])}
	# Una partida: ocho letras (o doce, con la parte privada del jugador, que no hace falta).
	if _es_id(partes[0], 8) or _es_id(partes[0], 12):
		return {"tipo": "partida", "url": "%s/game/export/%s?clocks=false&evals=false" % [SERVIDOR, partes[0].substr(0, 8)]}
	return {}


static func _de_usuario(nombre: String) -> String:
	return "%s/api/games/user/%s?max=%d&clocks=false&evals=false&opening=true" % [SERVIDOR, nombre, MAXIMO_PARTIDAS]
