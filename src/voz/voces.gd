class_name Voces
extends RefCounted
## Las voces que OCTAVA puede usar y quien puede usar cada una.
## Regla dura (AGENTS.md, regla 10): las voces clonadas de Juan solo suenan en el personaje "Bot Juan" y solo con el
## interruptor de verificacion encendido. Para todo lo demas solo valen las voces estandar de esta lista: cualquier
## otro id se rechaza, asi una voz clonada no puede colarse por un dato mal puesto.

const PERSONAJE_JUAN: String = "bot_juan"
## Voces predeterminadas de ElevenLabs (categoria "premade"), que hablan espanol con los modelos multilingues.
const ESTANDAR: Dictionary = {
	"george": {"id": "JBFqnCBsd6RMkjVDRZzb", "nombre": "George"},
	"matilda": {"id": "XrExE9yKIg1WjnnlVkGX", "nombre": "Matilda"},
	"sarah": {"id": "EXAVITQu4vr4xnSDxMaL", "nombre": "Sarah"},
	"roger": {"id": "CwhRBWXzGAHq8TQ4Fs17", "nombre": "Roger"},
	"charlie": {"id": "IKne3meq5aSn9XLyUdCD", "nombre": "Charlie"},
	"will": {"id": "bIHbv24MWmeRgasZH58o", "nombre": "Will"},
	"eric": {"id": "cjVigY5qzO86Huf0OWal", "nombre": "Eric"},
	"laura": {"id": "FGY2WhTYpPnrIDTdsKH5", "nombre": "Laura"},
	"callum": {"id": "N2lVS1w4EtoT3dr4eOWO", "nombre": "Callum"},
	"river": {"id": "SAz9YHcvj6GT2YYXdXww", "nombre": "River"},
	"liam": {"id": "TX3LPaxmHKxFdv7VOQHJ", "nombre": "Liam"},
	"alice": {"id": "Xb7hH8MSUJpSbSDYk0k2", "nombre": "Alice"},
	"jessica": {"id": "cgSgspJ2msm6clMCkdW9", "nombre": "Jessica"},
	"chris": {"id": "iP95p4xoKVk53GoZ742B", "nombre": "Chris"},
	"brian": {"id": "nPczCjzI2devNBz1zQrb", "nombre": "Brian"},
	"daniel": {"id": "onwK4e9ZLuTAKqWW03F9", "nombre": "Daniel"},
	"lily": {"id": "pFZP5JQG7iQjIQuC4Bku", "nombre": "Lily"},
	"bill": {"id": "pqHfZKP75CvOlQylNhV4", "nombre": "Bill"},
}
## Voces nativas en espanol de la Voice Library compartida de ElevenLabs (se usan por su id, sin ocupar huecos
## de la cuenta). Autoras y licencia en CREDITS.md. Nunca una clonada ni una que imite a alguien real.
const NATIVAS: Dictionary = {
	"es_leo": {"id": "la6RPabI2cxKM6nIEr7B", "nombre": "Leo Timoteo", "acento": "latinoamericano"},
	"es_aurora": {"id": "aYQAm4rWuigkeuRA5i92", "nombre": "Grandma Aurora", "acento": "latinoamericano"},
	"es_mario": {"id": "tomkxGQGz4b1kE0EM722", "nombre": "Mario", "acento": "latinoamericano"},
	"es_marcela": {"id": "86V9x9hrQds83qf7zaGn", "nombre": "Marcela", "acento": "colombiano"},
	"es_boga": {"id": "NGuczaxV7CJACyG07XxA", "nombre": "El Boga", "acento": "colombiano"},
	"es_isabel": {"id": "rixsIpPlTphvsJd2mI03", "nombre": "Isabel", "acento": "mexicano"},
	"es_tony": {"id": "851ejYcv2BoNPjrkw93G", "nombre": "Tony", "acento": "de España"},
	"es_lina": {"id": "yfUfwZTRubVrsUZWqzwp", "nombre": "Lina", "acento": "colombiano"},
	"es_mauricio": {"id": "94zOad0g7T7K4oa7zhDq", "nombre": "Mauricio", "acento": "latinoamericano"},
	"es_sara": {"id": "gD1IexrzCvsXPHUuT0s3", "nombre": "Sara Martin", "acento": "de España"},
	"es_arturo": {"id": "N2HSRirbsHTZ8DE2WqjB", "nombre": "Arturo Casares", "acento": "latinoamericano"},
	"es_tatiana": {"id": "2rigMbVWLdqtBSCahJFX", "nombre": "Tatiana Martin", "acento": "latinoamericano"},
	"es_enrique": {"id": "gbTn1bmCvNgk0QEAVyfM", "nombre": "Enrique M. Nieto", "acento": "mexicano"},
	"es_lydia": {"id": "SDVJaMLoJa7wc3s2sn7d", "nombre": "Lydia", "acento": "de España"},
	"es_alberto": {"id": "l1zE9xgNpUTaQCZzpNJa", "nombre": "Alberto Rodríguez", "acento": "latinoamericano"},
	"es_raquel": {"id": "1eHrpOW5l98cxiSRjbzJ", "nombre": "Raquel", "acento": "de España"},
	"es_martin": {"id": "Wl3O9lmFSMgGFTTwuS6f", "nombre": "Martin Alvarez", "acento": "latinoamericano"},
	"es_pilar": {"id": "x6LHvMgpXmty838MUqHh", "nombre": "Pilar Durán", "acento": "colombiano"},
	"es_ninoska": {"id": "zl1Ut8dvwcVSuQSB9XkG", "nombre": "Ninoska", "acento": "latinoamericano"},
	"es_jero": {"id": "BA9cNjWbhQS21s1zvak0", "nombre": "Jero", "acento": "colombiano"},
}
## Con la interfaz en espanol cada personaje habla con su voz nativa (las premade, en ingles, sonaban con acento raro).
const ESPANOL_PERSONAJE: Dictionary = {"nico": "es_leo", "rosa": "es_aurora", "tomas": "es_mario", "lucia": "es_marcela",
	"beto": "es_boga", "irene": "es_isabel", "samuel": "es_tony", "valentina": "es_lina", "ramiro": "es_mauricio",
	"sofia": "es_sara", "aurelio": "es_arturo", "elena": "es_tatiana", "entrenador": "es_ninoska", "bot_juan": "es_jero"}
