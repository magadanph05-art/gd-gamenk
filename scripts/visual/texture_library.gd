class_name TextureLibrary
extends RefCounted
## Materiales con las texturas procedurales de assets/textures/ (tools/textures/generate_textures.py).
## Las texturas son grises: `color` les da el tono. `tile_meters`: metros que ocupa una repetición.
## `triplanar`: proyecta la textura desde los tres ejes en espacio global (para piezas sin UV, como
## las del escenario); si no, usa las UV del modelo (en metros).

const KINDS := ["stone_bricks", "flagstones", "rock", "roof_tiles", "wood_planks", "metal", "gold",
	"leather", "cloth", "demon_skin", "horn"]

static var _cache := {}
## Materiales con textura ya creados (compartidos por todas las instancias del mismo modelo).
static var _textured_cache := {}
static var _triplanar_cache := {}


static func texture(kind: String, map: String) -> Texture2D:
	var key := kind + "_" + map
	if not _cache.has(key):
		_cache[key] = load("res://assets/textures/%s.png" % key)
	return _cache[key]


static func material(kind: String, color: Color, tile_meters: float = 1.0, triplanar: bool = false,
		roughness: float = 1.0, metallic: float = 0.0, normal_strength: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = kind
	m.albedo_color = color
	m.albedo_texture = texture(kind, "albedo")
	m.normal_enabled = true
	m.normal_texture = texture(kind, "normal")
	m.normal_scale = normal_strength
	m.roughness = roughness
	m.roughness_texture = texture(kind, "rough")
	m.metallic = metallic
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var s := 1.0 / maxf(tile_meters, 0.01)
	m.uv1_scale = Vector3(s, s, s)
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_triplanar_sharpness = 4.0
	return m


## Rugosidad media de cada textura (para conservar el brillo del material original).
const AVG_ROUGHNESS := {"metal": 0.35, "gold": 0.27, "leather": 0.8, "cloth": 0.9, "demon_skin": 0.7,
	"horn": 0.55, "wood_planks": 0.8, "rock": 0.9, "stone_bricks": 0.85, "flagstones": 0.85, "roof_tiles": 0.75}


## Copia de un material importado (mismo color, brillo y caras) con las texturas de `kind` encima,
## usando las UV del modelo (en metros).
static func textured(base: BaseMaterial3D, kind: String, tile_meters: float, normal_strength: float = 1.0) -> StandardMaterial3D:
	var m := base.duplicate() as StandardMaterial3D
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_color = base.albedo_color
	m.albedo_texture = texture(kind, "albedo")
	m.normal_enabled = true
	m.normal_texture = texture(kind, "normal")
	m.normal_scale = normal_strength
	m.roughness_texture = texture(kind, "rough")
	m.roughness = clampf(base.roughness / AVG_ROUGHNESS.get(kind, 0.8), 0.0, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var s := 1.0 / maxf(tile_meters, 0.01)
	m.uv1_scale = Vector3(s, s, s)
	return m


## Sustituye, en todas las mallas bajo `root`, los materiales cuyo nombre está en `table`
## ({nombre: [textura, metros por repetición, fuerza del relieve, metálico (opcional)]}) por su
## versión con textura.
## `triplanar`: proyecta la textura en espacio global (piezas estáticas que se estiran o escalan).
static func apply_to(root: Node, table: Dictionary, triplanar: bool = false) -> void:
	var done: Dictionary = _textured_cache if not triplanar else _triplanar_cache
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var base := mesh.surface_get_material(i) as BaseMaterial3D
			if base == null or not table.has(base.resource_name):
				continue
			if not done.has(base):
				var t: Array = table[base.resource_name]
				done[base] = textured(base, t[0], t[1], t[2] if t.size() > 2 else 1.0)
				if t.size() > 3:  # de noche, menos metálico para que se vea su color
					done[base].metallic = t[3]
				if triplanar:
					done[base].uv1_triplanar = true
					done[base].uv1_world_triplanar = true
					done[base].uv1_triplanar_sharpness = 4.0
			mi.set_surface_override_material(i, done[base])
