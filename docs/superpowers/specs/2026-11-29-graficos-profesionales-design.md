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
