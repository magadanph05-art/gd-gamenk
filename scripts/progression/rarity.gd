class_name Rarity
extends RefCounted
## Rareza de las mejoras: cuanto más rara, más potente.

const NAMES: Array[String] = ["Común", "Rara", "Épica", "Legendaria"]
const MULT: Array[float] = [1.0, 1.5, 2.0, 3.0]
const COLORS: Array[Color] = [Color(0.85, 0.85, 0.85), Color(0.35, 0.6, 1.0), Color(0.7, 0.35, 1.0), Color(1.0, 0.72, 0.2)]
## Probabilidades base (%).
const WEIGHTS: Array[float] = [60.0, 25.0, 11.0, 4.0]


## Rareza al azar; `luck` (0 = normal) hace más probables las altas.
static func roll(rng: RandomNumberGenerator, luck: float) -> int:
	var w: Array[float] = []
	var total := 0.0
	for i in WEIGHTS.size():
		var v := WEIGHTS[i] * pow(1.0 + luck, i)
		w.append(v)
		total += v
	var r := rng.randf() * total
	for i in w.size():
		r -= w[i]
		if r <= 0.0:
			return i
	return w.size() - 1
