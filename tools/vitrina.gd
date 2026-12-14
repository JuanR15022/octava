extends SceneTree
## Arranca la vitrina (tools/vitrina_obra.gd) cuando los autoloads ya existen: este guion se compila antes que ellos.


func _initialize() -> void:
	call_deferred("_correr")


func _correr() -> void:
	var obra: RefCounted = (load("res://tools/vitrina_obra.gd") as GDScript).new()
	await obra.call("correr", self)
