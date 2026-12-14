class_name TextoHablado
extends RefCounted
## Convierte solo la notacion que ya estaba en el texto. Las casillas se leen con su letra y su numero por separado.

const FIGURAS: String = "♙♘♗♖♕♔♟♞♝♜♛♚"
const PIEZAS: String = "PCATDRNBQK" + FIGURAS
static var _notacion: RegEx = RegEx.create_from_string(
	"(?<![\\p{L}\\d_])(?:([0O]-[0O](?:-[0O])?)|([%s])?([a-h]?[1-8]?)(x|[-–])?([a-h][1-8])(?:=?([%s]))?)([+#]{0,2})[!?]{0,2}(?![\\p{L}\\d_])" % [
		PIEZAS, PIEZAS])
static var _numero_jugada: RegEx = RegEx.create_from_string(
	"(?<![\\p{L}\\d])\\d+\\.(?:\\.\\.)?\\s*(?=(?:[%sa-h1-8x–-]{0,4}[a-h][1-8]|[0O]-[0O]))" % PIEZAS)
static var _signos_sueltos: RegEx = RegEx.create_from_string("[+#=!?]{2,}|[+#=]|(?<!\\p{L})[x×](?!\\p{L})")


static func _texto(clave: String) -> String:
	return str(TranslationServer.translate(clave))


static func _pieza(letra: String, letras: String) -> String:
	var figura: int = FIGURAS.find(letra)
	if figura >= 0:
		return _texto("PIEZA_%d" % (1 + figura % 6)).to_lower()
	var tipo: int = letras.find(letra)
	if tipo < 1:
		tipo = (Notacion.LETRAS_PGN if letras == Notacion.LETRAS_ES else Notacion.LETRAS_ES).find(letra)
	return _texto("PIEZA_%d" % maxi(1, tipo)).to_lower()


static func _casilla(casilla: String) -> String:
	return "%s %s" % [casilla[0], _texto("VOZ_NUM_%s" % casilla[1])]


static func convertir(texto: String, letras: String) -> String:
	var base: String = _numero_jugada.sub(texto, "", true)
	var partes: PackedStringArray = PackedStringArray()
	var anterior: int = 0
	for coincidencia: RegExMatch in _notacion.search_all(base):
		partes.append(base.substr(anterior, coincidencia.get_start() - anterior))
		var dicho: String = _jugada(coincidencia, letras)
		if (coincidencia.get_start() == 0 or base.left(coincidencia.get_start()).strip_edges().ends_with(".")) and not dicho.is_empty():
			dicho = dicho[0].to_upper() + dicho.substr(1)
		partes.append(dicho)
		anterior = coincidencia.get_end()
	partes.append(base.substr(anterior))
	return _signos_sueltos.sub("".join(partes), "", true).strip_edges()


static func _jugada(dato: RegExMatch, letras: String) -> String:
	var enroque: String = dato.get_string(1)
	var letra: String = dato.get_string(2)
	var origen: String = dato.get_string(3)
	var separador: String = dato.get_string(4)
	var destino: String = dato.get_string(5)
	var promocion: String = dato.get_string(6)
	var jaque: String = dato.get_string(7)
	var dicho: String
	if not enroque.is_empty():
		dicho = _texto("VOZ_ENROQUE_LARGO" if enroque.length() == 5 else "VOZ_ENROQUE_CORTO")
	elif letra.is_empty() and origen.is_empty() and separador.is_empty() and promocion.is_empty():
		dicho = _casilla(destino)
	else:
		var pieza: String = _pieza(letra if not letra.is_empty() else "P", letras)
		if origen.length() == 2:
			pieza = _texto("VOZ_PIEZA_DESDE") % [pieza, _casilla(origen)]
		elif not origen.is_empty():
			pieza = _texto("VOZ_PIEZA_DE") % [pieza, _texto("VOZ_NUM_" + origen) if origen.is_valid_int() else origen]
		dicho = _texto("VOZ_CAPTURA" if separador == "x" else "VOZ_MUEVE") % [pieza, _casilla(destino)]
		if not promocion.is_empty():
			dicho += _texto("VOZ_CORONA") % _pieza(promocion, letras)
	if "#" in jaque:
		dicho += _texto("VOZ_MATE")
	elif "+" in jaque:
		dicho += _texto("VOZ_JAQUE")
	return dicho
