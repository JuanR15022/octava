class_name Ajedrez960
extends RefCounted
## Las 960 posiciones iniciales de Chess960 (numeracion de Scharnagl; la 518 es la del ajedrez clasico).

const _CABALLOS: Array[String] = ["NNRKR", "NRNKR", "NRKNR", "NRKRN", "RNNKR", "RNKNR", "RNKRN", "RKNNR", "RKNRN",
	"RKRNN"]


## Piezas de la primera fila, de la columna a a la h, para el numero 0..959.
static func fila(numero: int) -> String:
	var n: int = clampi(numero, 0, 959)
	var casillas: Array[String] = ["", "", "", "", "", "", "", ""]
	casillas[(n % 4) * 2 + 1] = "B"
	n = n / 4
	casillas[(n % 4) * 2] = "B"
	n = n / 4
	_poner_en_libre(casillas, n % 6, "Q")
	n = n / 6
	for letra: String in _CABALLOS[n]:
		_poner_en_libre(casillas, 0, letra)
	return "".join(casillas)


static func fen(numero: int) -> String:
	var blancas: String = fila(numero)
	var enroques: String = ""
	for columna: int in range(7, -1, -1):
		if blancas[columna] == "R":
			enroques += char(65 + columna)
	return "%s/pppppppp/8/8/8/8/PPPPPPPP/%s w %s%s - 0 1" % [blancas.to_lower(), blancas, enroques,
		enroques.to_lower()]


static func _poner_en_libre(casillas: Array[String], orden: int, letra: String) -> void:
	var libres: int = 0
	for columna: int in 8:
		if casillas[columna].is_empty():
			if libres == orden:
				casillas[columna] = letra
				return
			libres += 1
