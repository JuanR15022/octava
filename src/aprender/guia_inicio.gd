class_name GuiaInicio
extends RefCounted
## Conserva el paso y la partida de la guia. Los aciertos, el nivel y la ruta siguen en sus registros habituales.

const RUTA: String = "user://guia_inicio.json"
const EN_CURSO: String = "user://en_curso_guia.json"
const ETAPAS: Array[String] = ["presentacion", "partida", "revision", "ruta", "hecho"]

var ruta: String
var datos: Dictionary = {}


func _init(archivo: String = RUTA) -> void:
	ruta = archivo
	var leido: Variant = Guardado.leer_json(ruta, {})
	if leido is Dictionary:
		datos = leido


func etapa() -> String:
	var valor: String = str(datos.get("etapa", "presentacion"))
	return valor if valor in ETAPAS else "presentacion"


func activa() -> bool:
	return bool(datos.get("activa", false)) and etapa() != "hecho"


func mostrar_al_abrir() -> bool:
	## La primera vez (todavia no existe el archivo de la guia) se ofrece siempre, tambien si el perfil trae partidas,
	## ajustes o una partida a medias de antes: quien ya jugo la salta con un boton. Saltada o terminada no vuelve a
	## salir sola (queda en Ajustes, «Volver a ver la guia de inicio»).
	if datos.is_empty():
		return true
	return activa()


func comenzar() -> void:
	datos["activa"] = true
	if etapa() == "hecho":
		datos["etapa"] = "presentacion"
	guardar()


func pasar(a: String) -> void:
	datos["etapa"] = a
	guardar()


func saltar() -> void:
	datos["activa"] = false
	guardar()


## Devuelve falso si el disco no dejo escribir; quien llama decide que conservar.
func guardar() -> bool:
	return Guardado.escribir_json(ruta, datos)


func guardar_partida(jugada: Partida, color: int) -> bool:
	datos["pgn"] = Pgn.exportar(jugada)
	datos["color"] = color
	datos["etapa"] = "revision"
	return guardar()


func partida() -> Partida:
	var partidas: Array = Pgn.importar(str(datos.get("pgn", "")))["partidas"]
	return partidas[0] if not partidas.is_empty() else null


func falta_ubicacion_tactica() -> bool:
	return Ruta.nivel(Repaso.hoy())["de"] == "inicial" and partida() == null


func configuracion(de_rival: String = "") -> Dictionary:
	var control: String = "10+0"
	var ritmo: String = MiNivel.ritmo_de(control)
	var puntos: float = float(MiNivel.nivel(ritmo, Repaso.hoy())["puntos"])
	var id: String = de_rival if not Rivales.por_id(de_rival).is_empty() else str(Rivales.recomendados(puntos)["igual"])
	var rival: Dictionary = Rivales.por_id(id)
	return {"modo": "bot", "rival": id, "nivel": int(rival["nivel"]), "color": randi() % 2, "ritmo": control,
		"clasificada": true, "guia": true}


func registrar_revision(informe: Dictionary) -> void:
	var color: int = int(datos.get("color", -1))
	var fases: Array = informe.get("fases", [])
	datos["revisada"] = true
	datos["momentos"] = fases[color] if color >= 0 and color < fases.size() else {}
	guardar()
