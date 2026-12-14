class_name Reloj
extends RefCounted
## Reloj de ajedrez. Solo cuenta: quien lo usa le dice cuanto tiempo paso (avanzar) y cuando alguien movio (pulsar).
##
## FISCHER: tras cada jugada se suma el incremento completo.
## BRONSTEIN: tras cada jugada se devuelve lo gastado en ella, hasta el incremento (nunca ganas tiempo).
## RETRASO: el reloj espera "incremento" antes de empezar a descontar en cada jugada.

enum Modo { SIN_RELOJ, FISCHER, BRONSTEIN, RETRASO }

signal bandera(color: int)

var modo: Modo = Modo.SIN_RELOJ
var restante_ms: PackedInt64Array = PackedInt64Array([0, 0])
var incremento_ms: PackedInt64Array = PackedInt64Array([0, 0])
## Color cuyo reloj corre, o -1 si esta en pausa.
var activo: int = -1
## Color al que se le cayo la bandera, o -1.
var caido: int = -1
var _gastado_ms: int = 0
var _retraso_ms: int = 0
var _en_pausa: int = -1


## Tiempos iguales para los dos. Para ventajas o Armagedon, cambia restante_ms e incremento_ms despues.
static func crear(modo_reloj: Modo, inicial_ms: int, extra_ms: int = 0) -> Reloj:
	var reloj: Reloj = Reloj.new()
	reloj.modo = modo_reloj
	reloj.restante_ms = PackedInt64Array([inicial_ms, inicial_ms])
	reloj.incremento_ms = PackedInt64Array([extra_ms, extra_ms])
	return reloj


func iniciar(color: int, extra_usado_ms: int = 0) -> void:
	if modo == Modo.SIN_RELOJ or caido >= 0:
		return
	activo = color
	_empezar_jugada()
	var usado: int = clampi(extra_usado_ms, 0, incremento_ms[color])
	if modo == Modo.BRONSTEIN:
		_gastado_ms = usado
	elif modo == Modo.RETRASO:
		_retraso_ms -= usado


## Parte del extra de este turno que ya se uso. Basta guardarla junto con los tiempos restantes.
func extra_usado() -> int:
	if activo < 0:
		return 0
	if modo == Modo.BRONSTEIN:
		return mini(_gastado_ms, incremento_ms[activo])
	if modo == Modo.RETRASO:
		return incremento_ms[activo] - _retraso_ms
	return 0


func pausar() -> void:
	if activo >= 0:
		_en_pausa = activo
		activo = -1


func reanudar() -> void:
	if _en_pausa >= 0 and caido < 0:
		activo = _en_pausa
		_en_pausa = -1


## Levanta la bandera caida (al deshacer una jugada perdida por tiempo): ese color sigue con al menos "minimo_ms".
## El reloj queda parado; quien lo usa lo vuelve a iniciar.
func levantar_bandera(minimo_ms: int) -> void:
	if caido < 0:
		return
	restante_ms[caido] = maxi(restante_ms[caido], minimo_ms)
	caido = -1
	_en_pausa = -1


func avanzar(ms: int) -> void:
	if activo < 0 or ms <= 0:
		return
	var resto: int = ms
	if _retraso_ms > 0:
		var usado: int = mini(_retraso_ms, resto)
		_retraso_ms -= usado
		resto -= usado
	if resto <= 0:
		return
	_gastado_ms += resto
	restante_ms[activo] -= resto
	if restante_ms[activo] <= 0:
		restante_ms[activo] = 0
		caido = activo
		activo = -1
		bandera.emit(caido)


## El color que tenia el reloj corriendo acaba de mover: recibe su extra y pasa el turno.
func pulsar() -> void:
	if activo < 0:
		return
	if modo == Modo.FISCHER:
		restante_ms[activo] += incremento_ms[activo]
	elif modo == Modo.BRONSTEIN:
		restante_ms[activo] += mini(incremento_ms[activo], _gastado_ms)
	activo ^= 1
	_empezar_jugada()


## Texto para mostrar: "5:00", "0:09.4" por debajo de 10 s, "1:02:03" por encima de una hora.
static func texto(ms: int) -> String:
	var total: int = maxi(0, ms)
	if total < 10000:
		return "0:%02d.%d" % [total / 1000, (total % 1000) / 100]
	var segundos: int = (total + 999) / 1000
	if segundos >= 3600:
		return "%d:%02d:%02d" % [segundos / 3600, (segundos % 3600) / 60, segundos % 60]
	return "%d:%02d" % [segundos / 60, segundos % 60]


## Etiqueta del PGN: [%clk 0:04:58]
static func texto_pgn(ms: int) -> String:
	var segundos: int = maxi(0, ms) / 1000
	return "[%%clk %d:%02d:%02d]" % [segundos / 3600, (segundos % 3600) / 60, segundos % 60]


func _empezar_jugada() -> void:
	_gastado_ms = 0
	_retraso_ms = incremento_ms[activo] if modo == Modo.RETRASO else 0
