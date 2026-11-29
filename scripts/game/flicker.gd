extends MeshInstance3D
## Llama que parpadea (escala y vaivén) para los braseros y los incendios del castillo.

var _time := randf() * 10.0
var _base := Vector3.ONE


func _ready() -> void:
	_base = scale


func _process(delta: float) -> void:
	_time += delta
	var f := 1.0 + sin(_time * 9.0) * 0.08 + sin(_time * 23.0) * 0.05
	scale = Vector3(_base.x * (2.0 - f), _base.y * f, _base.z * (2.0 - f))
	rotation.y = _time * 0.7
