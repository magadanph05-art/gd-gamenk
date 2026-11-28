# Fase 1: combate automático, armas y reliquias

Fecha: 2026-11-28 · Repositorio `gd-gamenk` (parte de la copia de `godot-game` @ 977c3e2).

## Intención
Que el juego se juegue como un "survivors" en 3D (referencia: Megabonk), sin copiarlo: el jugador
se mueve, salta y rueda; **las armas atacan solas**; al subir de nivel se eligen armas, mejoras de
armas y reliquias, con rareza. Identidad propia: caballero divino, armas de luz, "reliquias".

## Decisiones del usuario
- Todo automático: desaparecen el clic de ataque, el bloqueo y la parada perfecta.
- Armas (máx. 4 a la vez): **Espada divina** (siempre), **Onda de luz**, **Lanzas divinas**,
  **Rayo en cadena**.
- Reliquias (máx. 4 a la vez) entre 10: **Daño, Enfriamiento, Tamaño, Cantidad, Vida, Armadura,
  Velocidad, Robo de vida, Suerte, Crítico**.
- Mejoras con **rareza**: común, rara, épica, legendaria.

## Decisiones de Claude (ajustables)
- **Espada divina**: cada `cooldown` (0,8 s; antes 0,55) ataca al enemigo vivo más cercano dentro de 2,4 m;
  el caballero se gira hacia él y el golpe se anima solo en la parte superior del cuerpo (las
  piernas siguen corriendo: no frena). Encadena el combo 1 → 2 → 3 (animaciones de enlace) mientras
  haya enemigos; daño 20 / 20 / 35 en la caja de delante en el instante de impacto.
- **Onda de luz**: cada 2,2 s lanza `cantidad` ondas (en abanico) hacia el enemigo más cercano;
  30 de daño, atraviesa enemigos.
- **Lanzas divinas**: cada 1,4 s lanza `cantidad` lanzas (empieza en 2) que persiguen al enemigo más
  cercano cada una; 15 de daño.
- **Rayo en cadena**: cada 2,0 s golpea al enemigo más cercano (hasta 9 m) y salta a 3 más (4 m
  entre saltos); 22 de daño.
- Cada arma tiene daño, enfriamiento, tamaño y cantidad propios; las reliquias los multiplican.
- **Reliquias** (cada una acumula su valor con cada mejora): Daño +10 % · Enfriamiento −8 % ·
  Tamaño +12 % · Cantidad +1 · Vida +20 · Armadura −8 % de daño recibido · Velocidad +8 % ·
  Robo de vida +2 % · Suerte +15 % · Crítico +6 % de probabilidad (×2 de daño).
- **Rareza** (multiplica la magnitud de la mejora): común ×1 (60 %), rara ×1,5 (25 %),
  épica ×2 (11 %), legendaria ×3 (4 %). La Suerte desplaza las probabilidades hacia las raras.
- **Subir de nivel**: 3 opciones al azar entre arma nueva (si hay hueco), mejora de un arma
  (sube un atributo al azar: daño, enfriamiento, tamaño o cantidad), reliquia nueva (si hay hueco) o
  mejora de una reliquia. Cada opción sale con su rareza y se muestra con su color y su efecto exacto.
- Se mantienen: moverse, correr, saltar, rodar (con invulnerabilidad), la capa, envainar/desenvainar
  (desenvaina sola al primer ataque), reacción a golpes y muerte, oleadas, HUD y pantallas.
- Las mejoras antiguas (vida, daño, aura, voltereta sagrada…) se sustituyen por armas y reliquias.

## Orden de trabajo
1. Arsenal: armas, reliquias, rareza y la elección al subir de nivel (con pruebas).
2. Espada automática (sin frenar) y quitar ataque manual, bloqueo y parada.
3. Onda de luz, Lanzas divinas y Rayo en cadena.
4. Cartas de mejora con rareza, integración, capturas y ZIP.

## Ampliación: más detalle en el caballero (2026-11-28)

Pedido del usuario ("más detalles, a tu elección, con ejemplos de caballeros divinos"). Rasgos
comunes en referencias de paladines y caballeros celestiales: filigrana dorada, tabardo claro con
símbolo sagrado, alas en yelmo y hombreras (hacia atrás/abajo, no agresivas) y halo. Añadido en
`build_holy_details()` de `tools/blender/build_knight.py`:
yelmo alado y corona de puntas, halo de luz detrás de la cabeza, plumas doradas en las hombreras,
filigrana dorada en peto, muslos, grebas y antebrazos, tabardo crema en forma de estandarte con ribete
dorado y el sol, ribete dorado en la capa, y guarda alada con gema celeste en la espada.
Materiales nuevos: `Cloth_White`, `Gem`.

## Ampliación: capa con física de tela (2026-11-28)

Pedido del usuario: "que la capa no sea estática". Antes era una sola cadena de 4 huesos (se movía
como una tabla rígida). Ahora:
- **Tres cadenas** de huesos (`cape_L1..4`, `cape_1..4`, `cape_R1..4`) a lo largo de los bordes y el
  centro; la malla y el ribete dorado reparten sus pesos entre ellas, así la tela se retuerce.
- `CapeSimulator`: Verlet por cadena, restricciones de distancia entre cadenas vecinas (la tela no
  se estira de lado), colisión con esferas del cuerpo, menos rigidez (0,1) para que tenga inercia.
- **Viento** según la velocidad del cuerpo: la capa se levanta hacia atrás al correr y **ondea** con
  ondas que viajan hacia el borde, desfasadas entre izquierda, centro y derecha; quieto, solo un
  vaivén suave.

## Cambio: Espada divina con tajo de largo alcance (2026-11-28)

Pedido del usuario: ataques normales con bastante alcance y que se vea el tajo; la espada siempre en
la mano y sin animaciones de ataque.
- La espada va siempre en la mano (ya no se envaina ni desenvaina).
- Cada ataque: el caballero se gira hacia el enemigo más cercano y aparece un **tajo de luz** (media
  luna dorada de 150° que barre y se desvanece en 0,24 s). Sin animación de ataque.
- Alcance **4,5 m** (antes 2,4), multiplicado por Tamaño; daña a todos los enemigos del arco y a los
  que estén pegados al caballero (1 m).
- Se mantiene el combo 20 / 20 / 35: los tajos 1 y 2 van en sentidos alternos y el 3.º es más
  grande (+15 % de alcance) y grueso.
- Velocidad: un tajo cada **0,8 s** (pedido del usuario: era demasiado rápida). La **velocidad de
  ataque** de la espada es una mejora propia que siempre puede salir al subir de nivel
  ("Espada divina — Velocidad de ataque", −10 % de espera × rareza); su daño y tamaño siguen
  saliendo como mejora al azar.
