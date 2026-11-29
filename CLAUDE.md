# gd-gamenk — instrucciones para Claude

Juego de oleadas en 3D (estilo "survivors" en tercera persona, inspirado en cómo se juega Megabonk
pero con identidad propia: caballero divino, armas de luz sagrada, reliquias, oleadas y el Señor de
las Sombras). Godot 4.3, GDScript, PC.

## Preferencias del usuario
- Hablar siempre en **español**; textos del juego, comentarios y commits también en español.
- Al entregar el proyecto, enviar siempre un ZIP llamado exactamente **`gd-gamenk.zip`** que al
  descomprimirse cree la carpeta **`gd-gamenk`** (para sustituir la versión anterior).
  Crearlo con: `git archive --format=zip --prefix=gd-gamenk/ -o gd-gamenk.zip HEAD ':!tools/mixamo'`
  (las fuentes de Mixamo no hacen falta en Godot y pesan).
- Trabajar directamente sobre `main` y subir los cambios al terminar cada paso.
- En mejoras, armas y reliquias: preguntar al usuario antes de decidir; lo técnico lo decide Claude.
- No copiar Megabonk (nombres, personajes, mapas): solo inspirarse en el tipo de juego.

## Proyecto
- Pruebas: `godot --headless --path . --import` y después
  `godot --headless --path . --script res://tests/test_runner.gd` (un `SCRIPT ERROR` cuenta como fallo).
- El caballero se genera con `blender -b -P tools/blender/build_knight.py` (Blender 4.0 + numpy) y
  los demonios con `blender -b -P tools/blender/build_demons.py` y las piezas del escenario con
  `blender -b -P tools/blender/build_props.py`; texturas: `python3 tools/textures/generate_textures.py`;
  las animaciones son capturas de Mixamo en `tools/mixamo/` (no redistribuir: repositorio privado).
- Diseños en `docs/superpowers/specs/`; referencia de temática en `docs/referencias/tematica.webp`.
- Música en `assets/music/` (combate, jefe, victoria; falta derrota): pistas de Pixabay que pasa el
  usuario; créditos en `docs/CREDITOS.md`.
- El repositorio `godot-game` es la versión anterior con combate manual (no tocar desde aquí).
