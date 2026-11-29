class_name TextureLibrary
extends RefCounted
## Materiales con las texturas procedurales de assets/textures/ (tools/textures/generate_textures.py).
## Las texturas son grises: `color` les da el tono. `tile_meters`: metros que ocupa una repetición.
## `triplanar`: proyecta la textura desde los tres ejes en espacio global (para piezas sin UV, como
## las del escenario); si no, usa las UV del modelo (en metros).

const KINDS := ["stone_bricks", "flagstones", "rock", "roof_tiles", "wood_planks", "metal", "gold",
	"leather", "cloth", "demon_skin", "horn"]

static var _cache := {}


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
