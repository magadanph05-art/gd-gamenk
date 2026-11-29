# Texturas procedurales

Fecha: 2026-11-29 · Pedido del usuario: "habría que añadir texturas". Decisión del usuario:
**las genera Claude** (procedurales) para escenario, caballero, demonios y objetos.

## Cómo
- `tools/textures/generate_textures.py` (numpy + Pillow) crea 11 texturas tileables de 512 px en
  `assets/textures/`, cada una con albedo (gris), normales y rugosidad: ladrillo, losas, roca,
  tejas, madera, metal arañado, oro martillado, cuero, tela, piel de demonio (escamas) y cuerno.
- Son grises: el material les pone el color (`scripts/visual/texture_library.gd`).
- Escenario y objetos (piezas sin UV): proyección **triplanar** en espacio global.
- Caballero y demonios: UV por **proyección de caja en metros** en Blender (`box_uv`), y en Godot
  `TextureLibrary.apply_to()` sustituye cada material importado por su versión con textura
  (`TEXTURES` en `knight_visual.gd` y `demon_visual.gd`). Todos los demonios comparten materiales.
- De noche, el oro y la armadura son menos metálicos para que se vea su color.
