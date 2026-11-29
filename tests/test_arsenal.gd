extends "res://tests/player_helpers.gd"

const LANE := Vector3(12, 0, 20)


func _arsenal(p: Node) -> Node:
	return p.get_node("Arsenal")


func test_starts_with_divine_sword_only() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	assert_true(a.weapon_ids() == ["espada"], "se empieza solo con la Espada divina (%s)" % [a.weapon_ids()])
	assert_true(a.relic_ids().is_empty(), "y sin reliquias")


func test_rarity_table() -> void:
	assert_true(Rarity.NAMES == ["Común", "Rara", "Épica", "Legendaria"], "cuatro rarezas")
	assert_true(Rarity.MULT == [1.0, 1.5, 2.0, 3.0], "multiplican la mejora ×1 / ×1,5 / ×2 / ×3")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var counts := [0, 0, 0, 0]
	for i in 4000:
		counts[Rarity.roll(rng, 0.0)] += 1
	assert_near(counts[0] / 4000.0, 0.60, 0.04, "común ≈ 60 %")
	assert_near(counts[3] / 4000.0, 0.04, 0.02, "legendaria ≈ 4 %")
	var lucky := [0, 0, 0, 0]
	for i in 4000:
		lucky[Rarity.roll(rng, 1.0)] += 1
	assert_true(lucky[3] > counts[3] * 2, "la Suerte hace más probables las rarezas altas (%d → %d)" % [counts[3], lucky[3]])


func test_relic_catalog() -> void:
	var ids: Array = Relics.IDS
	assert_true(ids.size() == 11, "hay 11 reliquias")
	for id in ["dano", "enfriamiento", "tamano", "cantidad", "vida", "armadura", "velocidad", "robo_vida", "suerte", "critico", "iman"]:
		assert_true(id in ids and Relics.info(id).name != "", "existe la reliquia " + id)


func test_relics_apply_with_rarity() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	a.add_relic("dano", 0)  # común: +10 %
	assert_near(a.damage_multiplier(), 1.10, 0.001, "Daño común: +10 %")
	a.upgrade_relic("dano", 3)  # legendaria: +30 %
	assert_near(a.damage_multiplier(), 1.40, 0.001, "más Daño legendaria: +40 % en total")
	a.add_relic("velocidad", 1)  # rara: +18 %
	assert_near(p.speed_multiplier, 1.18, 0.001, "Velocidad rara acelera al caballero un 18 %")
	a.add_relic("vida", 2)  # épica: +40 de vida
	assert_near(p.get_node("Combat").health.max_health, 140, 0.01, "Vida épica: +40 de vida máxima")


func test_relic_and_weapon_slots_are_limited() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	for id in ["dano", "enfriamiento", "tamano", "cantidad", "vida"]:
		a.add_relic(id, 0)
	assert_true(a.relic_ids().size() == 4, "como mucho 4 reliquias")
	for id in ["onda_luz", "lanzas", "rayo"]:
		a.add_weapon(id)
	assert_true(a.weapon_ids().size() == 4, "4 armas: la espada y las 3 nuevas")
	assert_true(not a.can_add_weapon(), "no caben más armas")


func test_weapon_upgrade_by_rarity() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	a.add_weapon("lanzas")
	var w = a.weapon("lanzas")
	var base_damage: float = w.damage
	a.upgrade_weapon("lanzas", "damage", 2)  # épica: +40 %
	assert_near(w.damage, base_damage * 1.4, 0.01, "mejora épica de daño del arma: +40 %")
	var base_amount: int = w.amount
	a.upgrade_weapon("lanzas", "amount", 0)
	assert_true(w.amount == base_amount + 1, "mejora de cantidad: +1 proyectil")


func test_level_up_options() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for round in 30:
		var opts: Array = a.roll_options(rng, 3)
		assert_true(opts.size() == 3, "se ofrecen 3 opciones")
		var keys := {}
		for o in opts:
			assert_true(o.kind in ["new_weapon", "weapon_up", "new_relic", "relic_up"], "tipo válido (%s)" % o.kind)
			assert_true(o.rarity >= 0 and o.rarity <= 3, "con rareza")
			assert_true(String(o.text) != "", "con su descripción")
			keys[o.kind + o.id + String(o.get("stat", ""))] = true
		assert_true(keys.size() == 3, "las 3 opciones son distintas")


func test_apply_option_new_weapon_and_relic() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	a.apply_option({"kind": "new_weapon", "id": "rayo", "rarity": 0})
	a.apply_option({"kind": "new_relic", "id": "critico", "rarity": 1})
	assert_true(a.weapon_ids().has("rayo"), "la opción añade el arma")
	assert_near(a.crit_chance(), 0.09, 0.001, "Crítico raro: 9 % de probabilidad")


func test_full_arsenal_offers_only_upgrades() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	for id in ["onda_luz", "lanzas", "rayo"]:
		a.add_weapon(id)
	for id in ["dano", "enfriamiento", "tamano", "cantidad"]:
		a.add_relic(id, 0)
	var rng := RandomNumberGenerator.new()
	for i in 20:
		for o in a.roll_options(rng, 3):
			assert_true(o.kind in ["weapon_up", "relic_up"], "con todo lleno solo se ofrecen mejoras (%s)" % o.kind)


func test_sword_attack_speed_upgrade() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	var sword = a.weapon("espada")
	assert_near(sword.cooldown, 0.8, 0.001, "la espada ataca cada 0,8 s")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen := 0
	for i in 200:
		for o in a.roll_options(rng, 3):
			if o.kind == "weapon_up" and o.id == "espada" and o.stat == "cooldown":
				seen += 1
				assert_true(o.text.contains("Velocidad de ataque"), "la carta dice que es velocidad de ataque (%s)" % o.text)
	assert_true(seen > 30, "la velocidad de ataque de la espada sale a menudo al subir de nivel (%d de 200)" % seen)
	a.apply_option({"kind": "weapon_up", "id": "espada", "stat": "cooldown", "rarity": 0})
	assert_near(sword.cooldown, 0.72, 0.001, "una mejora común la acelera un 10 %")


func test_magnet_relic_increases_pickup_radius() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	assert_near(a.magnet_radius(), 3.0, 0.001, "radio de recogida base de 3 m")
	a.add_relic("iman", 0)
	assert_near(a.magnet_radius(), 3.75, 0.001, "la reliquia Imán común lo sube un 25 %")


func test_speed_relic_comes_up_often() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var speed := 0
	var other := 0
	for i in 300:
		for o in a.roll_options(rng, 3):
			if o.kind == "new_relic":
				if o.id == "velocidad":
					speed += 1
				elif o.id == "dano":
					other += 1
	assert_true(speed > other * 1.25, "la reliquia Velocidad sale más a menudo que las demás (%d frente a %d)" % [speed, other])


func test_no_duplicate_options() -> void:
	var p := await setup_player(LANE)
	var a = _arsenal(p)
	var rng := RandomNumberGenerator.new()
	for i in 200:
		var keys := {}
		for o in a.roll_options(rng, 3):
			var key := "%s/%s/%s" % [o.kind, o.id, o.get("stat", "")]
			assert_true(not keys.has(key), "no se repite una carta en la misma elección (%s)" % key)
			keys[key] = true
