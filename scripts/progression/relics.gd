class_name Relics
extends RefCounted
## Las 11 reliquias (pasivas que potencian todas las armas o al caballero).
## Cada mejora suma `step × multiplicador de rareza` a su valor.

const IDS: Array[String] = ["dano", "enfriamiento", "tamano", "cantidad", "vida", "armadura",
	"velocidad", "robo_vida", "suerte", "critico", "iman"]

const DATA := {
	"dano": {"name": "Daño", "step": 0.10, "fmt": "+%d %% de daño de todas las armas", "pct": true},
	"enfriamiento": {"name": "Enfriamiento", "step": 0.08, "fmt": "las armas atacan un %d %% más a menudo", "pct": true},
	"tamano": {"name": "Tamaño", "step": 0.12, "fmt": "+%d %% de tamaño de golpes, ondas y rayos", "pct": true},
	"cantidad": {"name": "Cantidad", "step": 1.0, "fmt": "+%d proyectil(es) en cada ataque", "pct": false},
	"vida": {"name": "Vida", "step": 20.0, "fmt": "+%d de vida máxima (y te cura)", "pct": false},
	"armadura": {"name": "Armadura", "step": 0.08, "fmt": "−%d %% de daño recibido", "pct": true},
	"velocidad": {"name": "Velocidad", "step": 0.08, "fmt": "+%d %% de velocidad de movimiento", "pct": true},
	"robo_vida": {"name": "Robo de vida", "step": 0.02, "fmt": "te curas el %d %% del daño que haces", "pct": true},
	"suerte": {"name": "Suerte", "step": 0.15, "fmt": "+%d %% de suerte (mejoras más raras)", "pct": true},
	"critico": {"name": "Crítico", "step": 0.06, "fmt": "+%d %% de probabilidad de golpe crítico (×2)", "pct": true},
	"iman": {"name": "Imán", "step": 0.25, "fmt": "+%d %% de radio para recoger gemas y almas", "pct": true},
}


static func info(id: String) -> Dictionary:
	return DATA.get(id, {})


## Texto del efecto de una mejora de `id` con la rareza dada.
static func describe(id: String, rarity: int) -> String:
	var d: Dictionary = DATA[id]
	var v: float = d.step * Rarity.MULT[rarity]
	if id == "cantidad":
		v = maxf(1.0, floorf(v))
	return d.fmt % int(round(v * 100.0 if d.pct else v))
