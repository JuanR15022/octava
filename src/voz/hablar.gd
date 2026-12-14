class_name Hablar
extends RefCounted
## Quien habla y como. Cada clase de comentario se regula por separado en Ajustes:
##   rival (sus frases), narrador (el comentarista), calidad (avisos del entrenador: "buena jugada", "error") y
##   por_que (la explicacion que se pide con un boton).
## Cada una puede ir con voz y texto, solo texto o apagada, y por encima hay un mando general (el boton rapido de la
## partida): voz y texto, solo texto o silencio total. Vale el menor de los dos.

enum Nivel { APAGADO, TEXTO, VOZ }

const CATEGORIAS: Array[String] = ["rival", "narrador", "calidad", "por_que"]


static func general() -> int:
	return clampi(int(Ajustes.leer("hablar")), Nivel.APAGADO, Nivel.VOZ)


static func nivel(categoria: String) -> int:
	return mini(general(), clampi(int(Ajustes.leer("hablar_" + categoria)), Nivel.APAGADO, Nivel.VOZ))


## Si los comentarios de esa clase se escriben en pantalla.
static func texto(categoria: String) -> bool:
	# El "por que" lo pide el jugador con un boton: su texto se muestra siempre, lo que se regula es la voz.
	return categoria == "por_que" or nivel(categoria) >= Nivel.TEXTO


## Si los comentarios de esa clase se dicen en voz alta.
static func voz(categoria: String) -> bool:
	return nivel(categoria) >= Nivel.VOZ


## Dice el texto si esa clase de comentario tiene la voz encendida. Devuelve si se mando a decir.
static func decir(categoria: String, frase: String, personaje: String = "narrador", voz_clave: String = "") -> bool:
	if not voz(categoria):
		return false
	return Voz.decir(frase, personaje, voz_clave)


## El mando general pasa al siguiente: voz y texto -> solo texto -> silencio -> voz y texto.
static func siguiente_general() -> int:
	var nuevo: int = (general() + 2) % 3
	Ajustes.poner("hablar", nuevo)
	return nuevo
