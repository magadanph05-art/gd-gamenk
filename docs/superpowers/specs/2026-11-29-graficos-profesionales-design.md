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

## Rendimiento (objetivo: Alta ≥ 60 FPS en RTX 3060; el usuario medía 100 FPS en Baja)
Medido con la horda (render Vulkan por software, coste relativo por efecto): MSAA ×4 era el 43 % del
fotograma, la sombra direccional 8K con filtrado máximo el 16 % y las losas proyectando sombra el 10 %.
Cambios: TAA en Alta y FXAA en Media en lugar de MSAA; sombra direccional 4K con filtrado medio;
sombras de braseros solo en Alta, solo a < 18 m y con paraboloide doble; losas sin sombra; SDFGI a
media resolución con 3 cascadas; SSAO a media resolución; SSIL desactivado (redundante con SDFGI);
niebla volumétrica 96 × 64. Resultado: Alta pasa de 7,5 s a 1,8 s por fotograma en el render por
software (×4,2) y queda a 1,7 veces el coste de Baja. Los demonios fuera de cámara no se animan.

## Juego más dinámico (referencia: Megabonk)
Decisiones del usuario: movimiento más rápido y sensación de impacto.
- Siempre se corre a 8,5 m/s (sin tecla de esprintar), aceleración 80, frenada 90, giro 22; la cámara
  se abre con la velocidad.
- Números de daño flotantes (críticos grandes y amarillos, máx. 45 a la vez), estallido de brasas al
  morir cada demonio, sacudida de cámara (golpe recibido, remate del combo, muerte de bruto/jefe) y
  destello dorado + anillo de luz al subir de nivel.

## Tercera ronda (objetivo: 120 FPS en Alta; el usuario medía 100)
- Alta usa FSR 2 al 77 % (incluye antialiasing temporal; sustituye al TAA).
- Suelo en trozos de 4 × 4 baldosas (se descartan los que quedan fuera de cámara).
- Solo el tronco de cada demonio proyecta sombra; sombra de la luna hasta 45 m; SDFGI con escala
  vertical al 50 %.
- Demonios a más de 30 m: lógica y movimiento a la mitad de frecuencia; `max_slides = 2`.
- Medido (render por software, horda grande): Alta = 1,57 × Baja (antes 1,70) y más barata que antes
  en términos absolutos pese al patio 1,5× y hasta 90 demonios.

## Cambios de juego pedidos a la vez
- Velocidad base 6,5 m/s; reliquia Velocidad +12 % por mejora común y el doble de probable.
- Patio 1,5× (100 × 100 m) con más ruinas, oleadas +40 % y hasta 90 demonios a la vez.
- Enemigos nuevos: Lanzallamas (se queda a 10 m y lanza bolas de fuego esquivables) e Invocador (se
  queda a 14 m y crea 3 esbirros cada 6 s, hasta 9).

## Cuarta ronda: de 15 FPS en Alta (tras ampliar el patio y la horda) a lo más ligero posible
Diagnóstico con RenderingServer (triángulos y llamadas por fotograma, horda de ~80 demonios):
2,95 M triángulos y 2.840 llamadas. Sin demonios: 0,68 M y 929. Sin sombra de la luna: tres veces
menos. Y al correr, SDFGI (que revoxeliza al moverse la cámara) era un tercio del fotograma.
- Escenario: biselado de un segmento, sillares más grandes y losas sin biselar (muro 25.700 → 6.300
  vértices; baldosa 10.000 → 2.000; torre 133.000 → 34.000).
- Demonios: una sola malla con esqueleto (un hueso por pieza) y 2 materiales ("Demon" con el color en
  los vértices y "Glow"), carne con un nivel menos de subdivisión: 16.000–28.000 → 4.500–5.800
  vértices y 18–23 → 2 superficies. Solo los cercanos (< 16 m) proyectan sombra.
- Caballero: 78.000 → 40.000 vértices (mismas 14 piezas).
- Sombra de la luna: 2 cascadas en Alta/Ultra (antes 4), 1 en Media/Baja.
- Lo dinámico (demonios, caballero, losas, partículas, proyectiles, números) fuera de la iluminación
  global; estallidos limitados a 24 a la vez.
- Niveles: Baja, Media, Alta (SSIL en vez de SDFGI) y **Ultra** (SDFGI). F2 los recorre.
Resultado (horda, render por software): 1,07 M triángulos y ~1.300 llamadas en Alta; corriendo, Alta
cuesta un 33 % menos que con SDFGI.

## Quinta ronda (2026-11-30)
- Sin nivel Ultra ni niebla volumétrica (queda la niebla de distancia, casi gratis).
- Espada y Onda de luz atacan siempre, a su ritmo, hacia donde mira el caballero.
- Destello de golpe cálido y tenue (0,3 de opacidad, 0,1 s): con muchas armas a la vez el blanco
  fuerte hacía que los demonios se vieran blancos.
- Demonios con anatomía (referencias de diseño de criaturas: silueta legible, cuernos que nacen del
  cráneo con rodete y anillos, anatomía creíble y uno o dos focos —ojos y cuernos—): pelvis, cintura,
  costillas, pecho y clavículas; pectorales, abdominales y vértebras; deltoides, bíceps, codo,
  antebrazo y muñeca; manos con cuatro dedos y pulgar con garras; patas digitígradas con cuádriceps,
  gemelo, corvejón y tres dedos con garras; orejas puntiagudas, pómulos y dientes. Piel oscura más
  clara para que se lean las formas. ~6.500–8.200 vértices, 2 materiales.
- Caballero más humano: torso por secciones con perfil humano (`MeshBuilder.loft`), puños de
  guantelete con nudillos, cuatro dedos de tres falanges y pulgar, y escarpes con forma de pie.
Medido: 1,14 M triángulos y 1.195 llamadas en Alta; corriendo, un 11 % más barato que la ronda anterior.
