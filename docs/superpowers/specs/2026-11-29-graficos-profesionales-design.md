# Gráficos profesionales

Fecha: 2026-11-29 · Pedido del usuario: "los gráficos se siguen viendo muy cutres, que se vea
profesional".

## Decisiones del usuario
- Estilo **estilizado pulido** (juego indie de calidad): formas limpias y suaves, color cuidado,
  iluminación atmosférica.
- Modelos **hechos por Claude en Blender** (sin packs externos).
- PC objetivo **potente (RTX 3060 o superior)**: se activan todos los efectos.

## Plan (Claude), por pasos
1. **Iluminación y postprocesado** (Forward+): iluminación global SDFGI, SSAO + SSIL, niebla
   volumétrica rojiza con rayos de luz de la luna y los braseros, sombras suaves (PCSS) con más
   resolución, braseros con sombras, bloom ajustado, tonemap ACES y etalonaje de color.
2. **Caballero**: superficies suavizadas y bordes biselados (modificadores Bevel + normales
   ponderadas en Blender) para que las placas atrapen la luz.
3. **Demonios**: cuerpos orgánicos continuos (modificador Skin + subdivisión) en vez de esferas y
   cilindros sueltos, con musculatura y garras.
4. **Escenario**: piezas modulares hechas en Blender (muralla de sillares irregulares con almenas,
   torres, columnas con basa, fuste y capitel, arcos, rocas y escombros deformados), suelo con relieve.

Las capturas de comprobación se hacen con Vulkan (lavapipe) para ver los mismos efectos que en un PC.

## Resultado
1. Iluminación: SDFGI, SSAO/SSIL, niebla volumétrica, sombras suaves 8K, braseros con sombras,
   bloom, ACES y etalonaje. Luz de relleno que acompaña a la cámara (el caballero se lee aunque esté a
   contraluz) y luz de la espada neutra (antes teñía de dorado toda la armadura).
2. Caballero: biselados y normales ponderadas aplicados en Blender (`polish`), más resolución.
3. Demonios: cuerpos de carne continua con Skin + subdivisión 3 + relieve (`Part.flesh`).
4. Escenario: `tools/blender/build_props.py` → `assets/models/props/` (muro, muro_roto, torre,
   columna_basa/fuste/capitel/rota, arco, muro_bajo, roca_0..3, brasero). Texturas triplanares en
   espacio global (`TextureLibrary.apply_to(..., true)`), colisiones simples como antes.
Pendiente posible: suelo con más detalle y el castillo del fondo con piezas modeladas.

## Segunda ronda ("arregla todo eso")
- Caras de los demonios: mandíbula del color de la piel, boca en ranura con colmillos, ceño en V,
  ojos bajo el ceño y orificios nasales (antes una masa oscura tapaba la cara).
- Suelo: baldosa `suelo` de losas modeladas (hiladas irregulares, juntas de 5 cm) repetida en una
  MultiMesh de 9 × 9 con giros y tonos distintos; la colisión del suelo no cambia.
- Castillo del fondo: `torreon_grande/izq/der` (contrafuertes, cornisas, almenas, torrecillas y
  ventanas góticas emisivas) y `aguja_30/38/46` (molduras, matacanes, chapitel con nervios).
- Calidad gráfica (`GraphicsSettings`, nodo Graphics): F2 cambia Alta/Media/Baja (se guarda en
  user://ajustes.cfg) y F3 muestra los FPS.
