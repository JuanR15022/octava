class_name PresupuestoVoz
extends RefCounted
## La cuenta propia de OCTAVA de lo que gasta en voz. La cuenta de ElevenLabs es compartida con otros proyectos:
## por eso el programa se pone su propio tope (30.000 creditos al mes y 2.000 al dia) y, al llegar, deja de pedir
## voz nueva (sigue sonando lo que ya esta en cache y el respaldo local). El jugador puede bajar el tope, no subirlo.

const TOPE_MES_MAXIMO: int = 30000
const TOPE_DIA: int = 2000
## Topes mensuales que ofrece la pantalla de ajustes.
const TOPES: Array[int] = [5000, 10000, 20000, 30000]
## Creditos por caracter de cada modelo (docs/PLAN.md, seccion 8). Un modelo que no este aqui cuenta completo.
const FACTOR: Dictionary = {"eleven_flash_v2_5": 0.5, "eleven_v4_turbo": 0.5, "eleven_multilingual_v2": 1.0}

var ruta: String = "user://voz_gasto.json"
var tope_mes: int = TOPE_MES_MAXIMO
var _mes: String = ""
var _dia: String = ""
var _gastado_mes: int = 0
var _gastado_dia: int = 0
## Hay gasto que no se pudo escribir en el disco: mientras siga asi no se pide voz nueva (si no, al reiniciar el
## programa volveria el saldo viejo y se gastaria dos veces).
var _sin_guardar: bool = false


## La fecha de hoy como "AAAA-MM-DD".
static func hoy() -> String:
	return Time.get_date_string_from_system()


static func costo(texto: String, modelo: String) -> int:
	return ceili(float(texto.length()) * float(FACTOR.get(modelo, 1.0)))


func cargar() -> void:
	var leido: Variant = Guardado.leer_json(ruta, null)
	if leido is Dictionary:
		var d: Dictionary = leido
		_mes = str(d.get("mes", ""))
		_dia = str(d.get("dia", ""))
		_gastado_mes = maxi(0, int(d.get("gastado_mes", 0)))
		_gastado_dia = maxi(0, int(d.get("gastado_dia", 0)))


func guardar() -> bool:
	return Guardado.escribir_json(ruta, {"version": 1, "mes": _mes, "dia": _dia, "gastado_mes": _gastado_mes,
		"gastado_dia": _gastado_dia})


func poner_tope(creditos: int) -> void:
	tope_mes = clampi(creditos, 0, TOPE_MES_MAXIMO)


## Al cambiar de dia o de mes la cuenta de ese tramo vuelve a cero.
func _al_dia(fecha: String) -> void:
	if fecha.left(7) != _mes:
		_mes = fecha.left(7)
		_gastado_mes = 0
	if fecha != _dia:
		_dia = fecha
		_gastado_dia = 0


func gastado_mes(fecha: String) -> int:
	_al_dia(fecha)
	return _gastado_mes


func gastado_dia(fecha: String) -> int:
	_al_dia(fecha)
	return _gastado_dia


## Si todavia cabe ese gasto sin pasar ninguno de los dos topes.
func puede(creditos: int, fecha: String) -> bool:
	_al_dia(fecha)
	if _sin_guardar:
		_sin_guardar = not guardar()
	if _sin_guardar:
		return false
	return creditos >= 0 and _gastado_mes + creditos <= tope_mes and _gastado_dia + creditos <= TOPE_DIA


func anotar(creditos: int, fecha: String) -> void:
	_al_dia(fecha)
	_gastado_mes += maxi(0, creditos)
	_gastado_dia += maxi(0, creditos)
	_sin_guardar = not guardar()


## Aparta ese gasto ANTES de pedir la voz y lo deja escrito. Si no se puede escribir, no se aparta nada y devuelve
## false: asi nunca hay un gasto hecho que el disco no conozca (ni siquiera si el programa se cierra despues).
func reservar(creditos: int, fecha: String) -> bool:
	if not puede(creditos, fecha):
		return false
	_gastado_mes += creditos
	_gastado_dia += creditos
	if guardar():
		return true
	_gastado_mes -= creditos
	_gastado_dia -= creditos
	return false


## El pedido apartado no se llego a cobrar (fallo la red o el servicio): se devuelve.
func devolver(creditos: int, fecha: String) -> void:
	_al_dia(fecha)
	_gastado_mes = maxi(0, _gastado_mes - maxi(0, creditos))
	_gastado_dia = maxi(0, _gastado_dia - maxi(0, creditos))
	_sin_guardar = not guardar()


## En que escalon de aviso va el mes: 0, 50, 80 o 100 (por ciento del tope).
func aviso(fecha: String) -> int:
	_al_dia(fecha)
	if tope_mes <= 0 or _gastado_mes >= tope_mes:
		return 100
	var parte: float = float(_gastado_mes) / float(tope_mes)
	return 80 if parte >= 0.8 else (50 if parte >= 0.5 else 0)