## Y cada voz de narrador que se elige en Ajustes tiene su pareja nativa.
const ESPANOL_CLAVE: Dictionary = {"george": "es_enrique", "matilda": "es_lydia", "daniel": "es_alberto",
	"sarah": "es_raquel", "brian": "es_martin", "alice": "es_pilar"}
## Las que se ofrecen para el narrador en Ajustes.
const DE_NARRADOR: Array[String] = ["george", "matilda", "daniel", "sarah", "brian", "alice"]
## Voz de cada personaje fijo cuando no se pide otra.
const PERSONAJES: Dictionary = {"narrador": "george", "entrenador": "matilda", "bot_juan": "will"}
## La voz de reemplazo de "Bot Juan": la que usa mientras su voz propia no este verificada (y siempre que el
## interruptor este apagado).
const REEMPLAZO_JUAN: String = "will"
## Lista vigilada: las voces clonadas de Juan. Nadie mas que "Bot Juan" (Fase 5) puede usarlas.
const CLONADAS: Array[String] = ["sEW4wK63xZb85j3Vd3gb", "XOYIlc4PAyfsVEla0Bw3", "RyfTqexy2tTXla3vNilN"]

## Menos estabilidad para las personalidades expresivas; algo mas para quien habla con calma.
const ESTABILIDAD: Dictionary = {"nico": 0.35, "rosa": 0.43, "tomas": 0.35, "lucia": 0.44, "beto": 0.35,
	"irene": 0.45, "samuel": 0.36, "valentina": 0.38, "ramiro": 0.45, "sofia": 0.45, "aurelio": 0.44,
	"elena": 0.43, "entrenador": 0.44}


static func ajustes_de(personaje: String) -> Dictionary:
	var estabilidad: float = float(ESTABILIDAD.get(personaje, 0.40))
	return {"stability": estabilidad, "similarity_boost": 0.80, "style": 0.55 - estabilidad, "use_speaker_boost": true}


## El id de servicio de una voz estandar ("" si esa clave no existe).
static func id_de(clave: String) -> String:
	var datos: Dictionary = _datos(clave)
	return str(datos.get("id", ""))


static func _datos(clave: String) -> Dictionary:
	if ESTANDAR.has(clave):
		return ESTANDAR[clave]
	return NATIVAS.get(clave, {})


## Si la voz debe salir en espanol nativo (la interfaz esta en espanol).
static func en_espanol() -> bool:
	return TranslationServer.get_locale().begins_with("es")


## La clave que de verdad suena: en espanol, la pareja nativa de la elegida (si la tiene).
static func clave_efectiva(personaje: String, clave: String) -> String:
	var base: String = clave if not clave.is_empty() else clave_de(personaje)
	if not en_espanol():
		return base
	if ESPANOL_PERSONAJE.has(personaje):
		return str(ESPANOL_PERSONAJE[personaje])
	return str(ESPANOL_CLAVE.get(base, base))


## El nombre que se muestra en Ajustes para una voz de narrador (el de su pareja nativa en espanol).
static func nombre_de(clave: String) -> String:
	var efectiva: String = str(ESPANOL_CLAVE.get(clave, clave)) if en_espanol() else clave
	return str(_datos(efectiva).get("nombre", clave))


static func es_estandar(voz_id: String) -> bool:
	for lista: Dictionary in [ESTANDAR, NATIVAS]:
		for clave: Variant in lista:
			if str((lista[clave] as Dictionary)["id"]) == voz_id:
				return true
	return false


## La clave de voz que le toca a un personaje. El narrador usa la que el jugador eligio en Ajustes.
static func clave_de(personaje: String) -> String:
	if personaje == "narrador":
		var elegida: String = str(Ajustes.leer("voz_narrador"))
		if ESTANDAR.has(elegida):
			return elegida
	return str(PERSONAJES.get(personaje, PERSONAJES["narrador"]))


## El id de servicio con que habla ese personaje. "clave" vacia = su voz de siempre. Solo "Bot Juan", y solo con el
## interruptor de verificacion encendido por el dueno, sale con la voz clonada; en cualquier otro caso es una estandar.
static func id_para(personaje: String, clave: String, juan_verificada: bool) -> String:
	if personaje == PERSONAJE_JUAN and juan_verificada:
		return CLONADAS[0]
	return id_de(clave_efectiva(personaje, clave))


## Si ese personaje puede hablar con esa voz.
static func permitida(voz_id: String, personaje: String, juan_verificada: bool) -> bool:
	if voz_id.is_empty():
		return false
	if voz_id in CLONADAS:
		return personaje == PERSONAJE_JUAN and juan_verificada
	return es_estandar(voz_id)
