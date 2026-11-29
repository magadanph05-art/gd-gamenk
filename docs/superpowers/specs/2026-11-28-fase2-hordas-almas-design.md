# Fase 2: hordas, gemas de experiencia, almas redimidas e imán

Fecha: 2026-11-28 · Referencia de temática: `docs/referencias/tematica.webp` (castillo gótico en
ruinas y en llamas, luna roja, horda de demonios; caballero con capa blanca y sol dorado, halo de
puntas y espada de luz).

## Decisiones del usuario
- **Hordas**: se mantienen las 10 oleadas, pero mucho más grandes y con grupos que rodean al
  caballero. (Si se pasa a contrarreloj se decide en la Fase 3.)
- **Moneda: almas redimidas** (en lugar de oro): cada demonio caído puede liberar un alma, una
  chispa de luz blanca y dorada. Se gastarán en los cofres de la Fase 3; por ahora se acumulan.
- **Reliquia nueva: Imán** (la 11.ª): aumenta el radio de recogida.
- **Capa blanca con el sol dorado** bordado, como en la imagen de referencia.

## Decisiones de Claude (ajustables)
- **Gemas de experiencia**: la experiencia ya no se suma al matar; cada enemigo suelta una gema de
  luz con su experiencia. Tres tamaños según el valor: pequeña celeste (≤ 10), mediana blanca
  (≤ 30), grande dorada (> 30). Flotan y giran en el suelo.
- **Imán**: dentro del radio de recogida (3 m de base; la reliquia Imán suma +25 % por mejora ×
  rareza) gemas y almas vuelan hacia el caballero acelerando, y se recogen a menos de 0,8 m. Al
  superar una oleada, todo lo que quede en el suelo vuela hacia el caballero.
- **Almas**: esbirro y corredor 1 alma con un 35 % de probabilidad; bruto 3 almas seguro; el Señor
  de las Sombras 30. La reliquia Suerte aumenta la probabilidad. El HUD muestra las almas.
- **Hordas**: unas tres veces más enemigos por oleada (oleada 1: 15 esbirros; oleada 9: 98
  enemigos), hasta **60 vivos** a la vez. Aparecen en **grupos de 3 a 6** juntos, a 11–15 m del
  caballero, y cada grupo llega desde otro ángulo para ir cerrando el cerco.
- **Capa**: tela blanca (`Cape_White`), sol dorado en la espalda (disco y 12 rayos) y ribete dorado;
  el sol se pega a la tela con los mismos pesos que la capa para ondear con ella.

## Orden de trabajo
1. Reliquia Imán y radio de recogida.
2. Gemas y almas (recogida con imán, experiencia y contador de almas, HUD).
3. Hordas (oleadas grandes, grupos, límite de vivos).
4. Capa blanca con el sol.
5. Pruebas, capturas, ZIP.
